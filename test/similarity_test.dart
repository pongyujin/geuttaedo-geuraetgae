import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/services/similarity_service.dart';

HealthRecord record(
  String id, {
  String pet = 'pet',
  int day = 1,
  bool photo = true,
}) => HealthRecord(
  id: id,
  petId: pet,
  date: DateTime(2026, 10, day),
  photoPath: photo ? 'user/$id/photo.jpg' : null,
  color: '갈색 계열',
  red: '있음',
  foam: '있음',
  solid: '없음',
  featuresConfirmed: true,
);
List<double> vector(double a, double b) => [
  a,
  b,
  ...List<double>.filled(2046, 0),
];
void main() {
  test('같은 반려견·이전 일시·동일 종류·사진만 후보, 자기 자신 제외', () {
    final q = record('q', day: 3);
    final other = record('other', pet: 'other');
    final memo = record('memo')..kind = '메모';
    expect(
      pastCandidates(q, [
        q,
        other,
        memo,
        record('future', day: 4),
        record('same', day: 3),
        record('none', photo: false),
        record('past'),
      ]).map((r) => r.id),
      ['past'],
    );
  });
  test('특징 최대 +0.04, 붉은 영역 불일치 -0.02, 미확인 보정 없음', () {
    final q = record('q');
    final c = record('c');
    expect(featureAdjustment(q, c), closeTo(0.04, 1e-12));
    c.red = '없음';
    expect(featureAdjustment(q, c), closeTo(0, 1e-12));
    c.featuresConfirmed = false;
    expect(featureAdjustment(q, c), 0);
    c.featuresConfirmed = true;
    c.clearFeatures();
    expect(featureAdjustment(q, c), 0);
  });
  test('코사인과 보정 합산 재정렬, Top3, 동점 ID 정렬', () {
    final q = record('q');
    final a = record('a');
    final b = record('b')..featuresConfirmed = false;
    final c = record('c');
    final d = record('d');
    final result = rankSimilar(
      q,
      [d, c, b, a],
      {
        'q': vector(1, 0),
        'a': vector(0.99, 0.1),
        'b': vector(1, 0),
        'c': vector(0, 1),
        'd': vector(0, 1),
      },
    );
    expect(result.map((m) => m.record.id), ['a', 'b', 'c']);
    expect(result.first.score, result.first.cosine + 0.04);
  });
  test('0벡터·차원 오류·비유한 값 거부', () {
    expect(() => normalizedVector([1, 2]), throwsFormatException);
    expect(() => normalizedVector(List.filled(2048, 0)), throwsFormatException);
    expect(
      () => normalizedVector(List.filled(2048, double.nan)),
      throwsFormatException,
    );
    expect(normalizedVector(vector(3, 4)).take(2), [0.6, 0.8]);
  });
  test('색상 우선: 기준이 확인됐으면 확인된 다른 색 후보 제외, 미확인 후보는 유지', () {
    final q = record('q');
    final same = record('same');
    final other = record('other')..color = '노란색 계열';
    final unknown = record('unknown')
      ..color = '노란색 계열'
      ..featuresConfirmed = false;
    final result = rankSimilar(
      q,
      [same, other, unknown],
      {
        'q': vector(1, 0),
        'same': vector(0, 1),
        'other': vector(1, 0),
        'unknown': vector(1, 0),
      },
    );
    expect(result.map((m) => m.record.id), ['unknown', 'same']);
  });
  test('색상 우선: 기준이 미확인이면 색으로 거르지 않음', () {
    final q = record('q')..featuresConfirmed = false;
    final other = record('other')..color = '노란색 계열';
    expect(colorFilterApplies(q), isFalse);
    expect(passesColorFilter(q, other), isTrue);
  });
}
