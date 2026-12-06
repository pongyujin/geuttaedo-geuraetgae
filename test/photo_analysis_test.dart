import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/services/photo_analysis_service.dart';
import 'package:geuttaedo_geuraetgae/services/server_config.dart';

HealthRecord draft() => HealthRecord(
  id: 'test',
  petId: 'pet',
  date: DateTime(2026),
  photoBytes: Uint8List.fromList([1, 2, 3]),
  photoMimeType: 'image/jpeg',
  color: '미확인',
);
Map<String, dynamic> result() => {
  'features': {
    'color': 'red_pink',
    'solid': 'absent',
    'foam': 'present',
    'red_area': 'present',
  },
  'model_id': 'Qwen/Qwen3-VL-8B-Instruct',
  'prompt_version': 'A',
  'seconds': 6.0,
};
void main() {
  test('맥 이름 연결 실패 시 인증 없는 상태 확인 후 LAN IP로 재시도', () async {
    ServerConfig.url = defaultServerUrl;
    addTearDown(() => ServerConfig.url = defaultServerUrl);
    final calls = <String>[];
    final client = MockClient((request) async {
      calls.add('${request.method} ${request.url.host}${request.url.path}');
      if (request.url.host.endsWith('.local')) {
        throw http.ClientException('name lookup failed');
      }
      if (request.url.path == '/health') {
        expect(request.headers.containsKey('Authorization'), false);
        return http.Response('{"backend":"mlx","status":"ready"}', 200);
      }
      expect(request.headers['Authorization'], 'Bearer test-token');
      return http.Response(jsonEncode(result()), 200);
    });
    await PhotoAnalysisService(
      clientFactory: () => client,
      tokenProvider: () async => 'test-token',
    ).analyze(draft());
    expect(calls.length, 3);
    expect(ServerConfig.url, ServerConfig.fallbackUrl);
  });

  test('사진 multipart 및 로그인 토큰 전송 후 특징·원본 제안 분리', () async {
    final record = draft();
    final client = MockClient((request) async {
      expect(request.url.path, '/analyze');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.headers['content-type'], contains('multipart/form-data'));
      expect(request.body, contains('name="file"'));
      return http.Response(jsonEncode(result()), 200);
    });
    await PhotoAnalysisService(
      clientFactory: () => client,
      tokenProvider: () async => 'test-token',
    ).analyze(record);
    expect(record.color, '붉은색·분홍색 계열');
    expect(record.red, '있음');
    expect(record.featuresConfirmed, false);
    record.red = '없음';
    expect(record.analysis!['proposed_features']['red_area'], 'present');
  });
  test('불완전한 결과는 초안 변경 없이 거부', () {
    final record = draft();
    final bad = result();
    bad['features']['red_area'] = 'uncertain';
    expect(
      () => PhotoAnalysisService.applyResult(record, bad),
      throwsFormatException,
    );
    expect(record.color, '미확인');
    expect(record.analysis, isNull);
  });
  test('서버 오류 시 결과를 만들어내지 않고 재시도 안내', () async {
    final record = draft();
    final service = PhotoAnalysisService(
      clientFactory: () =>
          MockClient((_) async => http.Response('unavailable', 503)),
      tokenProvider: () async => 'test-token',
    );
    await expectLater(service.analyze(record), throwsFormatException);
    expect(record.color, '미확인');
    expect(record.analysis, isNull);
  });
  test('새 사진 선택 시 이전 분석·확인 상태 초기화', () {
    final record = draft();
    PhotoAnalysisService.applyResult(record, result());
    record.featuresConfirmed = true;
    record.clearFeatures();
    expect(record.red, '미확인');
    expect(record.analysis, isNull);
    expect(record.featuresConfirmed, false);
  });
}
