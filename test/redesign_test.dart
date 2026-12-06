import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/app.dart';
import 'package:geuttaedo_geuraetgae/components/record_photo.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/services/korean.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';

/// 디자인의 핵심 약속 확인
/// - 사진은 기본으로 접혀 있고 불러오지 않는다
/// - 특징 카드로 한 항목만 바꾸고, 취소하면 그대로다
Future<DemoStore> open(WidgetTester tester, String route, Object? args) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(402, 874);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const GeuttaedoApp());
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(HomeScreen));
  Navigator.of(context).pushNamed(route, arguments: args);
  await tester.pumpAndSettle();
  return DemoScope.of(context);
}

Future<void> tap(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('홈에는 사진이 없다', (tester) async {
    await open(tester, '/history', null);
    expect(find.byType(RecordPhoto), findsNothing);
  });

  testWidgets('상세: 사진은 접혀 있다가 사진 보기로 펼친다', (tester) async {
    await open(tester, '/detail', 'today');
    expect(find.byType(RecordPhoto), findsNothing);
    await tap(tester, '사진 보기');
    expect(find.byType(RecordPhoto), findsOneWidget);
    await tap(tester, '사진 접기');
    expect(find.byType(RecordPhoto), findsNothing);
  });

  testWidgets('상세: 거품만 바꾸고 다른 특징은 그대로, 닫으면 변화 없음', (tester) async {
    final store = await open(tester, '/detail', 'today');
    final before = store.record('today')!;
    final color = before.color, solid = before.solid, red = before.red;
    final target = before.foam == '있음' ? '없음' : '있음';

    // 닫기: 값 유지
    await tap(tester, '거품');
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(store.record('today')!.foam, before.foam);

    // 확인: 거품만 변경
    await tap(tester, '거품');
    await tap(tester, target);
    await tap(tester, '이 값으로 바꾸기');
    final after = store.record('today')!;
    expect(after.foam, target);
    expect([after.color, after.solid, after.red], [color, solid, red]);
    expect(store.record('past1')!.foam, isNot(equals(null)));
  });

  testWidgets('유사 기록: 사진으로 비교를 눌러야 사진이 보인다', (tester) async {
    await open(tester, '/similar', 'today');
    expect(find.byType(RecordPhoto), findsNothing);
    await tap(tester, '사진으로 비교');
    expect(find.byType(RecordPhoto), findsNWidgets(2));
  });

  test('조사: 받침에 맞춰 붙인다', () {
    expect(ro('힐스z/d'), '힐스z/d로');
    expect(ro('로얄캐닌'), '로얄캐닌으로');
    expect(ro('닭가슴살'), '닭가슴살로');
    expect(ro('사료 B'), '사료 B로');
    expect(ro('ANF 6'), 'ANF 6으로');
    expect(josa('연어 간식', '을', '를'), '연어 간식을');
    expect(josa('치즈', '을', '를'), '치즈를');
    expect(josa('엄마', '은', '는'), '엄마는');
    expect(josa('사료 A', '이었', '였'), '사료 A였');
  });
}
