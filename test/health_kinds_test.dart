import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/screens/home_screen.dart';
import 'package:geuttaedo_geuraetgae/screens/record_detail_screen.dart';
import 'package:geuttaedo_geuraetgae/services/hospital_summary.dart';
import 'package:geuttaedo_geuraetgae/services/record_search.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'navigation_test.dart' show setup, tapText;

void main() {
  testWidgets('설사는 사진 없이 저장되고, 달력은 한국어', (tester) async {
    final key = GlobalKey();
    Future<void> shot(String name) => tester.runAsync(() async {
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await b.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('preview/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await setup(tester, captureKey: key);
    final home = tester.element(find.byType(HomeScreen));
    final store = DemoScope.of(home);
    Navigator.of(home).pushNamed('/record', arguments: store.draft());
    await tester.pumpAndSettle();
    await tapText(tester, '사진 추가');
    await shot('photo_sheet');
    await tester.tapAt(const Offset(200, 60));
    await tester.pumpAndSettle();
    await shot('form_vomit');
    expect(find.text('기침'), findsNothing);
    await tapText(tester, '설사');
    await shot('form_diarrhea');
    expect(find.text('AI로 사진 분석하기'), findsNothing);
    await tapText(tester, '바꾸기');
    expect(find.text('취소'), findsOneWidget);
    await shot('date_picker');
    await tapText(tester, '취소');
    await tapText(tester, '설사 기록 저장하기');
    expect(find.byType(RecordDetailScreen), findsOneWidget);
    final saved = store.records.first;
    expect(saved.kind, '설사');
    expect(saved.hasPhoto, isFalse);
    expect(saved.color, '미확인');
    expect(find.text('관찰 특징'), findsNothing);
    await shot('detail_diarrhea');
  });

  testWidgets('지난 예방 일정은 했어요를 누를 때까지 홈에 남아요', (tester) async {
    final key = GlobalKey();
    await setup(tester, captureKey: key);
    final store = DemoScope.of(tester.element(find.byType(HomeScreen)));
    final now = DateTime.now();
    final late = store.preventionDraft()
      ..name = '종합백신'
      ..next = DateTime(now.year, now.month, now.day - 20);
    await store.savePrevention(late);
    await tester.pumpAndSettle();
    expect(store.upcoming.first.title, '종합백신');
    expect(find.text('20일 지남'), findsOneWidget);
    await tester.runAsync(() async {
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await b.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'preview/home_late.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await store.completePrevention(late);
    expect(
      store.upcoming.any(
        (s) => s.date.isBefore(DateTime(now.year, now.month, now.day)),
      ),
      isFalse,
    );
  });

  group('횟수 질문', () {
    DemoStore store() {
      final s = DemoStore();
      s.records.clear();
      for (var i = 0; i < 19; i++) {
        s.records.add(
          HealthRecord(
            id: 'v$i',
            petId: s.selectedPetId,
            date: DateTime(2026, 9, 1 + i),
            meal: i < 4 ? '공복' : '식사 후',
          ),
        );
      }
      s.records.add(
        HealthRecord(
          id: 'c1',
          petId: s.selectedPetId,
          kind: '설사',
          meal: '모름',
          memo: '구토는 안 함',
          date: DateTime(2026, 9, 25),
        ),
      );
      return s;
    }

    SearchAnswer count(Map<String, dynamic> plan) =>
        countSearchPlan(SearchPlan.fromJson(plan), store());

    test('limit와 상관없이 모두 세고, 구토와 설사을 섞지 않아요', () {
      final a = count({
        'kinds': ['건강 이상'],
        'keywords': ['구토'],
        'limit': 5,
      });
      expect(a.text, contains('구토 기록이 모두 19번'));
      expect(a.text, contains('9월 19일'));
      expect(
        count({
          'kinds': ['건강 이상'],
          'keywords': ['설사'],
        }).text,
        contains('모두 1번'),
      );
      expect(
        count({
          'kinds': ['건강 이상'],
          'keywords': ['공복', '설사'],
        }).text,
        notFoundText,
      );
    });

    test('다른 낱말 · 기간도 함께 걸러요', () {
      expect(
        count({
          'kinds': ['건강 이상'],
          'keywords': ['공복', '구토'],
        }).text,
        contains('모두 4번'),
      );
      expect(
        count({
          'kinds': ['건강 이상'],
          'keywords': ['토했'],
          'date_from': '2026-09-10',
          'date_to': '2026-09-30',
        }).text,
        contains('모두 10번'),
      );
    });

    test('횟수 질문만 골라요', () {
      for (final q in ['구토 몇 번 했어?', '이번 달 산책 횟수', '병원 몇번 갔어?']) {
        expect(isCountQuestion(q), isTrue, reason: q);
      }
      for (final q in ['구토 언제 했어?', '몇 번째 병원이야?', '며칠 전에 토했어?']) {
        expect(isCountQuestion(q), isFalse, reason: q);
      }
    });
  });

  test('병원 요약: 설사은 횟수에 들어가고 구토 특징은 붙지 않아요', () {
    final s = DemoStore();
    final cough = HealthRecord(
      id: 'c',
      petId: s.selectedPetId,
      kind: '설사',
      meal: '모름',
      date: DateTime(2026, 9, 25),
    );
    final text = buildHospitalSummary(
      s.pet,
      [cough],
      rangeLabel: '전체',
      now: DateTime(2026, 10, 1),
    ).toText();
    expect(text, contains('설사 1회'));
    expect(text, isNot(contains('특징 미확인')));
  });
}
