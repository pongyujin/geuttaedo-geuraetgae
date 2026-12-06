import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/record_detail_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/search_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/similar_records_screen.dart';
import 'package:geuttaedo_geuraetgae/services/record_search.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'navigation_test.dart' show setup, tapText;

void main() {
  final key = GlobalKey();
  Future<void> shot(
    WidgetTester tester,
    String name,
  ) => tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('preview/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });

  testWidgets('구토도 사진 없이 저장되고, 특징은 미확인으로 남아요', (tester) async {
    await setup(tester, captureKey: key);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    Navigator.of(home).pushNamed('/record', arguments: store.draft());
    await tester.pumpAndSettle();
    expect(find.text('AI로 사진 분석하기'), findsNothing);
    await shot(tester, 'form_vomit');
    await tapText(tester, '구토 기록 저장하기');
    expect(find.byType(RecordDetailScreen), findsOneWidget);
    final saved = store.records.first;
    expect([saved.kind, saved.hasPhoto], ['구토', false]);
    expect(
      [saved.color, saved.foam, saved.solid, saved.red],
      ['미확인', '미확인', '미확인', '미확인'],
    );
    expect(find.text('사진 추가'), findsOneWidget);
    expect(find.text('비슷했던 과거 기록'), findsNothing);
    await shot(tester, 'detail_no_photo');
  });

  testWidgets('홈에서 질문을 누르면 찾기 탭이 바로 답해요', (tester) async {
    await setup(tester, captureKey: key);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    expect(find.text('전에 비슷했던 날 찾기'), findsOneWidget);
    await shot(tester, 'home_find');
    final qs = findQuestions(store);
    expect(qs, hasLength(2));
    for (final q in qs) {
      expect(searchRecords(q, store).cards, isNotEmpty, reason: q);
    }
    await tapText(tester, qs.first);
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(store.searchChat.single.$1, qs.first);
    expect(store.searchChat.single.$2, isNotNull);
    store.records.clear();
    store.visits.clear();
    store.foods.clear();
    expect(findQuestions(store).where((q) => q.contains('구토')), isEmpty);
  });

  test('같은 점 · 다른 점: 모르는 항목은 빼요', () {
    HealthRecord r(String id, {String foam = '있음', String meal = '공복'}) =>
        HealthRecord(
          id: id,
          petId: 'tori',
          date: DateTime(2026, 9, 1),
          foam: foam,
          meal: meal,
          red: '미확인',
        );
    final (same, diff) = compareRecords(r('a'), r('b', foam: '없음', meal: '모름'));
    expect(same, ['노란색', '고형물 있음']);
    expect(diff, [(label: '거품', now: '있음', then: '없음')]);
    expect(
      compareRecords(r('a', meal: '식사 후'), r('b', meal: '식후')).$1,
      contains('식사 후'),
    );
  });

  testWidgets('유사 기록 카드에 같은 점 · 다른 점 · 이후가 보여요', (tester) async {
    await setup(tester, captureKey: key);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    final past = store.record('past1')!.date;
    await store.setMood(
      Mood.okay,
      on: DateTime(past.year, past.month, past.day + 1),
    );
    Navigator.of(home).pushNamed('/similar', arguments: 'today');
    await tester.pumpAndSettle();
    expect(find.textContaining('5가지가 같아요'), findsOneWidget);
    expect(find.text('사진이 있는 기록을 기준으로 비교했어요'), findsOneWidget);
    expect(find.textContaining('3가지가 같아요'), findsNWidgets(2));
    expect(find.text('그때 식사 후'), findsNWidgets(2));
    expect(find.textContaining('컨디션 보통'), findsOneWidget);
    expect(find.text('이후 5일 동안 남긴 기록이 없어요'), findsNWidgets(2));
    await shot(tester, 'similar_compare');
    store.record('past3')!.hasPhoto = false;
    Navigator.of(home).pushReplacementNamed('/similar', arguments: 'today');
    await tester.pumpAndSettle();
    expect(find.textContaining('사진 없는 구토 기록 1개'), findsOneWidget);
    expect(find.textContaining('가지가 같아요'), findsNWidgets(2));
    await shot(tester, 'similar_scope');
  });
}
