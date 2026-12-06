import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/screens/search_screen.dart';
import 'package:geuttaedo_geuraetgae/services/record_search.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';

/// 찾기 도우미: 서버 조건으로 기록 거르기, used_ids 순 카드, 서버가 꺼졌을 때 낱말 검색 폴백

DateTime day(int month, int d, [int hour = 9]) =>
    DateTime(2026, month, d, hour);

/// 예시 기록을 비우고 시험용 기록만 넣는다
DemoStore testStore() {
  final store = DemoStore();
  store.records
    ..clear()
    ..addAll([
      HealthRecord(
        id: 'r1',
        petId: 'tori',
        date: day(10, 2),
        memo: '아침에 노란 거품',
      ),
      HealthRecord(id: 'r2', petId: 'tori', date: day(11, 1), meal: '식사 후'),
      HealthRecord(
        id: 'm1',
        petId: 'tori',
        date: day(11, 5),
        kind: '메모',
        memo: '발톱 깎음',
      ),
    ]);
  store.visits
    ..clear()
    ..addAll([
      HospitalVisit(
        id: 'v1',
        petId: 'tori',
        date: day(10, 3, 15),
        clinic: '튼튼동물병원',
        tests: ['피검사'],
      ),
      HospitalVisit(
        id: 'v2',
        petId: 'tori',
        date: day(11, 10, 15),
        clinic: '튼튼동물병원',
        reason: '정기검진',
      ),
    ]);
  store.foods.clear();
  store.dailies.clear();
  return store;
}

class FakeApi implements SearchApi {
  FakeApi(this.planJson, {this.usedIds = const [], this.fail = false});
  final Map<String, dynamic> planJson;
  final List<String> usedIds;
  final bool fail;
  final gate = Completer<void>.sync(); // 테스트가 풀어 줄 때까지 기다리는 서버
  bool waits = false, slow = false;
  int warmed = 0;
  List<Map<String, String>>? sent;

  @override
  Future<void> warm() async => warmed++;

  @override
  Future<SearchPlan> plan(String question, DateTime today) async {
    if (waits) await gate.future;
    if (slow) throw TimeoutException('늦음');
    if (fail) throw const FormatException('서버 꺼짐');
    return SearchPlan.fromJson(planJson);
  }

  @override
  Future<({String text, List<String> usedIds})> answer(
    String question,
    List<Map<String, String>> records,
  ) async {
    sent = records;
    return (text: '찾은 답이에요.', usedIds: usedIds);
  }
}

void main() {
  test('구토 → 3일 안 병원: 쌍으로 찾고, 3일 넘게 떨어진 병원은 빼요', () {
    final store = testStore();
    final found = applySearchPlan(
      SearchPlan.fromJson({
        'kinds': ['건강 이상'],
        'then_kinds': ['병원·약'],
        'within_days': 3,
        'keywords': ['구토'],
        'limit': 3,
      }),
      store,
    );
    expect(found.map(searchId), ['r1', 'v1']); // r2(11/1) → v2(11/10)는 9일 뒤라 빠짐
  });

  test('피검사: 낱말이 기록 속 검사 목록과 맞아요', () {
    final found = applySearchPlan(
      SearchPlan.fromJson({
        'kinds': ['병원·약'],
        'keywords': ['피검사'],
        'limit': 1,
      }),
      testStore(),
    );
    expect(found.map(searchId), ['v1']);
  });

  test('컨디션 별로 · 기간 거르기', () async {
    final store = testStore();
    await store.setMood(Mood.bad);
    final bad = applySearchPlan(
      SearchPlan.fromJson({
        'kinds': ['컨디션'],
        'condition': '별로',
      }),
      store,
    );
    expect(bad.single.mood, Mood.bad);
    final november = applySearchPlan(
      SearchPlan.fromJson({
        'kinds': ['건강 이상'],
        'date_from': '2026-11-01',
        'date_to': '2026-11-30',
      }),
      store,
    );
    expect(november.map(searchId), ['r2']);
  });

  test('서버 답의 used_ids 순서대로 카드, 없는 id는 무시', () async {
    final api = FakeApi(
      {
        'kinds': ['건강 이상'],
        'then_kinds': ['병원·약'],
        'within_days': 3,
        'filter_label': '구토 → 3일 안 병원 방문',
      },
      usedIds: ['v1', '없는기록', 'r1'],
    );
    final a = await SearchAssistant(api: api).ask('토해서 병원 간 거', testStore());
    expect(a.filter, '구토 → 3일 안 병원 방문');
    expect(a.cards.map(searchId), ['v1', 'r1']);
    expect(a.offline, isFalse);
    expect(
      api.sent!.first.keys,
      containsAll(['id', 'date', 'kind', 'title', 'sub']),
    );
  });

  test('찾은 기록이 없으면 서버에 묻지 않고 "찾지 못했어요"', () async {
    final api = FakeApi({
      'kinds': ['일상'],
      'keywords': ['수영'],
    });
    final a = await SearchAssistant(api: api).ask('수영 간 날', testStore());
    expect(a.text, notFoundText);
    expect(a.cards, isEmpty);
    expect(api.sent, isNull);
  });

  test('서버가 꺼져 있으면 낱말 검색으로 찾고 표시해요', () async {
    final a = await SearchAssistant(
      api: FakeApi({}, fail: true),
    ).ask('피검사 마지막으로 한 게 언제야?', testStore(), now: day(11, 19));
    expect(a.offline, isTrue);
    expect(a.cards.single.visit?.id, 'v1');
  });

  test('서버는 켜져 있는데 답이 늦으면 꺼졌다고 하지 않아요', () async {
    final a = await SearchAssistant(
      api: FakeApi({})..slow = true,
    ).ask('피검사 마지막으로 한 게 언제야?', testStore(), now: day(11, 19));
    expect(a.slow, isTrue);
    expect(a.offline, isFalse);
  });

  test('색이 들어간 질문: 서버가 켜져 있든 꺼져 있든 그 색만 찾아요', () async {
    final store = testStore();
    store.record('r2')!.color = '갈색 계열';
    const q = '지난번 노란색 구토는 언제였지?';
    final api = FakeApi(
      {
        'kinds': ['건강 이상'],
        'keywords': ['노란색', '구토'],
        'filter_label': '구토',
      },
      usedIds: ['r1', 'r2'],
    );
    final on = await SearchAssistant(api: api).ask(q, store);
    expect(api.sent, isNull); // 색 질문의 답은 모델에 맡기지 않는다
    expect(on.text, '노란색으로 확인된 구토 기록은 1건이에요.\n10월 2일에 있었어요.');
    expect(on.cards.map(searchId), ['r1']);
    expect(on.filter, '구토 · 노란색');
    expect(on.note, isNull);

    final off = await SearchAssistant(
      api: FakeApi({}, fail: true),
    ).ask(q, store, now: day(11, 19));
    expect(off.cards.map(searchId), ['r1']);
    expect(off.filter, contains('노란색'));

    // 색을 확인하지 않은 기록이 있으면 빠졌다고 알린다
    store.record('r2')!.color = '미확인';
    expect((await SearchAssistant(api: api).ask(q, store)).note, colorNote);
    final none = searchRecords('초록색 토 언제였지?', store, now: day(11, 19));
    expect(none.cards, isEmpty);
    expect(none.note, colorNote);

    // 횟수도 색으로 센다
    final count = await SearchAssistant(api: api).ask('노란 구토 몇 번 했어?', store);
    expect(count.text, contains('노란색 구토 기록이 모두 1번'));

    // 서버가 다른 종류로 알아들으면 색을 못 걸렀다고 알린다
    final other = FakeApi({
      'kinds': ['병원·약'],
    });
    expect(
      (await SearchAssistant(api: other).ask(q, store)).note,
      colorMissedNote,
    );
  });

  test('여러 색이 섞여 있어도 확인된 노란색만, 날짜는 기록 그대로', () async {
    final store = testStore();
    HealthRecord vomit(
      String id,
      DateTime date,
      String color, {
      String kind = '구토',
      String pet = 'tori',
      String memo = '',
    }) =>
        HealthRecord(id: id, petId: pet, date: date, kind: kind, memo: memo)
          ..color = color;
    store.records
      ..clear()
      ..addAll([
        vomit('y1', day(10, 8), '노란색 계열'),
        vomit('y2', day(10, 14), '노란색 계열'),
        vomit('brown', day(10, 15), '갈색 계열', memo: '노란 토는 아님'),
        vomit('white', day(10, 16), '흰색·투명 계열'),
        vomit('oldWhite', day(10, 17), '흰색 계열'),
        vomit('red', day(10, 18), '붉은색·분홍색 계열'),
        vomit('green', day(10, 19), '초록색 계열'),
        vomit('etc', day(10, 20), '기타', memo: '노란색이 섞임'),
        vomit('none', day(10, 21), '미확인', memo: '노란 거품'),
        vomit('diarrhea', day(10, 22), '노란색 계열', kind: '설사'),
        vomit('memo', day(10, 23), '노란색 계열', kind: '메모', memo: '노란 토'),
        vomit('other', day(10, 24), '노란색 계열', pet: '다른개'),
      ]);
    const q = '지난번 노란색 구토는 언제였지?';
    // 서버가 1개만 찾으라고 하고 낱말을 이상하게 뽑아도 노란 기록 전부를 찾는다
    final api = FakeApi({
      'kinds': ['건강 이상'],
      'keywords': ['노란 토'],
      'limit': 1,
      'filter_label': '구토 = 노란 토',
    });
    final off = FakeApi({}, fail: true);
    for (final a in [
      await SearchAssistant(api: api).ask(q, store),
      await SearchAssistant(api: off).ask(q, store, now: day(11, 19)),
    ]) {
      expect(a.filter, '구토 · 노란색');
      expect(a.cards.map(searchId), ['y2', 'y1']);
      expect(a.text, '노란색으로 확인된 구토 기록은 2건이에요.\n10월 8일과 10월 14일에 있었어요.');
      expect(a.note, colorNote);
    }
    // 4건이 넘으면 날짜를 늘어놓지 않고 전체 개수와 가장 최근 날짜
    final many = testStore();
    many.records.addAll([
      for (var d = 1; d <= 17; d++) vomit('n$d', day(10, d), '노란색 계열'),
    ]);
    many.records.removeWhere((r) => {'r1', 'r2'}.contains(r.id));
    final lots = await SearchAssistant(api: api).ask(q, many);
    expect(
      lots.text,
      '노란색으로 확인된 구토 기록은 17건이에요.\n가장 최근은 10월 17일이에요. 최근 4건을 보여드려요.',
    );
    expect(lots.cards.map(searchId), ['n17', 'n16', 'n15', 'n14']);
    final white = await SearchAssistant(api: api).ask('흰색 구토 언제였지?', store);
    expect(white.cards.map(searchId), ['oldWhite', 'white']);
    expect(
      (await SearchAssistant(api: api).ask('노란 구토 몇 번 했어?', store)).text,
      contains('모두 2번'),
    );
  });

  test('모델 문장의 날짜 · 간격 · 횟수가 기록과 다르면 쓰지 않아요', () {
    final found = testStore()
        .timeline()
        .where((e) => {'r1', 'v1'}.contains(searchId(e)))
        .toList();
    bool ok(String text) => answerMatchesRecords(text, found);
    expect(ok('10월 2일에 구토 기록이 있어요.'), isTrue);
    expect(ok('10월 2일에 있었고, 다음 날 10월 3일에 병원에 갔어요.'), isFalse);
    expect(ok('10월 4일에 구토 기록이 있어요.'), isFalse);
    expect(ok('6일 뒤에 또 있었어요.'), isFalse);
    expect(ok('구토 기록이 세 번 있어요.'), isFalse);
  });

  test('"언제" 질문은 모델 문장 대신 기록의 날짜로 답하고, 조건 문구를 다듬어요', () async {
    final a = await SearchAssistant(
      api: FakeApi(
        {
          'kinds': ['병원·약'],
          'keywords': ['피검사'],
          'filter_label': '병원 · 검사 = 피검사',
        },
        usedIds: ['v1'],
      ),
    ).ask('피검사 언제 했어?', testStore());
    expect(a.filter, '병원 · 피검사');
    expect(a.text, startsWith('10월 3일에 '));
  });

  test('구토 질문에 있는 색만 골라요', () {
    expect(questionColor('노란 토 했던 날'), '노란색 계열');
    expect(questionColor('토했을 때 투명했던 거'), '흰색·투명 계열');
    expect(questionColor('노란 봉투 사료 언제 샀지?'), isNull);
    expect(questionColor('토리 갈색 간식'), isNull);
    expect(questionColor('구토에 붉은 영역 있던 날'), isNull);
  });

  testWidgets('화면: 기다리는 동안 점 세 개, 폴백이면 안내 한 줄', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = testStore();
    final api = FakeApi({}, fail: true)..waits = true;
    await tester.pumpWidget(
      DemoScope(
        store: store,
        child: MaterialApp(home: SearchScreen(api: api)),
      ),
    );
    expect(api.warmed, 1); // 탭을 열면 모델을 미리 깨운다
    await tester.enterText(find.byType(TextField), '피검사 언제 했어?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(find.byType(TypingBubble), findsOneWidget);
    api.gate.complete();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.byType(TypingBubble), findsNothing);
    expect(find.text(offlineNote), findsOneWidget);
    // 답이 나오면 추천 질문은 접히고, 눌러야 다시 보인다
    expect(find.text('컨디션 안 좋았던 날 언제였지?'), findsNothing);
    await tester.ensureVisible(find.text('추천 질문 보기'));
    await tester.tap(find.text('추천 질문 보기'));
    await tester.pumpAndSettle();
    expect(find.text('컨디션 안 좋았던 날 언제였지?'), findsOneWidget);
  });
}
