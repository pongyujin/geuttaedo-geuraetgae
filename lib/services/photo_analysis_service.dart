import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/health_record.dart';
import 'server_config.dart';
import 'platform_http.dart';

const colorLabels = {
  'yellow': '노란색 계열',
  'brown': '갈색 계열',
  'white_clear': '흰색·투명 계열',
  'red_pink': '붉은색·분홍색 계열',
  'green': '초록색 계열',
  'other': '기타',
};

class PhotoAnalysisService {
  PhotoAnalysisService({this.clientFactory, this.tokenProvider});
  final http.Client Function()? clientFactory;
  final Future<String> Function()? tokenProvider;
  static void applyResult(HealthRecord record, dynamic result) {
    final f = result is Map ? result['features'] : null;
    if (f is! Map ||
        !colorLabels.containsKey(f['color']) ||
        ![
          'solid',
          'foam',
          'red_area',
        ].every((k) => ['present', 'absent'].contains(f[k])) ||
        result['model_id'] is! String ||
        result['prompt_version'] is! String) {
      throw const FormatException('분석 결과 형식이 올바르지 않아요. 다시 시도해 주세요.');
    }
    record.color = colorLabels[f['color']]!;
    record.solid = f['solid'] == 'present' ? '있음' : '없음';
    record.foam = f['foam'] == 'present' ? '있음' : '없음';
    record.red = f['red_area'] == 'present' ? '있음' : '없음';
    record.analysis = {
      'model_id': result['model_id'],
      'prompt_version': result['prompt_version'],
      'proposed_features': Map<String, dynamic>.from(f),
      'seconds': result['seconds'],
    };
    record.featuresConfirmed = false;
  }

  /// [onStep]을 주면 서버가 보내는 분석 단계(received · extracting · summarizing)를 알려준다.
  Future<void> analyze(
    HealthRecord record, {
    void Function(String step)? onStep,
  }) async {
    final client = clientFactory?.call() ?? createPlatformClient();
    // 응답 대기 중 초안이 변경되지 않도록 복사본에 결과를 반영합니다.
    final pending = record.copy();
    try {
      final result = await request(
        pending,
        client,
        onStep: onStep,
      ).timeout(const Duration(seconds: 120));
      applyResult(record, result);
    } on TimeoutException {
      throw const FormatException('분석 시간이 길어지고 있어요. 맥 서버를 확인하거나 기록만 저장해 주세요.');
    } on http.ClientException {
      throw const FormatException('분석 서버에 연결할 수 없어요. 맥 서버를 확인하거나 기록만 저장해 주세요.');
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>> embed(HealthRecord record) async {
    final client = clientFactory?.call() ?? createPlatformClient();
    try {
      final data = await request(
        record,
        client,
        endpoint: 'embed',
      ).timeout(const Duration(seconds: 120));
      if (data is! Map<String, dynamic>) {
        throw const FormatException('임베딩 결과 형식이 잘못됐어요.');
      }
      return data;
    } on TimeoutException {
      throw const FormatException('사진 비교 시간이 길어지고 있어요. 맥 서버 상태를 확인해 주세요.');
    } on http.ClientException {
      throw const FormatException('사진 비교 서버에 연결할 수 없어요. 맥 서버 상태를 확인해 주세요.');
    } finally {
      client.close();
    }
  }

  Future<dynamic> request(
    HealthRecord record,
    http.Client client, {
    String endpoint = 'analyze',
    void Function(String step)? onStep,
  }) async {
    String token;
    if (tokenProvider != null) {
      token = await tokenProvider!();
    } else {
      final auth = Supabase.instance.client.auth;
      var session = auth.currentSession;
      if (session == null) throw const FormatException('로그인이 필요해요.');
      if (session.isExpired) session = (await auth.refreshSession()).session;
      if (session == null) throw const FormatException('다시 로그인해 주세요.');
      token = session.accessToken;
    }
    var bytes = record.photoBytes;
    if (bytes == null && record.photoPath != null) {
      bytes = await Supabase.instance.client.storage
          .from('record-photos')
          .download(record.photoPath!);
    }
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('사진을 먼저 선택해 주세요.');
    }
    if (bytes.length > 10 * 1024 * 1024) {
      throw const FormatException('10MB 이하 사진을 선택해 주세요.');
    }
    final query = onStep == null ? '' : '?stream=1';
    final uri = Uri.parse('${ServerConfig.url}/$endpoint$query');
    ServerConfig.validate(ServerConfig.url);
    final photo = bytes;
    Future<(http.Response?, http.StreamedResponse?)> post(Uri target) async {
      final req = http.MultipartRequest('POST', target)
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            photo,
            filename: 'photo',
            contentType: MediaType.parse(
              record.photoMimeType ?? 'application/octet-stream',
            ),
          ),
        );
      final sent = await client.send(req);
      final streaming =
          sent.statusCode == 200 &&
          (sent.headers['content-type'] ?? '').startsWith('text/event-stream');
      if (streaming) return (null, sent);
      // 옛 서버는 단계 없이 결과만 돌려준다
      return (await http.Response.fromStream(sent), null);
    }

    late http.Response? response;
    late http.StreamedResponse? events;
    try {
      (response, events) = await post(uri);
    } on http.ClientException {
      if (!uri.host.toLowerCase().endsWith('.local')) rethrow;
      // mDNS가 실패할 때만 현재 맥의 LAN 주소를 확인합니다. 사진·토큰은 보내지 않습니다.
      final fallback = Uri.parse(
        ServerConfig.validate(ServerConfig.fallbackUrl),
      );
      final check = await client
          .get(fallback.replace(path: '/health'))
          .timeout(const Duration(seconds: 5));
      final data = check.statusCode == 200 ? jsonDecode(check.body) : null;
      if (data is! Map || data['backend'] != 'mlx') rethrow;
      (response, events) = await post(Uri.parse('$fallback/$endpoint$query'));
      ServerConfig.url = ServerConfig.fallbackUrl;
    }
    if (events != null) return _readEvents(events, onStep!);
    if (response!.statusCode != 200) throw _statusError(response.statusCode);
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw _unreadable;
    }
  }

  static const _unreadable = FormatException('분석 결과를 읽지 못했어요. 다시 시도해 주세요.');

  static FormatException _statusError(int status) =>
      FormatException(switch (status) {
        401 || 403 => '로그인을 확인하지 못했어요. 다시 로그인해 주세요.',
        429 => '다른 사진을 분석 중이에요. 잠시 후 다시 시도해 주세요.',
        400 || 413 => '사진 형식이나 크기를 확인해 주세요.',
        _ => '분석 서버가 응답하지 않아요. 맥 서버를 확인하거나 기록만 저장해 주세요.',
      });

  /// `data: {"step": …}` 줄을 읽어 단계를 알리고, done의 결과를 돌려준다.
  Future<dynamic> _readEvents(
    http.StreamedResponse events,
    void Function(String step) onStep,
  ) async {
    final lines = events.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (!line.startsWith('data: ')) continue;
      final dynamic event;
      try {
        event = jsonDecode(line.substring(6));
      } on FormatException {
        throw _unreadable;
      }
      if (event is! Map) throw _unreadable;
      switch (event['step']) {
        case 'done':
          return event['result'];
        case 'error':
          final status = event['status'];
          throw _statusError(status is int ? status : 502);
        case final String step:
          onStep(step);
      }
    }
    throw _unreadable; // 끝(done) 없이 연결이 닫힘
  }
}
