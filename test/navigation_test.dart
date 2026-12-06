import 'dart:io';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/app.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/record_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/analysis_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/history_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/record_detail_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/pet_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/profile_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/hospital_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/food_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/daily_form_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/photos_screen.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';

Future<void> setup(WidgetTester tester, {GlobalKey? captureKey}) async {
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

class TestPicker extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => XFile('assets/images/dog.png');
}

void main() {
  setUp(() {
    ImagePickerPlatform.instance = TestPicker();
  });
  testWidgets('기록 생성 → 분석값 수정 → 저장 → 상세 수정 → 삭제 및 반려견 관리', (tester) async {
    await setup(tester);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    final nav = Navigator.of(home);
    final originalCount = store.records.length;
    // 홈 → 하단바 가운데 + → 시트에서 건강 이상
    await tester.tap(find.byKey(const ValueKey('bottom-add')));
    await tester.pumpAndSettle();
    expect(find.text('무엇을 기록할까요?'), findsOneWidget);
    await tapText(tester, '건강 이상');
    expect(find.byType(RecordFormScreen), findsOneWidget);
    await tapText(tester, '사진 추가');
    expect(find.text('카메라로 찍기'), findsOneWidget);
    await tester.tap(find.text('앨범에서 고르기'));
    await tester.pumpAndSettle();
    // 사진 파일을 실제로 읽을 시간을 준다
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('다른 사진 고르기'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '테스트 사료');
    await tester.enterText(find.byType(TextField).last, '테스트 메모');
    // 분석 중 화면(퍼센트)이 끝나면 결과 화면으로 넘어간다
    await tapText(tester, 'AI로 사진 분석하기');
    expect(find.byType(AnalysisScreen), findsOneWidget);
    // 색상 줄을 눌러 시트에서 고른 뒤 확인
    await tapText(tester, '색상');
    await tapText(tester, '갈색');
    await tapText(tester, '이 값으로 바꾸기');
    await tapText(tester, '이대로 저장');
    expect(find.byType(RecordDetailScreen), findsOneWidget);
    expect(store.records.length, originalCount + 1);
    final saved = store.records.first;
    expect(saved.food, '테스트 사료');
    expect(saved.color, '갈색 계열');
    await tapText(tester, '기록 수정하기');
    await tester.enterText(find.byType(TextField).last, '수정된 메모');
    await tapText(tester, '수정한 내용 저장');
    expect(find.byType(RecordDetailScreen), findsOneWidget);
    expect(find.text('수정된 메모'), findsOneWidget);
    // 삭제는 화면 안 확인 칸에서 한 번 더 묻는다
    await tapText(tester, '삭제');
    await tapText(tester, '취소');
    expect(store.record(saved.id), isNotNull);
    await tapText(tester, '삭제');
    await tapText(tester, '삭제');
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(store.record(saved.id), isNull);

    // 병원 기록: 저장하면 지출과 일정에 들어간다
    final visitCount = store.visits.length;
    nav.pushNamed('/hospital');
    await tester.pumpAndSettle();
    expect(find.byType(HospitalFormScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '테스트병원');
    await tapText(tester, '엑스레이');
    await tester.enterText(find.byType(TextField).last, '12000');
    await tapText(tester, '저장하기');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.visits.length, visitCount + 1);
    expect(store.visits.last.clinic, '테스트병원');
    expect(store.visits.last.tests, ['엑스레이']);
    expect(store.visits.last.cost, 12000);
    expect(
      store.monthExpenses.where((e) => e.amount == 12000 && e.category == '병원'),
      hasLength(1),
    );

    // 먹는 것: 새 간식 → 지출과 기록 목록에 들어간다
    nav.pushNamed('/food');
    await tester.pumpAndSettle();
    expect(find.byType(FoodFormScreen), findsOneWidget);
    await tapText(tester, '새 간식');
    await tester.enterText(find.byType(TextField).first, '오리 육포');
    await tapText(tester, '많이');
    await tapText(tester, '저장하기');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.foods.last.title, '새 간식 · 오리 육포');
    expect(store.foods.last.amount, '많이');
    expect(store.watching?.snack, '오리 육포');

    // 일상: 산책 시간 +5분, 배변 고르기
    nav.pushNamed('/daily');
    await tester.pumpAndSettle();
    expect(find.byType(DailyFormScreen), findsOneWidget);
    final before = store.dailyDraft().minutes;
    await tester.tap(find.byTooltip('5분 늘리기'));
    await tester.pumpAndSettle();
    await tapText(tester, '소변');
    await tapText(tester, '신나게');
    await tapText(tester, '저장하기');
    expect(store.dailies.last.minutes, before + 5);
    expect(store.dailies.last.potty, ['소변']);
    expect(store.dailies.last.walkMood, '신나게');

    // 찾기: 기록에 있는 것만 답한다
    nav.pushNamed('/search');
    await tester.pumpAndSettle();
    await tapText(tester, '피검사 마지막으로 한 게 언제야?');
    expect(find.textContaining('찾은 조건 · 병원 · 피검사'), findsOneWidget);
    expect(find.textContaining('OO동물병원'), findsWidgets);
    nav.pop();
    await tester.pumpAndSettle();

    // 반려견 탭 → 수정 → 반려견 관리
    nav.pushNamed('/pet');
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    await tapText(tester, '수정');
    expect(find.byType(PetScreen), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '토리 수정');
    await tapText(tester, '저장');
    expect(store.pet.name, '토리 수정');
    await tapText(tester, '+ 추가');
    await tester.enterText(find.byType(TextFormField).first, '콩이');
    await tapText(tester, '저장');
    expect(store.pets.length, 2);
    expect(store.pet.name, '콩이');
    nav.pushNamedAndRemoveUntil('/history', (r) => r.isFirst);
    await tester.pumpAndSettle();
    expect(find.textContaining('아직 남긴 기록이 없어요'), findsOneWidget);
    // 알림 띠(스낵바)가 사라질 때까지 기다린다
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('모든 화면 렌더링 및 320px 확대 글꼴 검사', (tester) async {
    final key = GlobalKey();
    await setup(tester, captureKey: key);
    final context = tester.element(find.byType(HomeScreen));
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
      ('/pets', null),
      ('/hospital', null),
      ('/hospital', store.visits.first),
      ('/food', null),
      ('/food', store.foods.first),
      ('/daily', null),
      ('/daily', store.dailies.firstWhere((d) => d.type == 'weight')),
      ('/daily', store.dailies.firstWhere((d) => d.type == 'groom')),
      ('/search', null),
      ('/summary', null),
      ('/server', null),
      ('/photos', PhotosArgs(photos: store.visits.first.photos)),
      ('/prevention', null),
      ('/report', null),
      ('/notifications', null),
    ];
    for (var i = 0; i < routes.length; i++) {
      if (i > 0) nav.pushNamed(routes[i].$1, arguments: routes[i].$2);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: routes[i].$1);
      // 아이폰의 상단 센서 영역과 하단 홈 인디케이터를 함께 재현합니다.
      tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: '아이폰 안전 영역 ${routes[i].$1}',
      );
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
