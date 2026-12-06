import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import '../state/demo_store.dart';
import 'platform_http.dart';
import 'server_config.dart';
import 'korean.dart';

/// 찾기 도우미의 답 하나. 저장된 기록에서 찾은 것만 담는다.
class SearchAnswer {
  const SearchAnswer({
    required this.filter,
    required this.text,
    this.cards = const [],
    this.offline = false,
    this.slow = false,
    this.note,
  });
  final String filter; // 화면에 보여주는 "찾은 조건"
  final String text;
  final List<TimelineEntry> cards;
  final bool offline; // AI 서버 없이 낱말로만 찾았을 때
  final String? note; // 찾은 범위 안내 (색을 확인하지 않은 기록은 뺐다 등)
  final bool slow; // 서버는 켜져 있는데 답이 늦어 낱말로 찾았을 때
}

const notFoundText = '저장된 기록에서 찾지 못했어요.';
const offlineNote = 'AI 서버와 연결되지 않아 낱말로만 찾았어요';
const slowNote = 'AI 답이 늦어져 낱말로만 찾았어요. 잠시 뒤 다시 물어봐 주세요';

// ───────────────────────── 서버 AI 찾기 ─────────────────────────
// 질문 → (서버) 검색 조건 → (앱) 기록 거르기 → (서버) 찾은 기록만 보고 답 문장

/// 서버가 질문에서 뽑은 검색 조건 (`POST /search/plan`)
class SearchPlan {
  const SearchPlan({
    this.kinds = const [],
    this.thenKinds = const [],
    this.withinDays,
    this.dateFrom,
    this.dateTo,
    this.keywords = const [],
    this.condition,
    this.oldestFirst = false,
    this.limit = 5,
    this.label = '',
  });
  final List<String> kinds, thenKinds; // 건강 이상 / 병원·약 / 먹는 것 / 일상 / 메모 / 컨디션
  final int? withinDays;
  final DateTime? dateFrom, dateTo; // 둘 다 그날 포함
  final List<String> keywords;
  final String? condition; // 좋음 / 보통 / 별로
  final bool oldestFirst;
  final int limit;
  final String label;

  static List<String> _list(Object? v) => v is List
      ? [
          for (final x in v)
            if (x is String && x.isNotEmpty) x,
        ]
      : [];
  static DateTime? _date(Object? v) => v is String
      ? DateTime.tryParse(v.length > 10 ? v.substring(0, 10) : v)
      : null;

  factory SearchPlan.fromJson(Map<String, dynamic> j) {
    final kinds = _list(j['kinds']);
    final keywords = _list(j['keywords']);
    final limit = j['limit'];
    final within = j['within_days'];
    return SearchPlan(
      kinds: kinds,
      thenKinds: _list(j['then_kinds']),
      withinDays: within is int ? within : null,
      dateFrom: _date(j['date_from']),
      dateTo: _date(j['date_to']),
      keywords: keywords,
      condition: j['condition'] is String ? j['condition'] as String : null,
      oldestFirst: j['sort'] == 'oldest',
      limit: limit is int ? limit.clamp(1, 10) : 5,
      label:
          j['filter_label'] is String &&
              (j['filter_label'] as String).isNotEmpty
          ? j['filter_label'] as String
          : [...kinds, ...keywords].join(' · '),
    );
  }
}

/// 서버의 찾기 도우미 API. 테스트에서는 가짜로 바꿔 끼운다.
abstract class SearchApi {
  /// 찾기 탭을 열 때 모델을 미리 깨운다. 실패해도 된다.
  Future<void> warm();
  Future<SearchPlan> plan(String question, DateTime today);
  Future<({String text, List<String> usedIds})> answer(
    String question,
    List<Map<String, String>> records,
  );
}

/// 맥 로컬 서버(Qwen3-VL-8B 글 전용)에 묻는다. 켜져 있는지는 5초 안에 확인하고,
/// 켜져 있으면 조건(plan)은 55초, 답(answer)은 15초까지 기다린다(쉬던 모델은 첫 답이 느리다).
class ServerSearchApi implements SearchApi {
  ServerSearchApi({this.clientFactory, this.tokenProvider});
  final http.Client Function()? clientFactory;
  final Future<String> Function()? tokenProvider;
  static const timeout = Duration(seconds: 15);
  static const planTimeout = Duration(seconds: 55); // iOS 요청 제한 60초 안쪽

  Future<String> _token() async {
    if (tokenProvider != null) return tokenProvider!();
    final auth = Supabase.instance.client.auth;
    var session = auth.currentSession;
    if (session == null) throw const FormatException('로그인이 필요해요.');
    if (session.isExpired) session = (await auth.refreshSession()).session;
    if (session == null) throw const FormatException('다시 로그인해 주세요.');
    return session.accessToken;
  }

  /// 서버가 켜져 있는지. 꺼져 있으면 오래 기다리지 않고 바로 알 수 있게 한다.
  /// 맥 이름(.local)으로 안 되면 기억해 둔 와이파이 주소로 한 번 더 확인하고 그 주소를 쓴다.
  Future<void> _checkAlive() async {
    try {
      await _health(ServerConfig.url);
    } catch (_) {
      final host = Uri.parse(ServerConfig.url).host.toLowerCase();
      if (!host.endsWith('.local')) rethrow;
      final fallback = ServerConfig.fallbackUrl;
      await _health(fallback);
      ServerConfig.url = fallback;
    }
  }

  Future<void> _health(String base) async {
    final client = clientFactory?.call() ?? createPlatformClient();
    try {
      final response = await client
          .get(Uri.parse('${ServerConfig.validate(base)}/health'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) throw const FormatException('서버 응답 없음');
      final health = jsonDecode(utf8.decode(response.bodyBytes));
      if (health is! Map || health['backend'] != 'mlx') {
        throw const FormatException('찾기 서버가 아니에요.');
      }
      await ServerConfig.learn(health);
    } on TimeoutException {
      throw const FormatException('서버 응답 없음');
    } finally {
      client.close();
    }
  }

  @override
  Future<void> warm() async {
    await _post('/search/warm', {'today': _iso(DateTime.now())});
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Object body, [
    Duration limit = timeout,
  ]) async {
    final token = await _token();
    final client = clientFactory?.call() ?? createPlatformClient();
    try {
      final uri = Uri.parse('${ServerConfig.validate(ServerConfig.url)}$path');
      final response = await client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(limit);
      if (response.statusCode != 200) {
        throw FormatException('찾기 서버 응답 ${response.statusCode}');
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) {
        throw const FormatException('찾기 서버 응답 형식이 달라요.');
      }
      return data;
    } finally {
      client.close();
    }
  }

  @override
  Future<SearchPlan> plan(String question, DateTime today) async {
    await _checkAlive();
    return SearchPlan.fromJson(
      await _post('/search/plan', {
        'question': question,
        'today': _iso(today),
      }, planTimeout),
    );
  }

  @override
  Future<({String text, List<String> usedIds})> answer(
    String question,
    List<Map<String, String>> records,
  ) async {
    final data = await _post('/search/answer', {
      'question': question,
      'records': records,
    });
    final text = data['text'];
    if (text is! String || text.trim().isEmpty) {
      throw const FormatException('찾기 서버 답이 비어 있어요.');
    }
    return (text: text.trim(), usedIds: SearchPlan._list(data['used_ids']));
  }
}

String _two(int n) => n.toString().padLeft(2, '0');
String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// 기록 한 줄의 id (서버에 보내고, used_ids로 돌려받는다)
String searchId(TimelineEntry e) =>
    e.recordId ??
    e.visit?.id ??
    e.food?.id ??
    e.daily?.id ??
    'mood-${_iso(e.date)}';

/// 기록 종류 이름. 홈의 오늘 컨디션은 따로 '컨디션'.
String searchKind(TimelineEntry e) => e.mood != null ? '컨디션' : e.kind.label;

/// 서버에 보내는 기록 모양 {id, date, kind, title, sub}
Map<String, String> searchRecordJson(TimelineEntry e) => {
  'id': searchId(e),
  'date': _iso(e.date),
  'kind': searchKind(e),
  'title': e.title,
  'sub': e.sub,
};

const colorNote = '색상 미확인 기록은 제외했어요';
const colorMissedNote = '질문에 있는 색은 확인하지 못하고 찾았어요';

final _vomitWord = RegExp(r'구토|토했|토한|토해|토를|토하|(^|\s)토(\s|는|가|도|언제|$)');
final _colorWords = {
  '노란색 계열': RegExp('노란|노랑|노랗'),
  '갈색 계열': RegExp('갈색'),
  '흰색·투명 계열': RegExp('흰색|흰 |하얀|하얗|투명'),
  '붉은색·분홍색 계열': RegExp('붉은(?! ?영역)|빨간|빨강|분홍'),
  '초록색 계열': RegExp('초록|녹색'),
};

/// 구토 질문에 색이 있으면 저장값으로 ("노란 토 언제?" → 노란색 계열)
String? questionColor(String question) {
  if (!_vomitWord.hasMatch(question)) return null;
  for (final c in _colorWords.entries) {
    if (c.value.hasMatch(question)) return c.key;
  }
  return null;
}

/// 확인된 색이 [color]인 구토 기록인지
bool _isColoredVomit(TimelineEntry e, DemoStore store, String color) {
  final r = e.recordId == null ? null : store.record(e.recordId!);
  if (r == null || !r.isVomit) return false;
  return (r.color == '흰색 계열' ? '흰색·투명 계열' : r.color) == color;
}

/// 색으로 거를 때 빠진 기록이 있으면 알리는 말
String? _colorNote(DemoStore store) =>
    store.records.any(
      (r) => r.petId == store.selectedPetId && r.isVomit && r.color == '미확인',
    )
    ? colorNote
    : null;

/// 서버가 붙인 조건 이름을 화면용으로 다듬는다: '=' 대신 '·', 겹치는 말은 한 번만
/// ('병원 · 검사 = 피검사' → '병원 · 피검사')
String _tidyLabel(String label) {
  final parts = <String>[];
  for (final raw in label.split(RegExp(r'\s*[=·]\s*'))) {
    final part = raw.trim();
    if (part.isEmpty || parts.any((p) => p.contains(part))) continue;
    parts
      ..removeWhere(part.contains)
      ..add(part);
  }
  return parts.isEmpty ? '전체 기록' : parts.join(' · ');
}

String _withColor(String label, String? color) {
  final tidy = _tidyLabel(label);
  if (color == null || _colorWords[color]!.hasMatch('$tidy ')) return tidy;
  return '$tidy · ${_shortColor(color)}';
}

String _shortColor(String color) => color.replaceAll(' 계열', '');

// ── 날짜가 들어가는 답은 모델이 아니라 앱이 기록의 날짜로 쓴다 ──

/// '10월 8일과 10월 14일' (이른 날짜부터, 같은 날은 한 번)
String _dateList(Iterable<TimelineEntry> found) {
  final days = {for (final e in found) _day(e.date)}.toList()..sort();
  final texts = [for (final d in days) _md(d)];
  if (texts.length < 2) return texts.join();
  final last = texts.removeLast();
  return '${texts.join(', ')}과 $last';
}

/// 색으로 찾은 구토 기록 전부에 대한 답
String _colorText(
  List<TimelineEntry> found,
  String color,
  String what, {
  bool oldestFirst = false,
}) {
  final head = '${_shortColor(color)}으로 확인된 $what 기록은 ${found.length}건이에요.';
  if (found.length <= 4) return '$head\n${_dateList(found)}에 있었어요.';
  return '$head\n${oldestFirst ? '처음' : '가장 최근'}은 ${_md(found.first.date)}이에요. '
      '${oldestFirst ? '이른' : '최근'} 4건을 보여드려요.';
}

/// 찾은 기록의 날짜를 그대로 적은 답. 개수는 말하지 않는다(조건에 맞는 전부가 아닐 수 있다).
String _foundText(List<TimelineEntry> found) {
  if (found.length == 1) {
    return '${_md(found.first.date)}에 ${found.first.title} 기록이 있어요.';
  }
  if ({for (final e in found) searchKind(e)}.length == 1) {
    return '${_dateList(found)}에 기록이 있어요.';
  }
  final byDate = [...found]..sort((a, b) => a.date.compareTo(b.date));
  return '${[for (final e in byDate) '${_md(e.date)}에 ${e.title}'].join(', ')} 기록이 있어요.';
}

/// "언제"를 묻는 질문인지
bool isWhenQuestion(String question) =>
    RegExp(r'언제|며칠|몇 ?월|몇 ?일|무슨 ?날|어느 ?날|날짜').hasMatch(question);

final _risky = RegExp(
  r'\d{4}년|\d{4}-\d{2}-\d{2}|\d+월( ?\d+일)?|\d+일|'
  r'(다음|다다음|이튿|전|지난|바로) ?날|이튿날|어제|그저께|그제|오늘|내일|모레|'
  r'하루|이틀|사흘|나흘|닷새|일주일|보름|한 ?달|연속|매일|'
  r'\d+ ?(주|달|개월|년|번|건|회|차례)|(한|두|세|네|다섯|여러) ?(번|건|차례)',
);

/// 모델이 쓴 문장의 날짜 · 간격 · 횟수가 모두 기록에 적힌 것인지. 하나라도 없으면 쓰지 않는다.
bool answerMatchesRecords(String text, List<TimelineEntry> found) {
  final source = [
    for (final e in found) '${_md(e.date)} ${_iso(e.date)} ${e.title} ${e.sub}',
  ].join(' ');
  return _risky
      .allMatches(text)
      .every((m) => RegExp('(?<!\\d)${m[0]!}').hasMatch(source));
}

// 질문 낱말과 기록 낱말이 달라도 찾도록 (토 ↔ 구토, 몸무게 ↔ 체중)
const _synonyms = {
  '토': '구토',
  '토함': '구토',
  '혈액검사': '피검사',
  '혈액': '피검사',
  '몸무게': '체중',
  'x-ray': '엑스레이',
  '엑스선': '엑스레이',
  '소변': '소변검사',
  '목욕': '미용',
  '주사': '접종',
  '백신': '접종',
};

/// 낱말 찾기에 쓰는 기록 글 (제목 + 부제 + 종류 + 메모 같은 속 내용)
String _haystack(TimelineEntry e, DemoStore store) {
  final r = e.recordId == null ? null : store.record(e.recordId!);
  final v = e.visit, f = e.food, d = e.daily;
  return [
    e.title,
    e.sub,
    searchKind(e),
    if (e.mood != null) e.mood!.label,
    if (r != null) ...[r.kind, r.meal, r.food, r.memo],
    if (v != null) ...[
      v.clinic,
      v.reason,
      v.memo,
      v.medicine,
      ...v.tests,
      '병원',
    ],
    if (f != null) ...[
      f.title,
      f.detail,
      f.memo,
      f.snack,
      f.toFood,
      f.fromFood,
    ],
    if (d != null) ...[d.label, d.detail, d.memo],
  ].join(' ').toLowerCase();
}

bool _hasKeyword(String hay, List<String> keywords) => keywords.any((k) {
  final w = k.toLowerCase().trim();
  if (w.isEmpty) return false;
  final same = _synonyms[w];
  return hay.contains(w) || (same != null && hay.contains(same));
});

/// 검색 조건에 맞는 기록 중 [SearchPlan.limit]개(쌍이면 그만큼의 쌍)
List<TimelineEntry> applySearchPlan(
  SearchPlan plan,
  DemoStore store, {
  String? color,
}) => _matchPlan(
  plan,
  store,
  color: color,
).take(plan.thenKinds.isEmpty ? plan.limit : plan.limit * 2).toList();

/// 검색 조건으로 기록을 거른다(개수 제한 없음). 순서가 있는 조건(구토 → 병원)이면 [앞 기록, 뒤 기록] 쌍으로 나온다.
List<TimelineEntry> _matchPlan(
  SearchPlan plan,
  DemoStore store, {
  bool useKeywords = true,
  String? color, // 구토 색 (저장값)
}) {
  final all = store.timeline();
  final from = plan.dateFrom == null ? null : _day(plan.dateFrom!);
  final to = plan.dateTo == null
      ? null
      : _day(plan.dateTo!).add(const Duration(days: 1));
  bool inPeriod(TimelineEntry e) =>
      (from == null || !e.date.isBefore(from)) &&
      (to == null || e.date.isBefore(to));
  bool ofKinds(TimelineEntry e, List<String> kinds) =>
      kinds.isEmpty || kinds.contains(searchKind(e));
  bool condition(TimelineEntry e) =>
      plan.condition == null || e.mood?.label == plan.condition;

  final base = all
      .where(
        (e) =>
            inPeriod(e) &&
            ofKinds(e, plan.kinds) &&
            condition(e) &&
            (color == null || _isColoredVomit(e, store, color)),
      )
      .toList();
  final hay = {for (final e in all) e: _haystack(e, store)};

  // 낱말로 거르되, 종류가 정해져 있는데 낱말이 하나도 안 맞으면 종류만으로 본다.
  // (맞지 않는 기록이면 서버의 답 단계에서 "찾지 못했어요"가 된다)
  List<TimelineEntry> byKeyword(List<TimelineEntry> list) {
    if (!useKeywords || plan.keywords.isEmpty) return list;
    final hit = list.where((e) => _hasKeyword(hay[e]!, plan.keywords)).toList();
    // 색으로 이미 걸렀으면 '노란' 같은 낱말이 글에 없어도 된다
    return hit.isEmpty && (plan.kinds.isNotEmpty || color != null) ? list : hit;
  }

  if (plan.thenKinds.isNotEmpty) {
    final days = plan.withinDays ?? 3;
    final pairs = <(TimelineEntry, TimelineEntry)>[];
    final firsts = byKeyword(base);
    for (final a in firsts) {
      final start = _day(a.date);
      final end = start.add(Duration(days: days + 1));
      final after = all.where(
        (b) =>
            !identical(a, b) &&
            ofKinds(b, plan.thenKinds) &&
            !b.date.isBefore(a.date) &&
            b.date.isBefore(end),
      );
      if (after.isNotEmpty) pairs.add((a, after.last)); // 가장 가까운 뒤 기록
    }
    pairs.sort(
      (x, y) => plan.oldestFirst
          ? x.$1.date.compareTo(y.$1.date)
          : y.$1.date.compareTo(x.$1.date),
    );
    return [
      for (final (a, b) in pairs) ...[a, b],
    ];
  }

  final found = byKeyword(base);
  if (plan.oldestFirst) found.sort((a, b) => a.date.compareTo(b.date));
  return found;
}

/// "몇 번"을 묻는 질문인지
bool isCountQuestion(String question) =>
    RegExp(r'몇 ?(번(?!째)|회|차례)|횟수|얼마나 자주|며칠이나|날[이은]? ?며칠').hasMatch(question);

String? _healthKind(String word) =>
    RegExp(r'^(구토|토$|토함|토했|토한|토해)').hasMatch(word)
    ? '구토'
    : healthKinds.where(word.startsWith).firstOrNull;

/// 조건에 맞는 기록을 빠짐없이 (개수 제한 없음, 낱말은 모두 맞아야 함)
({List<TimelineEntry> list, List<String> rest, Set<String> health}) _matchExact(
  SearchPlan plan,
  DemoStore store, {
  String? color,
}) {
  // 컨디션은 값으로 거르므로 낱말은 보지 않는다
  final words = plan.condition != null
      ? <String>[]
      : [
          for (final k in plan.keywords)
            for (final w in k.split(RegExp(r'\s+')))
              if (w.isNotEmpty &&
                  !(color != null && _colorWords[color]!.hasMatch('$w ')) &&
                  !RegExp(r'^(횟수|번|기록|몇.*)$').hasMatch(w))
                w,
        ];
  var list = _matchPlan(plan, store, useKeywords: false, color: color);
  // 구토 · 설사는 메모 글이 아니라 기록 종류로 센다. 병원 기록을 셀 때는 낱말로 본다.
  final countsHealth = plan.kinds.isEmpty || plan.kinds.contains('건강 이상');
  final health = countsHealth
      ? words.map(_healthKind).nonNulls.toSet()
      : <String>{};
  if (health.isNotEmpty) {
    list = list
        .where(
          (e) =>
              e.recordId != null &&
              health.contains(store.record(e.recordId!)?.kind),
        )
        .toList();
  }
  final rest = countsHealth
      ? words.where((w) => _healthKind(w) == null).toList()
      : words;
  if (rest.isNotEmpty) {
    final hay = {for (final e in list) e: _haystack(e, store)};
    list = list
        .where((e) => rest.every((w) => _hasKeyword(hay[e]!, [w])))
        .toList();
  }
  return (list: list, rest: rest, health: health);
}

/// 색이 들어간 구토 질문의 답. 모델에 맡기지 않고 확인된 색의 기록을 앱이 모두 찾아 날짜를 적는다.
SearchAnswer _colorAnswer(SearchPlan plan, DemoStore store, String color) {
  var (:list, :rest, health: _) = _matchExact(plan, store, color: color);
  if (list.isEmpty && rest.isNotEmpty) {
    // 글에 없는 낱말이면 색만 보고 찾는다. 조건에도 그 낱말은 적지 않는다.
    rest = [];
    list = _matchPlan(plan, store, useKeywords: false, color: color);
  }
  final from = plan.dateFrom, to = plan.dateTo;
  final what = [...rest, '구토'].join(' ');
  return SearchAnswer(
    filter: [
      '구토',
      _shortColor(color),
      ...rest,
      if (from != null || to != null)
        '${from == null ? '' : _md(from)}~${to == null ? '' : _md(to)}',
    ].join(' · '),
    note: _colorNote(store),
    text: list.isEmpty
        ? '${_shortColor(color)}으로 확인된 $what 기록이 없어요.'
        : _colorText(list, color, what, oldestFirst: plan.oldestFirst),
    cards: list.take(4).toList(),
  );
}

/// 횟수 질문의 답. 모델이 세지 않고 조건에 맞는 기록을 앱이 모두 센다.
SearchAnswer countSearchPlan(
  SearchPlan plan,
  DemoStore store, {
  String? color,
}) {
  final label = _withColor(plan.label, color);
  final from = plan.dateFrom, to = plan.dateTo;
  final period = [
    if (from != null) '${_md(from)}부터',
    if (to != null) '${_md(to)}까지',
  ].join(' ');
  SearchAnswer result(List<TimelineEntry> found, int count, String what) {
    if (found.isEmpty) return SearchAnswer(filter: label, text: notFoundText);
    final latest = found.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
    return SearchAnswer(
      filter: label,
      text:
          '${period.isEmpty ? '' : '$period '}$what 기록이 모두 $count번 있어요. '
          '가장 최근은 ${_md(latest.date)}이에요.',
      cards: found.take(4).toList(),
    );
  }

  if (plan.thenKinds.isNotEmpty) {
    final pairs = _matchPlan(plan, store, color: color);
    return result(pairs, pairs.length ~/ 2, label);
  }

  final (:list, :rest, :health) = _matchExact(plan, store, color: color);
  final what = [
    if (color != null) color.replaceAll(' 계열', ''),
    ...rest,
    ...health,
    if (plan.condition != null) "컨디션 '${plan.condition}'",
  ].join(' ');
  return result(
    list,
    list.length,
    what.isNotEmpty
        ? what
        : plan.kinds.isEmpty
        ? '전체'
        : plan.kinds.join(' · '),
  );
}

/// 찾기 도우미: 서버 AI로 찾고, 서버가 꺼져 있거나 답이 너무 늦으면 낱말 검색으로 대신한다.
class SearchAssistant {
  SearchAssistant({SearchApi? api}) : api = api ?? ServerSearchApi();
  final SearchApi api;

  Future<void> warm() async {
    try {
      await api.warm();
    } catch (_) {} // 꺼져 있으면 질문할 때 알게 된다
  }

  Future<SearchAnswer> ask(
    String question,
    DemoStore store, {
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    final SearchPlan plan;
    try {
      plan = await api.plan(question, today);
    } catch (error) {
      final local = searchRecords(question, store, now: today);
      return SearchAnswer(
        filter: local.filter,
        text: local.text,
        cards: local.cards,
        note: local.note,
        offline: error is! TimeoutException,
        slow: error is TimeoutException,
      );
    }
    final asked = questionColor(question);
    final color = plan.kinds.isEmpty || plan.kinds.contains('건강 이상')
        ? asked
        : null;
    final note = color != null
        ? _colorNote(store)
        : asked != null
        ? colorMissedNote
        : null;
    if (isCountQuestion(question)) {
      final counted = countSearchPlan(plan, store, color: color);
      return SearchAnswer(
        filter: counted.filter,
        text: counted.text,
        cards: counted.cards,
        note: note,
      );
    }
    if (color != null && plan.thenKinds.isEmpty) {
      return _colorAnswer(plan, store, color);
    }
    final found = applySearchPlan(plan, store, color: color);
    final label = _withColor(plan.label, color);
    if (found.isEmpty) {
      return SearchAnswer(filter: label, text: notFoundText, note: note);
    }

    final byId = {for (final e in found) searchId(e): e};
    try {
      final a = await api
          .answer(question, [for (final e in found) searchRecordJson(e)])
          .timeout(ServerSearchApi.timeout);
      final cards = [for (final id in a.usedIds) ?byId[id]];
      // 날짜를 묻거나, 모델 문장에 기록에 없는 날짜 · 간격 · 횟수가 있으면 앱이 쓴다
      final text = cards.isEmpty
          ? notFoundText
          : isWhenQuestion(question) || !answerMatchesRecords(a.text, cards)
          ? _foundText(cards)
          : a.text;
      return SearchAnswer(filter: label, note: note, text: text, cards: cards);
    } catch (_) {
      // 조건은 받았는데 답 문장을 못 받으면 찾은 기록만 나열한다
      final cards = found.take(4).toList();
      return SearchAnswer(
        filter: label,
        note: note,
        text: _foundText(cards),
        cards: cards,
      );
    }
  }
}

String _md(DateTime d) => '${d.month}월 ${d.day}일';

// ───────────────────────── 기기 안 낱말 검색 (폴백) ─────────────────────────

/// 질문에서 낱말을 찾아 기록을 거른다. 서버 AI가 꺼져 있을 때 [SearchAssistant]가 대신 쓴다.
/// 진단이나 추측은 하지 않고, 기록에 있는 것만 답한다.
SearchAnswer searchRecords(String question, DemoStore store, {DateTime? now}) {
  final q = question.replaceAll(RegExp(r'\s+'), ' ').trim();
  final today = now ?? DateTime.now();
  final day0 = DateTime(today.year, today.month, today.day);
  bool has(String pattern) => RegExp(pattern).hasMatch(q);

  // ── 기간 ──
  DateTime? from, to;
  String? period;
  final monthMatch = RegExp(r'(\d{1,2})월').firstMatch(q);
  if (has('오늘')) {
    from = day0;
    period = '오늘';
  } else if (has('어제')) {
    from = day0.subtract(const Duration(days: 1));
    to = day0;
    period = '어제';
  } else if (has('이번 ?주|일주일|최근 ?7일')) {
    from = day0.subtract(const Duration(days: 6));
    period = '최근 7일';
  } else if (has('이번 ?달')) {
    from = DateTime(today.year, today.month);
    period = '이번 달';
  } else if (has('지난 ?달|저번 ?달')) {
    from = DateTime(today.year, today.month - 1);
    to = DateTime(today.year, today.month);
    period = '지난달';
  } else if (has('한 ?달|최근 ?30일|요즘|최근에')) {
    from = day0.subtract(const Duration(days: 29));
    period = '최근 30일';
  } else if (monthMatch != null) {
    final m = int.parse(monthMatch[1]!);
    if (m >= 1 && m <= 12) {
      final year = m > today.month ? today.year - 1 : today.year;
      from = DateTime(year, m);
      to = DateTime(year, m + 1);
      period = '$m월';
    }
  }
  bool inPeriod(DateTime d) =>
      (from == null || !d.isBefore(from)) && (to == null || d.isBefore(to));

  final all = store.timeline().where((e) => inPeriod(e.date)).toList();
  final vomit = _vomitWord.hasMatch(q);
  final color = questionColor(q);
  final note = color == null ? null : _colorNote(store);
  bool ofHealth(TimelineEntry e, String kind) =>
      e.recordId != null &&
      store.record(e.recordId!)?.kind == kind &&
      (kind != '구토' || color == null || _isColoredVomit(e, store, color));
  final hospital = has('병원|진료|검사|접종|수의사|처방');
  final mood = has('컨디션|기운|상태');
  final latest = has('마지막|가장 최근|제일 최근');
  final counting = has('몇 ?번|횟수|얼마나 자주');

  SearchAnswer answer(String filter, List<TimelineEntry> found, String what) {
    final label = [
      _withColor(filter, vomit ? color : null),
      ?period,
      if (latest) '가장 최근',
    ].join(' · ');
    if (found.isEmpty) {
      return SearchAnswer(
        filter: label,
        note: note,
        text: '${period == null ? '' : '$period에 '}$what 기록이 없어요.',
      );
    }
    if (latest) {
      final e = found.first;
      return SearchAnswer(
        filter: label,
        note: note,
        text: '가장 최근 $what 기록은 ${_md(e.date)}이에요. ${e.title}.',
        cards: [e],
      );
    }
    final shown = found.take(vomit && color != null ? 4 : 3).toList();
    return SearchAnswer(
      filter: label,
      note: note,
      text: vomit && color != null && !counting
          ? _colorText(found, color, '구토')
          : counting || found.length > 1
          ? '$what 기록이 ${found.length}번 있어요.'
                '${found.length > shown.length ? ' 최근 ${shown.length}개를 보여드려요.' : ''}'
          : '${_md(found.first.date)}에 $what 기록이 있어요.',
      cards: shown,
    );
  }

  // 구토 뒤 3일 안에 병원에 간 경우
  if (vomit && hospital) {
    final cards = <TimelineEntry>[];
    String? text;
    for (final v in all.where((e) => e.visit != null)) {
      final before = all.where(
        (e) =>
            ofHealth(e, '구토') &&
            !e.date.isAfter(v.date) &&
            v.date.difference(e.date).inDays <= 3,
      );
      if (before.isNotEmpty) {
        cards
          ..add(v)
          ..add(before.first);
        text =
            '${_md(before.first.date)}에 ${before.first.title}가 있었고, '
            '${_md(v.date)}에 ${v.visit!.clinic.isEmpty ? '병원' : v.visit!.clinic}에 갔어요.';
        break;
      }
    }
    return SearchAnswer(
      filter: [_withColor('구토 → 3일 안 병원 방문', color), ?period].join(' · '),
      note: note,
      text: text ?? '구토 뒤 3일 안에 병원에 간 기록은 없어요.',
      cards: cards,
    );
  }

  if (hospital) {
    String? test;
    if (has('피검사|혈액')) test = '피검사';
    if (has('엑스레이|x-?ray|X-?RAY')) test = '엑스레이';
    if (has('초음파')) test = '초음파';
    if (has('소변')) test = '소변검사';
    final found = all
        .where(
          (e) =>
              e.visit != null &&
              (test == null || e.visit!.tests.contains(test)),
        )
        .toList();
    if (has('얼마|금액|병원비|비용|지출')) {
      final sum = found.fold(0, (s, e) => s + e.visit!.cost);
      return SearchAnswer(
        filter: ['병원 · 금액', ?period].join(' · '),
        text: found.isEmpty
            ? '${period == null ? '' : '$period에 '}병원 기록이 없어요.'
            : '병원 기록 ${found.length}건에 남긴 금액은 모두 ${won(sum)}원이에요.',
        cards: found.take(3).toList(),
      );
    }
    return answer(test == null ? '병원' : '병원 · $test', found, test ?? '병원');
  }

  for (final kind in healthKinds) {
    if (kind == '구토' ? !vomit : !has(kind)) continue;
    final what = color == null || kind != '구토'
        ? kind
        : '${_shortColor(color)} $kind';
    return answer(kind, all.where((e) => ofHealth(e, kind)).toList(), what);
  }

  if (mood || has('별로|안 ?좋')) {
    final bad = has('별로|안 ?좋|나쁜|나빴|힘들');
    final good = !bad && has('좋았|좋은|좋음');
    final found = all
        .where(
          (e) =>
              e.mood != null &&
              (bad
                  ? e.mood == Mood.bad
                  : good
                  ? e.mood == Mood.good
                  : true),
        )
        .toList();
    final label = bad
        ? '별로'
        : good
        ? '좋음'
        : null;
    return answer(
      label == null ? '오늘 컨디션' : '오늘 컨디션 · $label',
      found,
      label == null ? '컨디션' : "컨디션 '$label'",
    );
  }

  // 일상: 산책 · 체중 · 미용
  if (has('산책')) {
    final walks = all.where((e) => e.daily?.type == DailyLog.walk).toList();
    if (walks.isNotEmpty && !latest) {
      final avg = (walks.fold(0, (s, e) => s + e.daily!.minutes) / walks.length)
          .round();
      return SearchAnswer(
        filter: ['일상 · 산책', ?period].join(' · '),
        text: '산책 기록이 ${walks.length}번 있고, 평균 $avg분 걸었어요.',
        cards: walks.take(3).toList(),
      );
    }
    return answer('일상 · 산책', walks, '산책');
  }
  if (has('체중|몸무게|kg')) {
    final weights = all.where((e) => e.daily?.type == DailyLog.weight).toList();
    if (weights.length > 1 && !latest) {
      return SearchAnswer(
        filter: ['일상 · 체중', ?period].join(' · '),
        text:
            '가장 최근 체중은 ${_md(weights.first.date)} ${weights.first.daily!.weightText}이에요. '
            '그 전(${_md(weights[1].date)})에는 ${weights[1].daily!.weightText}였어요.',
        cards: weights.take(3).toList(),
      );
    }
    return answer('일상 · 체중', weights, '체중');
  }
  if (has('미용|목욕|발톱|털')) {
    return answer(
      '일상 · 미용',
      all.where((e) => e.daily?.type == DailyLog.groom).toList(),
      '미용',
    );
  }

  // 먹는 것 기록이 있으면 그것부터 본다
  if (has('사료|간식|먹')) {
    final snack = has('간식');
    final logs = all
        .where(
          (e) =>
              e.food != null &&
              (snack
                  ? e.food!.type == FoodLog.snackType
                  : has('사료')
                  ? e.food!.type == FoodLog.feed
                  : true),
        )
        .toList();
    if (logs.isNotEmpty) {
      final f = logs.first;
      return SearchAnswer(
        filter: [
          snack ? '먹는 것 · 새 간식' : '먹는 것 · 사료 변경',
          ?period,
          '가장 최근',
        ].join(' · '),
        text:
            '${_md(f.date)}에 ${f.title} 기록이 있어요.'
            '${logs.length > 1 ? ' 모두 ${logs.length}번 있어요.' : ''}',
        cards: logs.take(3).toList(),
      );
    }
  }

  if (has('사료|간식|먹')) {
    // 기록에 적힌 "최근 먹은 음식"이 바뀐 시점을 찾는다
    final records =
        store.records
            .where(
              (r) =>
                  r.petId == store.selectedPetId &&
                  r.food.trim().isNotEmpty &&
                  inPeriod(r.date),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final changes = <HealthRecord>[];
    for (final r in records) {
      if (changes.isEmpty || changes.last.food.trim() != r.food.trim()) {
        changes.add(r);
      }
    }
    final cards = [
      for (final r in changes.reversed.take(3))
        ...all.where((e) => e.recordId == r.id),
    ];
    return SearchAnswer(
      filter: ['기록에 적은 음식 · 사료', ?period].join(' · '),
      text: changes.isEmpty
          ? '음식이나 사료를 적어 둔 기록이 없어요.'
          : changes.length == 1
          ? '기록에는 ${changes.first.food}만 적혀 있어요.'
          : '${_md(changes.last.date)} 기록부터 ${ro(changes.last.food)} 적혀 있어요. '
                '그 전에는 ${josa(changes[changes.length - 2].food, '이었', '였')}어요.',
      cards: cards,
    );
  }

  if (has('메모')) {
    return answer('메모', all.where((e) => e.kind.name == 'memo').toList(), '메모');
  }

  return const SearchAnswer(
    filter: '알아듣지 못함',
    text: '어떤 기록을 찾을지 알아듣지 못했어요. 구토, 병원, 피검사, 컨디션, 사료처럼 기록 종류를 넣어서 물어봐 주세요.',
  );
}
