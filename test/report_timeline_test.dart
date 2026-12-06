import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/app.dart';
import 'package:geuttaedo_geuraetgae/components/around_timeline.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/services/health_report.dart';
import 'package:geuttaedo_geuraetgae/theme/app_theme.dart';

HealthRecord hr(
  String id,
  DateTime d, {
  String kind = '구토',
  String pet = 'tori',
}) => HealthRecord(id: id, petId: pet, date: d, kind: kind);

MonthReport report(
  int y,
  int m, {
  List<HealthRecord> records = const [],
  List<DailyLog> dailies = const [],
  Map<DateTime, Mood> moods = const {},
  List<FoodLog> foods = const [],
}) => buildMonthReport(
  petId: 'tori',
  year: y,
  month: m,
  records: records,
  dailies: dailies,
  moods: moods,
  visits: const [],
  foods: foods,
  now: DateTime(2026, 11, 30),
);

Future<void> open(WidgetTester tester, String route, Object? args) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(402, 874);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const GeuttaedoApp());
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(HomeScreen));
  Navigator.of(context).pushNamed(route, arguments: args);
  await tester.pumpAndSettle();
}

void main() {
  group('월간 리포트 숫자', () {
    final records = [
      hr('a', DateTime(2026, 10, 2)),
      hr('b', DateTime(2026, 10, 20)),
      hr('c', DateTime(2026, 11, 3)),
      hr('d', DateTime(2026, 11, 13)),
      hr('e', DateTime(2026, 11, 10), kind: '설사'),
      hr('x', DateTime(2026, 11, 5), pet: 'other'), // 다른 반려견은 세지 않는다
      hr('m', DateTime(2026, 11, 6), kind: '메모'),
    ];

    test('구토 · 설사 횟수와 지난달 비교', () {
      final r = report(2026, 11, records: records);
      expect(r.vomit, 2);
      expect(r.diarrhea, 1);
      expect(r.prevVomit, 2);
      expect(countDiff(r.vomit, r.prevVomit), '지난달과 같아요');
      expect(countDiff(3, 5), '지난달보다 2회 적어요');
      expect(countDiff(2, 1), '지난달보다 1회 많아요');
    });

    test('최근 4개월은 해를 넘어도 이어진다', () {
      final r = report(2027, 1, records: records);
      expect(r.recent.map((m) => m.month), [10, 11, 12, 1]);
      expect(r.recent.map((m) => m.vomit), [2, 2, 0, 0]);
      expect(r.lastDay, 31);
    });

    test('구토 간격은 바로 전 구토부터 잰다', () {
      // 11/3 ← 10/20 = 14일, 11/13 ← 11/3 = 10일
      expect(report(2026, 11, records: records).vomitGap, 12);
      expect(report(2026, 9, records: records).vomitGap, isNull);
    });

    test('체중은 그달 마지막 값과 그 전 값을 견준다', () {
      DailyLog w(int m, int d, double kg) => DailyLog(
        id: '$m$d',
        petId: 'tori',
        date: DateTime(2026, m, d),
        type: DailyLog.weight,
        weightKg: kg,
      );
      final r = report(
        2026,
        11,
        dailies: [w(10, 28, 5.5), w(11, 2, 5.5), w(11, 25, 5.6)],
      );
      expect(r.weight, 5.6);
      expect(r.prevWeight, 5.5);
      expect(r.weightCount, 2);
      expect(weightDiff(5.6, 5.5), '지난달보다 +0.1kg');
      expect(weightDiff(5.4, 5.5), '지난달보다 −0.1kg');
    });

    test('컨디션과 빈 달', () {
      final r = report(
        2026,
        11,
        moods: {
          DateTime(2026, 11, 1): Mood.good,
          DateTime(2026, 11, 2): Mood.good,
          DateTime(2026, 11, 3): Mood.bad,
          DateTime(2026, 10, 3): Mood.bad,
        },
      );
      expect((r.good, r.okay, r.bad, r.moodDays), (2, 0, 1, 3));
      expect(report(2026, 8).isEmpty, isTrue);
    });
  });

  test('앞뒤 기록이 많으면 가까운 것부터, 사료 변경은 늘 남긴다', () {
    final base = DateTime(2026, 11, 23, 9);
    TimelineEntry e(int dayOffset, {FoodLog? food}) => TimelineEntry(
      date: base.add(Duration(days: dayOffset)),
      kind: food == null ? RecordKind.daily : RecordKind.food,
      icon: '',
      title: '$dayOffset',
      food: food,
    );
    final change = FoodLog(
      id: 'f',
      petId: 'tori',
      date: base.subtract(const Duration(days: 3)),
      type: FoodLog.feed,
    );
    final events = [e(-3, food: change), e(-2), e(-1), e(1), e(2), e(3)];
    final picked = nearestEvents(base, events, 3);
    expect(picked.map((x) => x.title), ['-3', '-1', '1']);
  });

  testWidgets('상세: 앞뒤로 있었던 일에 이 기록과 같은 날 메모가 이어진다', (tester) async {
    await open(tester, '/detail', 'today');
    await tester.scrollUntilVisible(
      find.textContaining('이 기록 · '),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(AroundTimeline), findsOneWidget);
    expect(find.textContaining('이 기록 · '), findsOneWidget);
    expect(find.text('같은 날'), findsWidgets);
  });

  testWidgets('리포트: 이번 달에서 다음 달로는 못 넘긴다', (tester) async {
    await open(tester, '/report', null);
    final now = DateTime.now();
    expect(find.text('${now.year}년 ${now.month}월'), findsOneWidget);
    expect(find.text('최근 4개월'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('다음 달'));
    await tester.pumpAndSettle();
    expect(find.text('${now.year}년 ${now.month}월'), findsOneWidget);
  });
}
