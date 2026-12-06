import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/components/screen_parts.dart';
import 'package:geuttaedo_geuraetgae/screens/daily_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/food_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/hospital_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/record_form_screen.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'navigation_test.dart' show setup, tapText;

void main() {
  testWidgets('입력하다 뒤로 가면 묻고, 바뀐 게 없으면 바로 나가요', (tester) async {
    final key = GlobalKey();
    await setup(tester, captureKey: key);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    final nav = Navigator.of(home);
    for (final (route, args, type) in [
      ('/record', store.draft(), RecordFormScreen),
      ('/record', store.draft(kind: '메모'), RecordFormScreen),
      ('/hospital', null, HospitalFormScreen),
      ('/food', null, FoodFormScreen),
      ('/daily', null, DailyFormScreen),
    ]) {
      nav.pushNamed(route, arguments: args);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      expect(find.byType(type), findsNothing, reason: '$route 그대로');

      nav.pushNamed(route, arguments: args);
      await tester.pumpAndSettle();
      final field = find.byType(TextField).last;
      await tester.ensureVisible(field);
      await tester.enterText(field, '123');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      expect(find.text('저장하지 않고 나갈까요?'), findsOneWidget, reason: route);
      if (route == '/hospital') {
        await tester.runAsync(() async {
          final b =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await b.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'preview/discard.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tapText(tester, '계속 쓰기');
      expect(find.byType(type), findsOneWidget);
      expect(find.text('123'), findsOneWidget);
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      await tapText(tester, '나가기');
      expect(find.byType(type), findsNothing);
    }
  });

  testWidgets('빈 병원 기록은 저장되지 않아요', (tester) async {
    await setup(tester);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    final count = store.visits.length;
    Navigator.of(home).pushNamed('/hospital');
    await tester.pumpAndSettle();
    await tapText(tester, '저장하기');
    expect(find.text('병원 이름이나 방문 이유 중 하나는 남겨 주세요.'), findsOneWidget);
    expect(store.visits.length, count);
    // 안내가 사라진 뒤 다시 저장
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapText(tester, '정기검진');
    await tapText(tester, '저장하기');
    expect(store.visits.length, count + 1);
  });

  testWidgets('미래 시간은 지금으로 맞춰요 · 식사 상태는 모름에서 시작', (tester) async {
    await setup(tester);
    final context = tester.element(find.byType(HomeScreen));
    final now = DateTime.now();
    final fixed = notFuture(context, now.add(const Duration(hours: 3)));
    expect(fixed.isAfter(DateTime.now()), isFalse);
    final past = now.subtract(const Duration(days: 1));
    expect(notFuture(context, past), past);
    await tester.pumpAndSettle();
    expect(DemoScope.of(context).draft().meal, '모름');
  });
}
