import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/screens/auth_gate.dart';
import 'package:geuttaedo_geuraetgae/screens/daily_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/search_screen.dart';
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
    final image = await b.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('preview/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });

  testWidgets('찾기 대화는 탭을 옮겨도 남아요', (tester) async {
    await setup(tester, captureKey: key);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    final nav = Navigator.of(home);
    final chat = store.searchChat..add(('구토 몇 번?', null));
    // 답을 기다리는 중에 다른 탭에 있어도 답이 들어온다
    store.answerChat(
      chat,
      0,
      const SearchAnswer(filter: '구토', text: '구토 기록이 모두 2번 있어요.'),
    );
    nav.pushNamed('/search');
    await tester.pumpAndSettle();
    expect(find.text('구토 기록이 모두 2번 있어요.'), findsOneWidget);
    await shot(tester, 'search_kept');
    nav.popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsNothing);
    nav.pushNamed('/search');
    await tester.pumpAndSettle();
    expect(find.text('구토 기록이 모두 2번 있어요.'), findsOneWidget);
  });

  testWidgets('하단바로 탭을 옮기면 애니메이션 없이 바로 바뀌어요', (tester) async {
    await setup(tester);
    final home = tester.element(find.byType(HomeScreen));
    Navigator.of(home).pushNamed('/search');
    // 두 프레임 안에 새 화면이 제자리에 있고 홈은 가려진다
    await tester.pump();
    await tester.pump();
    expect(tester.getTopLeft(find.byType(SearchScreen)), Offset.zero);
    expect(find.byType(HomeScreen), findsNothing);
    Navigator.of(home).popUntil((r) => r.isFirst);
    await tester.pump();
    await tester.pump();
    expect(find.byType(SearchScreen), findsNothing);
    expect(tester.getTopLeft(find.byType(HomeScreen)), Offset.zero);
    await tester.pumpAndSettle();
  });

  testWidgets('지난 날 컨디션을 기록 탭에서 남겨요', (tester) async {
    await setup(tester, captureKey: key);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    store.selectedDate = DateTime.now().subtract(const Duration(days: 40));
    final m = store.selectedDate;
    final day = DateTime(m.year, m.month, 3);
    Navigator.of(home).pushNamed('/history');
    await tester.pumpAndSettle();
    expect(find.text('별로'), findsNothing);
    await tapText(tester, '3');
    await tapText(tester, '별로');
    expect(store.moodOf(store.selectedPetId, day), Mood.bad);
    await shot(tester, 'past_mood');
  });

  testWidgets('홈 일정 제목, 프로필 체중을 눌러 고치기', (tester) async {
    await setup(tester, captureKey: key);
    await shot(tester, 'home_titles');
    expect(find.text('다가오는 일정'), findsOneWidget);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    store.offline = true;
    Navigator.of(home).pushNamed('/pet');
    await tester.pumpAndSettle();
    await shot(tester, 'profile_weight');
    await tapText(tester, store.weights.first.weightText);
    expect(find.byType(DailyFormScreen), findsOneWidget);
    expect(find.text('이 기록 삭제'), findsOneWidget);
    Navigator.of(home).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    store.selectDate(DateTime.now());
    await tester.pumpAndSettle();
    expect(find.text('다시 연결'), findsOneWidget);
    await shot(tester, 'home_offline');
  });

  testWidgets('비밀번호를 잊었어요: 이메일이 비면 먼저 적으라고 알려요', (tester) async {
    await setup(tester);
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: const LoginScreen()),
    );
    await tester.pumpAndSettle();
    await tapText(tester, '비밀번호를 잊었어요');
    expect(find.textContaining('이메일을 먼저 적어 주세요'), findsOneWidget);
    await shot(tester, 'login_forgot');
    await tester.pumpWidget(NewPasswordScreen(onDone: () {}));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'abcdef');
    await tapText(tester, '비밀번호 바꾸기');
    expect(find.text('비밀번호가 서로 달라요.'), findsOneWidget);
  });
}
