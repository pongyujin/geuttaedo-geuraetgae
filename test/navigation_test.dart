import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/app.dart';
import 'package:geuttaedo_geuraetgae/components/record_type_card.dart';
import 'package:geuttaedo_geuraetgae/screens/record_type_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/record_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/analysis_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/similar_records_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/history_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/record_detail_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/pet_screen.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';

Future<void> setup(WidgetTester tester, {GlobalKey? captureKey}) async {
  for (final font in {
    'Noto Sans KR': 'assets/fonts/NotoSansKR.ttf',
    'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
  }.entries) {
    await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
  }
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(402, 874);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    RepaintBoundary(key: captureKey, child: const GeuttaedoApp()),
  );
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String label) async {
  final finder = find.text(label).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('기록 생성 → 분석값 수정 → 저장 → 상세 수정 → 삭제 및 반려견 관리', (tester) async {
    await setup(tester);
    final store = DemoScope.of(tester.element(find.byType(RecordTypeScreen)));
    final originalCount = store.records.length;
    await tester.tap(find.byType(RecordTypeCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormScreen), findsOneWidget);
    await tapText(tester, '사진을 추가해 주세요');
    await tapText(tester, '예시 사진 사용');
    await tester.enterText(find.byType(TextField).first, '테스트 사료');
    await tester.enterText(find.byType(TextField).last, '테스트 메모');
    await tapText(tester, 'AI로 사진 분석하기');
    expect(find.byType(AnalysisScreen), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tapText(tester, '갈색 계열');
    await tapText(tester, '수정한 내용으로 저장');
    expect(find.byType(SimilarRecordsScreen), findsOneWidget);
    expect(store.records.length, originalCount + 1);
    final saved = store.records.first;
    expect(saved.food, '테스트 사료');
    expect(saved.color, '갈색 계열');
    await tapText(tester, '전체 건강 기록 보기');
    expect(find.byType(HistoryScreen), findsOneWidget);
    // 같은 날짜에 예시 기록과 새 기록이 모두 있으므로 저장된 ID로 상세를 엽니다.
    Navigator.of(
      tester.element(find.byType(HistoryScreen)),
    ).pushNamed('/detail', arguments: saved.id);
    await tester.pumpAndSettle();
    await tapText(tester, '기록 수정하기');
    await tester.enterText(find.byType(TextField).last, '수정된 메모');
    await tapText(tester, '수정한 내용 저장');
    expect(find.byType(RecordDetailScreen), findsOneWidget);
    expect(find.text('수정된 메모'), findsOneWidget);
    await tapText(tester, '삭제');
    await tapText(tester, '취소');
    expect(store.record(saved.id), isNotNull);
    await tapText(tester, '삭제');
    await tapText(tester, '삭제');
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(store.record(saved.id), isNull);
    await tapText(tester, '토리 ▼');
    expect(find.byType(PetScreen), findsOneWidget);
    await tapText(tester, '프로필 수정 ›');
    await tester.enterText(find.byType(TextFormField).first, '토리 수정');
    await tapText(tester, '저장');
    expect(store.pet.name, '토리 수정');
    await tapText(tester, '+ 추가');
    await tester.enterText(find.byType(TextFormField).first, '콩이');
    await tapText(tester, '저장');
    expect(store.pets.length, 2);
    expect(store.pet.name, '콩이');
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.text('이 날짜에 남긴 기록이 없어요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('7개 화면 렌더링 및 320px 확대 글꼴 검사', (tester) async {
    final key = GlobalKey();
    await setup(tester, captureKey: key);
    final context = tester.element(find.byType(RecordTypeScreen));
    final nav = Navigator.of(context);
    final store = DemoScope.of(context);
    final routes = <(String, Object?)>[
      ('/', null),
      ('/record', store.draft()),
      ('/analysis', store.records.first.copy()),
      ('/similar', 'today'),
      ('/history', null),
      ('/detail', 'today'),
      ('/pet', null),
    ];
    for (var i = 0; i < routes.length; i++) {
      if (i > 0) nav.pushNamed(routes[i].$1, arguments: routes[i].$2);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: routes[i].$1);
      // 아이폰의 상단 센서 영역과 하단 홈 인디케이터를 함께 재현합니다.
      tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '아이폰 안전 영역 ${routes[i].$1}');
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('preview').create(recursive: true);
        await File(
          'preview/screen_${i + 1}.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '작은 화면 ${routes[i].$1}');
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetPadding();
      tester.view.physicalSize = const Size(402, 874);
      await tester.pumpAndSettle();
      if (i > 0) {
        nav.pop();
        await tester.pumpAndSettle();
      }
    }
  });
}
