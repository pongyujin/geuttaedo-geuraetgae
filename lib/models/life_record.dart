import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 다가오는 일정. 예방 일정과 병원 기록의 "다음 방문일"에서 생긴다.
class Schedule {
  const Schedule({
    required this.id,
    required this.petId,
    required this.title,
    required this.date,
    this.detail = '',
    this.iconKind = 'hospital',
    this.prevention,
    this.visit,
  });
  final String id, petId, title;
  final DateTime date;
  final String detail; // "매달", "OO동물병원" 등
  final String iconKind; // pill / bug / syringe / hospital
  final Prevention? prevention; // 예방 일정에서 온 것
  final HospitalVisit? visit; // 병원 재방문에서 온 것
}

/// 지출 한 건. 병원 기록 금액, 사료·미용 등에서 자동으로 모인다.
class Expense {
  const Expense({
    required this.petId,
    required this.category,
    required this.amount,
    required this.date,
  });
  final String petId;
  final String category; // 병원, 사료, 미용 …
  final int amount;
  final DateTime date;
}

/// 오늘 컨디션 한 번 탭
enum Mood {
  good('좋음', AppColors.primary50),
  okay('보통', AppColors.fill),
  bad('별로', Color(0xFFFFEDED));

  const Mood(this.label, this.tint);
  final String label;
  final Color tint;
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 병원 · 약 기록 한 건
class HospitalVisit {
  HospitalVisit({
    required this.id,
    required this.petId,
    required this.date,
    this.clinic = '',
    this.reason = '',
    List<String>? tests,
    this.memo = '',
    this.cost = 0,
    this.nextVisit,
    this.medicine = '',
    List<Attachment>? photos,
    this.by,
    this.medTrack = false,
    this.medStart,
    this.medDays,
    List<String>? medTimes,
  }) : tests = tests ?? [],
       photos = photos ?? [],
       medTimes = medTimes ?? [];
  final String id, petId;
  String? by; // 처음 남긴 사람 (서버 user_id)
  DateTime date;
  String clinic, reason, memo, medicine;
  List<String> tests; // 피검사 · 엑스레이 · 초음파 · 소변검사 · 기타
  int cost; // 원. 0이면 입력 안 함
  DateTime? nextVisit;
  List<Attachment> photos; // 결과지 · 영수증 사진

  // ── 복용 관리 (supabase/add_medication.sql). 켜지 않으면 약 이름만 남는다 ──
  bool medTrack;
  DateTime? medStart; // 첫 복용일
  int? medDays; // 며칠 동안
  List<String> medTimes; // 처방 시간 '08:00', '20:00'

  /// 복용 관리가 켜져 있고 일정이 다 정해졌는지
  bool get tracksMedicine =>
      medTrack && medStart != null && (medDays ?? 0) > 0 && medTimes.isNotEmpty;

  static DateTime _d(DateTime d) => DateTime(d.year, d.month, d.day);

  /// 복용 며칠째 (첫날 1). 기간 밖이면 null
  int? medDayOf(DateTime day) {
    if (!tracksMedicine) return null;
    final n = _d(day).difference(_d(medStart!)).inDays + 1;
    return n >= 1 && n <= medDays! ? n : null;
  }

  /// 마지막 복용일
  DateTime? get medEnd =>
      tracksMedicine ? _d(medStart!).add(Duration(days: medDays! - 1)) : null;

  /// [now]까지 먹일 시간이 지난 횟수 (오늘은 처방 시간이 지난 것만)
  int dosesDueBy(DateTime now) {
    if (!tracksMedicine) return 0;
    var n = 0;
    for (var i = 0; i < medDays!; i++) {
      final day = _d(medStart!).add(Duration(days: i));
      for (final t in medTimes) {
        if (!slotTime(day, t).isAfter(now)) n++;
      }
    }
    return n;
  }

  /// 처방 시간 칸들 (빠른 순)
  List<String> get sortedTimes => [...medTimes]..sort();

  static const reasons = ['정기검진', '아파서', '접종 · 예방', '재진'];
  static const testKinds = ['피검사', '엑스레이', '초음파', '소변검사', '기타'];

  /// 날짜 말고는 아무것도 남기지 않은 기록
  bool get isBlank =>
      clinic.isEmpty &&
      reason.isEmpty &&
      tests.isEmpty &&
      memo.isEmpty &&
      cost == 0 &&
      nextVisit == null &&
      medicine.isEmpty &&
      photos.isEmpty;

  /// 목록 제목: "OO동물병원 · 피검사"
  String get title => [
    clinic.isEmpty ? '병원 방문' : clinic,
    if (tests.isNotEmpty) tests.join(' · '),
  ].join(' · ');

  HospitalVisit copy() => HospitalVisit(
    id: id,
    petId: petId,
    date: date,
    clinic: clinic,
    reason: reason,
    tests: [...tests],
    memo: memo,
    cost: cost,
    nextVisit: nextVisit,
    medicine: medicine,
    photos: [for (final p in photos) p.copy()],
    by: by,
    medTrack: medTrack,
    medStart: medStart,
    medDays: medDays,
    medTimes: [...medTimes],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'petId': petId,
    'by': by,
    'medTrack': medTrack,
    'medStart': medStart?.toIso8601String(),
    'medDays': medDays,
    'medTimes': medTimes,
    'date': date.toIso8601String(),
    'clinic': clinic,
    'reason': reason,
    'tests': tests,
    'memo': memo,
    'cost': cost,
    'nextVisit': nextVisit?.toIso8601String(),
    'medicine': medicine,
    'photos': [for (final p in photos) p.toJson()],
  };

  factory HospitalVisit.fromJson(Map<String, dynamic> j) => HospitalVisit(
    id: j['id'] as String,
    petId: j['petId'] as String,
    date: DateTime.parse(j['date'] as String),
    clinic: j['clinic'] as String? ?? '',
    reason: j['reason'] as String? ?? '',
    tests: (j['tests'] as List? ?? []).cast<String>(),
    memo: j['memo'] as String? ?? '',
    cost: (j['cost'] as num? ?? 0).toInt(),
    nextVisit: j['nextVisit'] == null
        ? null
        : DateTime.parse(j['nextVisit'] as String),
    medicine: j['medicine'] as String? ?? '',
    photos: Attachment.listFrom(j['photos']),
    by: j['by'] as String?,
    medTrack: j['medTrack'] == true,
    medStart: j['medStart'] == null
        ? null
        : DateTime.parse(j['medStart'] as String),
    medDays: (j['medDays'] as num?)?.toInt(),
    medTimes: (j['medTimes'] as List? ?? const []).cast<String>(),
  );
}

/// '08:00' 같은 처방 시간을 그날의 시각으로
DateTime slotTime(DateTime day, String slot) {
  final p = slot.split(':');
  return DateTime(day.year, day.month, day.day, int.parse(p[0]), int.parse(p[1]));
}

/// 처방 시간 이름: 자주 쓰는 시간은 '아침'처럼, 그 밖에는 '오후 3:00'
const medPresets = {'08:00': '아침', '13:00': '점심', '19:00': '저녁', '22:00': '자기 전'};
String slotLabel(String slot) {
  final named = medPresets[slot];
  if (named != null) return named;
  final t = slotTime(DateTime(2000), slot);
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '${t.hour >= 12 ? '오후' : '오전'} $h:${t.minute.toString().padLeft(2, '0')}';
}

/// 약을 한 번 먹인 기록 (supabase/add_medication.sql 의 medication_doses).
/// 같은 시간에 두 사람이 남기면 둘 다 남긴다: 지우지 않고 '복용 기록이 2건 있어요'로 보여준다.
/// 실제로 두 번 먹였으면 그대로 두고, 잘못 누른 것은 보호자가 지운다.
class MedDose {
  MedDose({
    required this.id,
    required this.petId,
    required this.visitId,
    required this.day,
    required this.slot,
    required this.givenAt,
    this.by,
  });
  final String id, petId, visitId, slot;
  final DateTime day, givenAt;
  final String? by; // 먹인 사람 (서버 user_id)

  Map<String, dynamic> toJson() => {
    'id': id,
    'petId': petId,
    'visitId': visitId,
    'day': day.toIso8601String(),
    'slot': slot,
    'givenAt': givenAt.toIso8601String(),
    'by': by,
  };
  factory MedDose.fromJson(Map<String, dynamic> j) => MedDose(
    id: j['id'] as String,
    petId: j['petId'] as String,
    visitId: j['visitId'] as String,
    day: DateTime.parse(j['day'] as String),
    slot: j['slot'] as String,
    givenAt: DateTime.parse(j['givenAt'] as String),
    by: j['by'] as String?,
  );
}

/// 기록 탭 · 홈 · 찾기에서 쓰는 한 줄. 종류가 달라도 같은 모양으로 보여준다.
class TimelineEntry {
  const TimelineEntry({
    required this.date,
    required this.kind,
    required this.icon,
    required this.title,
    this.sub = '',
    this.hasTime = true,
    this.recordId,
    this.visit,
    this.food,
    this.daily,
    this.mood,
    this.by,
  });
  final String? by; // 가족 중 다른 사람이 남겼으면 그 이름 (내가 남겼거나 혼자면 null)
  final DateTime date;
  final RecordKind kind;
  final String icon; // AppIcons의 선 아이콘
  final String title, sub;
  final bool hasTime; // 컨디션처럼 날짜만 있는 기록은 false
  final String? recordId; // 건강 이상 · 메모 → 상세 화면
  final HospitalVisit? visit; // 병원 기록 → 병원 기록 화면
  final FoodLog? food; // 먹는 것 → 먹는 것 기록 화면
  final DailyLog? daily; // 일상 → 일상 기록 화면
  final Mood? mood;
}

/// 금액을 "45,000" 모양으로
String won(int v) =>
    v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

String _two(int n) => n.toString().padLeft(2, '0');
List<String> _strings(Object? v) => (v as List? ?? const []).cast<String>();

/// 먹는 것 기록: 사료 바꿈 / 새 간식 / 기타
class FoodLog {
  FoodLog({
    required this.id,
    required this.petId,
    required this.date,
    this.type = feed,
    this.fromFood = '',
    this.toFood = '',
    this.way = '',
    this.snack = '',
    this.amount = '',
    this.what = '',
    this.watch = true,
    this.memo = '',
    this.cost = 0,
    List<Attachment>? photos,
    this.by,
  }) : photos = photos ?? [];
  final String id, petId;
  String? by; // 처음 남긴 사람
  DateTime date;
  List<Attachment> photos;
  String type, fromFood, toFood, way, snack, amount, what, memo;
  bool watch; // 3일 동안 지켜보기
  int cost;

  static const feed = 'feed', snackType = 'snack', other = 'other';
  static const types = [feed, snackType, other];
  static const typeLabels = ['사료 바꿈', '새 간식', '기타'];
  static const ways = ['한 번에', '섞어서 천천히', '잘 모름'];
  static const amounts = ['한 입', '조금', '많이'];
  static const watchDays = 3;

  String get title => switch (type) {
    feed => fromFood.isEmpty ? '사료 변경 → $toFood' : '사료 변경 $fromFood → $toFood',
    snackType => '새 간식 · $snack',
    _ => what,
  };

  String get detail => switch (type) {
    feed => way,
    snackType => amount,
    _ => '',
  };

  /// 지출 종류
  String get expenseCategory => switch (type) {
    feed => '사료',
    snackType => '간식',
    _ => '기타',
  };

  FoodLog copy() =>
      FoodLog.fromJson(toJson())..photos = [for (final p in photos) p.copy()];

  Map<String, dynamic> toJson() => {
    'id': id,
    'petId': petId,
    'date': date.toIso8601String(),
    'type': type,
    'fromFood': fromFood,
    'toFood': toFood,
    'way': way,
    'snack': snack,
    'amount': amount,
    'what': what,
    'watch': watch,
    'memo': memo,
    'cost': cost,
    'photos': [for (final p in photos) p.toJson()],
    'by': by,
  };

  factory FoodLog.fromJson(Map<String, dynamic> j) => FoodLog(
    id: j['id'] as String,
    petId: j['petId'] as String,
    date: DateTime.parse(j['date'] as String),
    type: j['type'] as String? ?? feed,
    fromFood: j['fromFood'] as String? ?? '',
    toFood: j['toFood'] as String? ?? '',
    way: j['way'] as String? ?? '',
    snack: j['snack'] as String? ?? '',
    amount: j['amount'] as String? ?? '',
    what: j['what'] as String? ?? '',
    watch: j['watch'] as bool? ?? false,
    memo: j['memo'] as String? ?? '',
    cost: (j['cost'] as num? ?? 0).toInt(),
    photos: Attachment.listFrom(j['photos']),
    by: j['by'] as String?,
  );
}

/// 일상 기록: 산책 / 체중 / 미용 / 기타
class DailyLog {
  DailyLog({
    required this.id,
    required this.petId,
    required this.date,
    this.type = walk,
    this.minutes = 30,
    this.walkMood = '',
    List<String>? potty,
    this.weightKg = 0,
    this.place = '',
    List<String>? groomItems,
    this.groomWhere = '미용실',
    this.cost = 0,
    this.title = '',
    this.memo = '',
    this.by,
  }) : potty = potty ?? [],
       groomItems = groomItems ?? [];
  final String id, petId;
  String? by; // 처음 남긴 사람
  DateTime date;
  String type, walkMood, place, groomWhere, title, memo;
  int minutes, cost;
  double weightKg;
  List<String> potty, groomItems;

  static const walk = 'walk',
      weight = 'weight',
      groom = 'groom',
      other = 'other';
  static const types = [walk, weight, groom, other];
  static const typeLabels = ['산책', '체중', '미용', '기타'];
  static const walkMoods = ['신나게', '보통', '힘들어함'];
  static const pottyKinds = ['소변', '대변', '없음'];
  static const places = ['집에서', '병원에서'];
  static const groomKinds = ['목욕', '털 깎기', '발톱', '귀 청소'];
  static const groomPlaces = ['미용실', '집에서'];

  String get weightText => '${weightKg.toStringAsFixed(1)}kg';

  String get label => switch (type) {
    walk => '산책 $minutes분',
    weight => '체중 $weightText',
    groom => groomItems.isEmpty ? '미용' : '미용 · ${groomItems.join(' · ')}',
    _ => title,
  };

  String get detail => switch (type) {
    walk => [
      if (walkMood.isNotEmpty) walkMood,
      if (potty.isNotEmpty) '배변 ${potty.join(' · ')}',
    ].join(' · '),
    weight => place,
    groom => [groomWhere, if (cost > 0) '${won(cost)}원'].join(' · '),
    _ => '',
  };

  DailyLog copy() => DailyLog.fromJson(toJson());

  Map<String, dynamic> toJson() => {
    'id': id,
    'petId': petId,
    'date': date.toIso8601String(),
    'type': type,
    'minutes': minutes,
    'walkMood': walkMood,
    'potty': potty,
    'weightKg': weightKg,
    'place': place,
    'groomItems': groomItems,
    'groomWhere': groomWhere,
    'cost': cost,
    'title': title,
    'memo': memo,
    'by': by,
  };

  factory DailyLog.fromJson(Map<String, dynamic> j) => DailyLog(
    id: j['id'] as String,
    petId: j['petId'] as String,
    date: DateTime.parse(j['date'] as String),
    type: j['type'] as String? ?? walk,
    minutes: (j['minutes'] as num? ?? 0).toInt(),
    walkMood: j['walkMood'] as String? ?? '',
    potty: _strings(j['potty']),
    weightKg: (j['weightKg'] as num? ?? 0).toDouble(),
    place: j['place'] as String? ?? '',
    groomItems: _strings(j['groomItems']),
    groomWhere: j['groomWhere'] as String? ?? '미용실',
    cost: (j['cost'] as num? ?? 0).toInt(),
    title: j['title'] as String? ?? '',
    memo: j['memo'] as String? ?? '',
    by: j['by'] as String?,
  );
}

/// "11월 11일 (수)"
String dayLabel(DateTime d) =>
    '${d.month}월 ${d.day}일 (${const ['월', '화', '수', '목', '금', '토', '일'][d.weekday - 1]})';

/// 파일 이름 등에 쓰는 "20261111"
String compactDay(DateTime d) => '${d.year}${_two(d.month)}${_two(d.day)}';

/// 기록에 붙인 사진 한 장 (병원 결과지 · 영수증, 먹는 것 사진).
/// 서버에 올리면 [path](저장소 경로)가 생기고, 그 전에는 [file](이 기기 안 파일 이름)이나 [bytes]로 보여준다.
class Attachment {
  Attachment({
    required this.id,
    required this.kind,
    this.path,
    this.file,
    this.bytes,
  });
  final String id;
  String kind; // 결과지 / 영수증 / 기타 …
  String? path; // 서버 저장소 경로
  String? file; // 기기 안 파일 이름 (아직 못 올린 사진)
  Uint8List? bytes; // 방금 고른 사진 (저장하지 않음)

  bool get hasImage => path != null || file != null || bytes != null;

  Attachment copy() =>
      Attachment(id: id, kind: kind, path: path, file: file, bytes: bytes);

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    if (path != null) 'path': path,
    if (file != null) 'file': file,
  };

  /// 서버에 올리는 모양 (기기 안 파일 이름은 빼고)
  Map<String, dynamic> toRemote() => {'id': id, 'kind': kind, 'path': path};

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
    id: j['id'] as String,
    kind: j['kind'] as String? ?? '기타',
    path: j['path'] as String?,
    file: j['file'] as String?,
  );

  static List<Attachment> listFrom(Object? v) => [
    for (final x in (v as List? ?? const []))
      if (x is Map) Attachment.fromJson(Map<String, dynamic>.from(x)),
  ];
}

/// 예방 일정 (심장사상충 약, 구충제, 접종 …). '했어요'를 누르면 다음 날짜가 주기대로 잡힌다.
class Prevention {
  Prevention({
    required this.id,
    required this.petId,
    required this.name,
    required this.next,
    this.cycle = '매달',
    this.last,
    this.remind = '하루 전',
    this.done = false,
    this.by,
  });
  final String id, petId;
  String name, cycle, remind;
  String? by; // 처음 만든 사람 (서버 user_id)
  DateTime next; // 다음 날짜
  DateTime? last; // 지난번
  bool done; // '한 번만' 일정을 끝냈을 때

  static const cycles = ['매달', '3개월마다', '6개월마다', '매년', '한 번만'];
  static const reminds = ['당일', '하루 전', '3일 전'];

  int get remindDays => switch (remind) {
    '당일' => 0,
    '3일 전' => 3,
    _ => 1,
  };

  /// 주기만큼 뒤의 날짜. '한 번만'이면 null
  static DateTime? after(DateTime d, String cycle) {
    final months = switch (cycle) {
      '매달' => 1,
      '3개월마다' => 3,
      '6개월마다' => 6,
      '매년' => 12,
      _ => 0,
    };
    if (months == 0) return null;
    final m = d.month - 1 + months;
    final year = d.year + m ~/ 12, month = m % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, d.day > lastDay ? lastDay : d.day);
  }

  /// 이름으로 고르는 아이콘 종류: pill / bug / syringe
  String get iconKind {
    if (RegExp('백신|접종|광견병|주사|종합').hasMatch(name)) return 'syringe';
    if (RegExp('구충|진드기|벼룩|기생충').hasMatch(name)) return 'bug';
    return 'pill';
  }

  /// "먹여야 해요" / "맞혀야 해요"
  String get verb => iconKind == 'syringe' ? '맞혀야 해요' : '먹여야 해요';

  Prevention copy() => Prevention.fromJson(toJson());

  Map<String, dynamic> toJson() => {
    'id': id,
    'petId': petId,
    'name': name,
    'next': next.toIso8601String(),
    'cycle': cycle,
    'last': last?.toIso8601String(),
    'remind': remind,
    'done': done,
    'by': by,
  };

  factory Prevention.fromJson(Map<String, dynamic> j) => Prevention(
    id: j['id'] as String,
    petId: j['petId'] as String,
    name: j['name'] as String? ?? '',
    next: DateTime.parse(j['next'] as String),
    cycle: j['cycle'] as String? ?? '매달',
    last: j['last'] == null ? null : DateTime.parse(j['last'] as String),
    remind: j['remind'] as String? ?? '하루 전',
    done: j['done'] as bool? ?? false,
    by: j['by'] as String?,
  );
}

/// 앱 안 알림 한 건 (알림 화면 목록)
class Notice {
  const Notice({
    required this.id,
    required this.icon,
    required this.color,
    required this.tint,
    required this.title,
    required this.sub,
    required this.at,
    this.route,
    this.arguments,
  });
  final String id, icon, title, sub;
  final Color color, tint;
  final DateTime at; // 알림이 생긴 때
  final String? route;
  final Object? arguments;
}
