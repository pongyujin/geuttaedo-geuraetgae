import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/app.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'life_sync_test.dart' show LifeMemoryRepository;

/// 약 복용 관리: 처방 기간에만 홈에, 한 번 탭, 가족 공유, 오프라인 표시, '복용 기록' 세기
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  DateTime today([int add = 0]) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + add);
  }

  HospitalVisit prescribe(DemoStore store, {int startIn = -1, int days = 5}) =>
      store.visitDraft()
        ..clinic = '테스트병원'
        ..medicine = '위장약'
        ..medTrack = true
        ..medStart = today(startIn)
        ..medDays = days
        ..medTimes = ['08:00', '19:00'];

  test('처방 기간에만 오늘의 약에 나온다', () async {
    final store = DemoStore(repository: LifeMemoryRepository());
    await store.load();
    final v = prescribe(store);
    await store.saveVisit(v);
    expect(store.todayMeds.single.id, v.id);
    expect(v.medDayOf(DateTime.now()), 2);

    final ended = prescribe(store, startIn: -10, days: 3);
    final later = prescribe(store, startIn: 2);
    final nameOnly = store.visitDraft()..medicine = '연고';
    await store.saveVisit(ended);
    await store.saveVisit(later);
    await store.saveVisit(nameOnly);
    expect(store.todayMeds.map((x) => x.id), [v.id]);
  });

  test('먹였어요는 서버에 남고 다른 가족 기기에서도 보인다', () async {
    final repo = LifeMemoryRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    final v = prescribe(store);
    await store.saveVisit(v);
    await store.giveDose(v, '08:00');
    expect(repo.doses, hasLength(1));
    expect(store.dosesLive, isTrue);

    final other = DemoStore(repository: repo);
    await other.load();
    expect(other.dosesAt(v.id, DateTime.now(), '08:00'), hasLength(1));
    expect(other.visits.single.medTimes, ['08:00', '19:00']);

    // 잘못 누른 것은 지운다
    await other.undoDose(other.doses.single.id);
    expect(repo.doses, isEmpty);
  });

  test('인터넷이 없으면 기기에 두고, 가족 기록이 안 보이는 상태로 알린다', () async {
    final repo = LifeMemoryRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    final v = prescribe(store);
    await store.saveVisit(v);
    repo.offline = true;
    await store.load().catchError((_) {});
    await store.giveDose(v, '19:00');
    final d = store.dosesAt(v.id, DateTime.now(), '19:00').single;
    expect(store.isDosePending(d.id), isTrue);
    expect(repo.doses, isEmpty);

    repo.offline = false;
    final again = DemoStore(repository: repo);
    await again.load();
    expect(repo.doses.keys, [d.id]);
    expect(again.isDosePending(d.id), isFalse);
  });

  test('같은 시간에 두 사람이 남기면 둘 다 남긴다', () async {
    final repo = LifeMemoryRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    final v = prescribe(store);
    await store.saveVisit(v);
    await store.giveDose(v, '08:00');
    await store.giveDose(v, '08:00');
    expect(store.dosesAt(v.id, DateTime.now(), '08:00'), hasLength(2));
  });

  test("'N회 중 M회 복용 기록': 지난 시간과 남긴 기록만 센다", () async {
    final store = DemoStore(repository: LifeMemoryRepository());
    await store.load();
    final v = prescribe(store); // 어제 시작, 하루 2번
    await store.saveVisit(v);
    await store.giveDose(v, '08:00', day: today(-1));
    final noon = today().add(const Duration(hours: 12));
    // 어제 08 · 19, 오늘 08 = 3번 지남, 1번 기록
    expect(store.doseCount(v, now: noon), (due: 3, recorded: 1, extra: 0));
    // 오늘 저녁 것을 미리 남겨도 센다
    await store.giveDose(v, '19:00');
    expect(store.doseCount(v, now: noon), (due: 4, recorded: 2, extra: 0));
  });

  test('병원 기록을 지우면 복용 기록도 보이지 않는다', () async {
    final store = DemoStore(repository: LifeMemoryRepository());
    await store.load();
    final v = prescribe(store);
    await store.saveVisit(v);
    await store.giveDose(v, '08:00');
    await store.deleteVisit(v.id);
    expect(store.doses, isEmpty);
    expect(store.todayMeds, isEmpty);
  });

  testWidgets('홈 오늘의 약: 먹였어요 한 번 탭', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const GeuttaedoApp());
    await tester.pumpAndSettle();
    expect(find.text('오늘의 약'), findsOneWidget);
    expect(find.text('2/5일째'), findsOneWidget);
    expect(find.text('먹였어요'), findsOneWidget); // 아침은 이미 먹임, 저녁만 남음
    await tester.tap(find.text('먹였어요'));
    await tester.pumpAndSettle();
    expect(find.text('먹였어요'), findsNothing);
    expect(find.text('복용 기록 없음'), findsNothing);
  });

  testWidgets('직접 고른 시간 이름이 옆 글자와 겹치지 않는다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const GeuttaedoApp());
    await tester.pumpAndSettle();
    final store = DemoScope.of(tester.element(find.text('오늘의 약')));
    store.visits.first.medTimes = ['00:02', '13:00', '19:00'];
    await store.giveDose(store.visits.first, '00:02');
    await tester.pumpAndSettle();
    final label = tester.getRect(find.byKey(const ValueKey('slot-label-00:02')));
    // 같은 줄의 둘째 글자 = 먹인 시각
    final row = find.ancestor(
      of: find.byKey(const ValueKey('slot-label-00:02')),
      matching: find.byType(Row),
    ).first;
    final status = tester.getRect(
      find.descendant(of: row, matching: find.byType(Text)).at(1),
    );
    expect(label.right + 8, lessThanOrEqualTo(status.left));
    expect(tester.takeException(), isNull);
  });

  test('같은 시간의 두 번째 기록부터는 중복 기록으로 따로 센다', () async {
    final store = DemoStore(repository: LifeMemoryRepository());
    await store.load();
    final v = prescribe(store);
    await store.saveVisit(v);
    await store.giveDose(v, '08:00', day: today(-1));
    await store.giveDose(v, '08:00', day: today(-1));
    await store.giveDose(v, '08:00', day: today(-1));
    final noon = today().add(const Duration(hours: 12));
    // 예정 3번 중 기록한 시간은 1번, 같은 시간에 2건 더
    expect(store.doseCount(v, now: noon), (due: 3, recorded: 1, extra: 2));
  });

  testWidgets('복용 기록이 2건이면 건수와 남긴 사람을 보여주고, 잘못 누른 것만 지운다', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const GeuttaedoApp());
    await tester.pumpAndSettle();
    final store = DemoScope.of(tester.element(find.text('오늘의 약')));
    final v = store.visits.first;
    final before = store.dosesAt(v.id, DateTime.now(), '08:00');
    expect(before, hasLength(1)); // 데모: 아침은 이미 먹임
    await store.giveDose(v, '08:00');
    await tester.pumpAndSettle();
    expect(find.text('복용 기록이 2건 있어요'), findsOneWidget);
    expect(find.text('실제로 두 번 먹였는지 가족과 확인해 주세요'), findsOneWidget);
    expect(find.text('지우기'), findsNWidgets(2));
    // 두 번째(잘못 누른) 기록만 지운다: 확인 창은 지울 때만
    final second = store
        .dosesAt(v.id, DateTime.now(), '08:00')
        .firstWhere((d) => d.id != before.single.id);
    await tester.tap(find.byKey(ValueKey('dose-undo-${second.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '지우기').last);
    await tester.pumpAndSettle();
    final left = store.dosesAt(v.id, DateTime.now(), '08:00');
    expect(left.map((d) => d.id), [before.single.id]);
    expect(find.text('복용 기록이 2건 있어요'), findsNothing);
  });
}
