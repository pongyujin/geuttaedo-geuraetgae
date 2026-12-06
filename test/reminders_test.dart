import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/notifications_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/photos_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/prevention_screen.dart';
import 'package:geuttaedo_geuraetgae/services/notification_service.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'navigation_test.dart' show setup, tapText, TestPicker;

/// 사진 고르기는 실제 파일을 읽으므로 진짜 시간 안에서 누른다
Future<void> _takePhoto(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.tap(find.text('카메라로 찍기'));
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });
  await tester.pumpAndSettle();
}

DateTime _day(int offset) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + offset);
}

void main() {
  setUp(() => ImagePickerPlatform.instance = TestPicker());

  test('예방 일정: 했어요 → 주기대로 다음 날짜, 한 번만은 끝냄', () async {
    final store = DemoStore();
    final hw = store.preventions.firstWhere((p) => p.name == '심장사상충 약');
    final next = hw.next;
    await store.completePrevention(hw);
    // 예정일 즈음이면 예정일 기준으로 한 달 뒤
    expect(hw.next, Prevention.after(next, '매달'));
    expect(hw.last, _day(0));
    final once = store.preventionDraft()
      ..name = '건강검진'
      ..cycle = '한 번만';
    await store.savePrevention(once);
    await store.completePrevention(once);
    expect(once.done, isTrue);
    expect(store.upcoming.any((s) => s.title == '건강검진'), isFalse);
    // 달 끝 날짜는 다음 달 마지막 날로
    expect(
      Prevention.after(DateTime(2027, 1, 31), '매달'),
      DateTime(2027, 2, 28),
    );
    expect(
      Prevention.after(DateTime(2026, 11, 30), '3개월마다'),
      DateTime(2027, 2, 28),
    );
  });

  test('홈 일정은 예방 일정과 병원 재방문에서 온다', () {
    final store = DemoStore();
    final titles = store.upcoming.map((s) => s.title).toList();
    expect(titles.first, '심장사상충 약');
    expect(titles, contains('피검사 재검'));
    expect(titles, contains('광견병'));
  });

  test('휴대폰 알림 계획: 지켜보기 저녁 질문 + 예방 일정 미리 알림', () async {
    final store = DemoStore();
    final now = DateTime.now();
    final food = store.foodDraft()
      ..toFood = '사료 C'
      ..date = DateTime(now.year, now.month, now.day, 8);
    await store.saveFood(food);
    final morning = DateTime(now.year, now.month, now.day, 7);
    final plan = NotificationService.plan(
      store,
      NotifySettings(),
      now: morning,
    );
    final evening = plan.where((e) => e.title.contains('어땠나요')).toList();
    expect(evening.length, 3); // 오늘 · 내일 · 모레 저녁 8시
    expect(evening.first.at, DateTime(now.year, now.month, now.day, 20));
    expect(evening.first.body, contains('1일째'));
    // 심장사상충 약은 D-3, 미리 알림 '하루 전' → 이틀 뒤 오전 9시
    final hw = plan.firstWhere((e) => e.title.startsWith('심장사상충'));
    expect(hw.at, DateTime(now.year, now.month, now.day + 2, 9));
    expect(hw.title, '심장사상충 약 D-1');

    // 오늘 컨디션을 답하면 오늘 저녁 질문은 빠진다
    await store.setMood(Mood.good);
    final after = NotificationService.plan(
      store,
      NotifySettings(),
      now: morning,
    );
    expect(after.where((e) => e.title.contains('어땠나요')).length, 2);
    // 끄면 아무것도 없다
    expect(
      NotificationService.plan(
        store,
        NotifySettings(evening: false, prevention: false),
        now: morning,
      ),
      isEmpty,
    );
  });

  testWidgets('종 → 알림 화면: 지켜보기 바로 답하기, 모두 읽음', (tester) async {
    await setup(tester);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    await store.saveFood(store.foodDraft()..toFood = '사료 C');
    await tester.pumpAndSettle();
    expect(store.unreadCount, greaterThan(0));

    await tester.tap(find.byKey(const ValueKey('bell')));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('심장사상충 약 D-3'), findsOneWidget);
    expect(find.text('피검사 재검까지 17일'), findsOneWidget);
    expect(find.textContaining('사료를 바꾼 지 1일째'), findsOneWidget);

    await tapText(tester, '좋음');
    expect(store.todayMood, Mood.good);
    expect(find.textContaining("'좋음'으로 남겼어요"), findsOneWidget);

    await tapText(tester, '모두 읽음');
    expect(store.unreadCount, 0);
    expect(find.text('모두 읽음'), findsNothing);

    // 알림 설정 시트
    await tapText(tester, '알림 설정');
    expect(find.text('저녁 질문'), findsOneWidget);
    await tapText(tester, '저장하기');
    expect(tester.takeException(), isNull);
  });

  testWidgets('토리 탭 → 예방 일정: 했어요, 일정 추가', (tester) async {
    await setup(tester);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    Navigator.of(home).pushNamed('/pet');
    await tester.pumpAndSettle();
    expect(find.text('심장사상충 약 D-3 ›'), findsOneWidget);
    await tapText(tester, '예방 일정 관리');
    expect(find.byType(PreventionScreen), findsOneWidget);

    final hw = store.preventions.firstWhere((p) => p.name == '심장사상충 약');
    final before = hw.next;
    await tester.tap(find.text('했어요').first);
    await tester.pumpAndSettle();
    expect(hw.next, Prevention.after(before, '매달'));
    expect(find.text('완료'), findsOneWidget);

    await tapText(tester, '일정 추가');
    await tester.enterText(find.widgetWithText(TextField, '이름'), '진드기 약');
    await tapText(tester, '3개월마다');
    await tapText(tester, '3일 전');
    await tapText(tester, '추가하기');
    final added = store.preventions.firstWhere((p) => p.name == '진드기 약');
    expect(added.cycle, '3개월마다');
    expect(added.remind, '3일 전');
    expect(added.iconKind, 'bug');

    // 카드를 눌러 고치고 지우기
    await tapText(tester, '진드기 약');
    await tapText(tester, '이 일정 지우기');
    await tapText(tester, '삭제');
    expect(store.preventions.any((p) => p.name == '진드기 약'), isFalse);
  });

  testWidgets('병원 기록: 결과지 사진 붙이기 + 접종 · 예방 체크', (tester) async {
    await setup(tester);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    Navigator.of(home).pushNamed('/hospital');
    await tester.pumpAndSettle();

    await tapText(tester, '접종 · 예방');
    // 2주 안에 있는 심장사상충 약이 미리 체크된다
    expect(find.textContaining('어떤 예방이었나요?'), findsOneWidget);

    await tapText(tester, '결과지 · 다음 방문일 · 약');
    await tapText(tester, '결과지 · 영수증 사진');
    expect(find.byType(PhotosScreen), findsOneWidget);
    await _takePhoto(tester);
    expect(find.text('사진 1 · 어떤 사진인가요?'), findsOneWidget);
    await tapText(tester, '영수증');
    await tapText(tester, '사진 1장 붙이기');
    expect(find.text('1장'), findsOneWidget);

    final hw = store.preventions.firstWhere((p) => p.name == '심장사상충 약');
    final before = hw.next;
    await tapText(tester, '저장하기');
    final saved = store.visits.firstWhere((v) => v.reason == '접종 · 예방');
    expect(saved.photos.single.kind, '영수증');
    expect(saved.photos.single.bytes, isNotNull);
    expect(hw.next, Prevention.after(before, '매달'));
  });

  testWidgets('먹는 것 기록: 사진 · 금액', (tester) async {
    await setup(tester);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    Navigator.of(home).pushNamed('/food');
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '새 사료'), '사료 D');
    await tapText(tester, '사진 · 금액');
    await tapText(tester, '사진');
    expect(find.text('사진'), findsWidgets);
    await _takePhoto(tester);
    await tapText(tester, '사진 1장 붙이기');
    expect(find.byType(PhotosScreen), findsNothing);
    expect(find.text('1장'), findsOneWidget);
    await tapText(tester, '저장하기');
    final saved = store.foods.firstWhere(
      (f) => f.toFood == '사료 D',
      orElse: () => throw StateError(store.foods.map((f) => f.title).join(',')),
    );
    expect(saved.photos.single.kind, '사진');
  });
}
