import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/services/hospital_summary.dart';

HealthRecord rec(
  String id,
  DateTime date, {
  String pet = 'p',
  String kind = '구토',
  String color = '노란색 계열',
  String red = '없음',
  String meal = '공복',
  bool confirmed = true,
}) => HealthRecord(
  id: id,
  petId: pet,
  date: date,
  kind: kind,
  meal: meal,
  color: color,
  red: red,
  featuresConfirmed: confirmed,
);

void main() {
  final pet = Pet(id: 'p', name: '토리');
  final now = DateTime(2026, 11, 4, 12);
  final records = [
    rec('a', DateTime(2026, 11, 4, 9)),
    rec('b', DateTime(2026, 11, 1, 9), color: '갈색 계열', red: '있음', meal: '식후'),
    rec('c', DateTime(2026, 10, 29, 9)),
    rec('d', DateTime(2026, 9, 1, 9)), // 30일 밖
    rec('m', DateTime(2026, 11, 2, 9), kind: '메모'),
    rec('x', DateTime(2026, 11, 3, 9), pet: 'other'), // 다른 반려견
    rec('u', DateTime(2026, 10, 30, 9), confirmed: false),
  ];

  test('기간·반려견으로 거르고 최근순 정렬', () {
    final s = buildHospitalSummary(
      pet,
      records,
      days: 30,
      rangeLabel: '최근 30일',
      now: now,
    );
    expect(s.records.map((r) => r.id), ['a', 'm', 'b', 'u', 'c']);
    expect(s.count('구토'), 4);
    expect(s.count('메모'), 1);
    expect(s.lastVomit!.id, 'a');
  });

  test('색·붉은 영역은 보호자 확인 기록만, 평균 간격 계산', () {
    final s = buildHospitalSummary(
      pet,
      records,
      days: 30,
      rangeLabel: '최근 30일',
      now: now,
    );
    expect(Map.fromEntries(s.vomitColors), {'노란색 계열': 2, '갈색 계열': 1});
    expect(s.redAreaCount, 1);
    // 10/29 ~ 11/4 = 6일, 구토 4회 → 간격 3개
    expect(s.averageVomitGapDays, closeTo(2.0, 1e-9));
  });

  test('전체 기간과 빈 기간', () {
    expect(
      buildHospitalSummary(
        pet,
        records,
        rangeLabel: '전체',
        now: now,
      ).count('구토'),
      5,
    );
    final empty = buildHospitalSummary(
      pet,
      [],
      days: 7,
      rangeLabel: '최근 7일',
      now: now,
    );
    expect(empty.records, isEmpty);
    expect(empty.averageVomitGapDays, isNull);
    expect(empty.toText(), contains('구토 0회'));
  });

  test('복사 텍스트에 진단 아님 안내와 기록이 들어감', () {
    final t = buildHospitalSummary(
      pet,
      records,
      days: 30,
      rangeLabel: '최근 30일',
      now: now,
    ).toText();
    expect(t, contains('반려견: 토리'));
    expect(t, contains('진단 결과가 아니에요'));
    expect(t, contains('특징 미확인'));
    expect(t, contains('2026. 11. 04'));
  });
}
