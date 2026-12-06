import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/services/analysis_progress.dart';
import 'package:geuttaedo_geuraetgae/services/photo_analysis_service.dart';

HealthRecord draft() => HealthRecord(
  id: 'test',
  petId: 'pet',
  date: DateTime(2026),
  photoBytes: Uint8List.fromList([1, 2, 3]),
  photoMimeType: 'image/jpeg',
  color: '미확인',
);
const result = {
  'features': {
    'color': 'yellow',
    'solid': 'absent',
    'foam': 'present',
    'red_area': 'absent',
  },
  'model_id': 'm',
  'prompt_version': 'B',
};
String data(Map<String, dynamic> e) => 'data: ${jsonEncode(e)}\n\n';

PhotoAnalysisService service(List<String> chunks, {List<Uri>? urls}) =>
    PhotoAnalysisService(
      tokenProvider: () async => 't',
      clientFactory: () => MockClient.streaming((request, body) async {
        urls?.add(request.url);
        return http.StreamedResponse(
          Stream.fromIterable(chunks.map(utf8.encode)),
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'},
        );
      }),
    );

void main() {
  setUp(() {
    AnalysisProgress.expected = [2, 9, 0.5];
    AnalysisProgress.expectedTotal = 20;
  });

  test('단계를 차례로 알리고 done의 결과를 적용해요', () async {
    final steps = <String>[], urls = <Uri>[];
    final record = draft();
    final done = data({'step': 'done', 'result': result});
    await service([
      data({'step': 'received'}) + data({'step': 'extracting'}),
      data({'step': 'summarizing'}),
      done.substring(0, 20), // 줄이 나뉘어 와도 읽는다
      done.substring(20),
    ], urls: urls).analyze(record, onStep: steps.add);
    expect(steps, ['received', 'extracting', 'summarizing']);
    expect(urls.single.query, 'stream=1');
    expect(record.color, '노란색 계열');
  });

  test('error나 done 없는 끝은 실패이고 초안을 바꾸지 않아요', () async {
    for (final chunks in [
      [
        data({'step': 'received'}),
        data({'step': 'error', 'status': 502}),
      ],
      [
        data({'step': 'received'}),
      ],
      ['data: 깨짐\n\n'],
    ]) {
      final record = draft();
      await expectLater(
        service(chunks).analyze(record, onStep: (_) {}),
        throwsFormatException,
      );
      expect(record.color, '미확인');
      expect(record.analysis, isNull);
    }
  });

  test('옛 서버가 결과만 돌려줘도 그대로 써요', () async {
    final record = draft();
    final steps = <String>[];
    await PhotoAnalysisService(
      tokenProvider: () async => 't',
      clientFactory: () =>
          MockClient((_) async => http.Response(jsonEncode(result), 200)),
    ).analyze(record, onStep: steps.add);
    expect(steps, isEmpty);
    expect(record.color, '노란색 계열');
  });

  test('단계 이벤트에 맞춰 시작값으로 올라가고 구간을 넘지 않아요', () {
    final p = AnalysisProgress();
    expect(p.at(0), 0);
    p.onStep('received', 1);
    expect(p.at(60), lessThan(15));
    p.onStep('extracting', 60);
    expect(p.at(60), 15);
    expect(p.at(64.5), closeTo(15 + 65 * 0.45, 0.01));
    expect(p.at(600), lessThan(80));
    p.onStep('summarizing', 600);
    expect(p.at(600), 80);
    expect(p.at(9999), lessThan(100));
  });

  test('단계를 못 받으면 시간으로 어림하고 뒤로 가지 않아요', () {
    final p = AnalysisProgress();
    var last = 0.0;
    for (var s = 0.0; s < 60; s += 0.5) {
      final v = p.at(s);
      expect(v, greaterThanOrEqualTo(last));
      last = v;
    }
    expect(last, inInclusiveRange(80, 95));
    p.onStep('extracting', 60); // 늦게 와도 뒤로 가지 않는다
    expect(p.at(60), greaterThanOrEqualTo(last));
  });

  test('끝나면 걸린 시간을 다음 평균에 반영해요', () {
    final p = AnalysisProgress()
      ..onStep('received', 1)
      ..onStep('extracting', 4)
      ..onStep('summarizing', 15)
      ..finish(16);
    expect(p.stage, 2);
    expect(AnalysisProgress.expected, [3, 10, 0.75]);
    expect(AnalysisProgress.expectedTotal, 16);
  });
}
