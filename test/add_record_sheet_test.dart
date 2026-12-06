import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/app.dart';
import 'package:geuttaedo_geuraetgae/screens/record_form_screen.dart';

void main() {
  testWidgets('+ 기록하기 시트: 렌더링, 작은 화면·확대 글꼴 넘침 검사, 메모로 이동', (tester) async {
    for (final font in {
      'Noto Sans KR': 'assets/fonts/NotoSansKR.ttf',
      'DM Sans': 'assets/fonts/DMSans.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: const GeuttaedoApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bottom-add')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('무엇을 기록할까요?'), findsOneWidget);
    for (final label in ['병원 · 약', '먹는 것', '일상', '메모']) {
      expect(find.text(label), findsWidgets);
    }
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('preview').create(recursive: true);
      await File(
        'preview/add_sheet.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // 작은 화면에서도 맨 아래 메모까지 스크롤해서 누를 수 있다
    final memo = find.text('무엇이든 짧게');
    await tester.ensureVisible(memo);
    await tester.pumpAndSettle();
    await tester.tap(memo);
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(find.text('무엇을 기록할까요?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
