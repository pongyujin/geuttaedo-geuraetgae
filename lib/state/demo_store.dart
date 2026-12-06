import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/family_repository.dart';
import '../services/record_repository.dart';
import '../services/record_search.dart' show SearchAnswer;
import '../components/app_icons.dart';
import '../components/feature_parts.dart';
import '../theme/app_theme.dart';
import 'life_box.dart';
import '../services/attachment_files.dart';
import '../services/health_report.dart';
import 'package:uuid/uuid.dart';

/// 저장소 연결 시 서버 데이터를 사용하고, 미연결 시 화면 테스트 예시를 사용합니다.
class DemoStore extends ChangeNotifier {
  DemoStore({this.repository}) {
    if (repository != null) {
      pets.clear();
      records.clear();
      selectedDate = DateTime.now();
    } else {
      _seedLife();
    }
  }
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    _unwatch?.call();
    _changeTimer?.cancel();
    super.dispose();
  }

  final RecordRepository? repository;
  bool get isCloud => repository != null;
  String? lastWarning;

  /// 이미 받아오는 중이면 그것을 기다린다 (실시간 반영과 앱 다시 보기가 겹칠 때)
  Future<void> load() =>
      _loading ??= _load().whenComplete(() => _loading = null);
  Future<void>? _loading;

  Future<void> _load() async {
    if (repository == null) return;
    Future<(List<Pet>, List<HealthRecord>)> fetch() async =>
        (await repository!.loadPets(), await repository!.loadRecords());
    final saved = await _readSnapshot();
    final List<Pet> loadedPets;
    final List<HealthRecord> loadedRecords;
    try {
      (loadedPets, loadedRecords) = await (saved == null
          ? fetch()
          : fetch().timeout(const Duration(seconds: 15)));
    } catch (_) {
      // 인터넷이 없으면 이 기기에 남겨 둔 마지막 기록으로 시작한다
      if (saved == null) rethrow;
      await _restore(saved);
      return;
    }
    final loadedMembers = await _loadMembers();
    if (_disposed) return;
    offline = false;
    _loadedAt = DateTime.now();
    final again = pets.isNotEmpty; // 앱을 쓰다가 다시 불러오는 중
    final mine = {
      for (final m in loadedMembers)
        if (m.userId == myId) m.petId,
    };
    pets
      ..clear()
      // 가족에서 나간 반려견은 목록에서 뺀다 (가족 표가 없던 때는 모두)
      ..addAll(loadedPets.where((p) => mine.isEmpty || mine.contains(p.id)));
    records
      ..clear()
      ..addAll(loadedRecords);
    members
      ..clear()
      ..addAll(loadedMembers);
    defaultPetId = repository!.defaultPetId;
    if (!pets.any((p) => p.id == defaultPetId)) defaultPetId = null;
    if (!again || !pets.any((p) => p.id == selectedPetId)) {
      selectedPetId = defaultPetId ?? (pets.isEmpty ? '' : pets.first.id);
      selectedDate = records.isEmpty ? DateTime.now() : records.first.date;
    }
    await _loadLocal();
    await _syncLife();
    await _syncReads();
    if (_disposed) return;
    notifyListeners();
    _fresh = true;
    _watchFamily();
    await saveSnapshot();
  }

  // ── 오프라인 시작 ──
  bool offline = false; // 인터넷이 없어 기기에 남겨 둔 기록을 보는 중
  bool _fresh = false; // 이번에 서버에서 받은 기록인지
  static const _snapshotPrefix = 'snapshot_';

  Future<Map<String, dynamic>?> _readSnapshot() async {
    final user = repository?.userKey;
    if (user == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_snapshotPrefix$user');
      return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// 서버에서 받은 기록을 이 기기에 남긴다 (앱을 연 뒤, 앱을 닫을 때)
  Future<void> saveSnapshot() async {
    final user = repository?.userKey;
    final complete =
        _moodsSynced &&
        _visits.synced &&
        _foods.synced &&
        _dailies.synced &&
        _preventions.synced;
    if (user == null || _disposed || offline || !_fresh || !complete) return;
    final data = jsonEncode({
      'pets': [for (final p in pets) p.toJson()],
      'records': [for (final r in records) r.toJson()],
      'visits': [for (final v in visits) v.toJson()],
      'foods': [for (final f in foods) f.toJson()],
      'dailies': [for (final d in dailies) d.toJson()],
      'preventions': [for (final p in allPreventions) p.toJson()],
      'doses': [for (final d in _doses.items) d.toJson()],
      'moods': _moods.map((k, v) => MapEntry(k, v.name)),
      'moodBy': _moodBy,
      'members': [for (final m in members) m.toJson()],
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_snapshotPrefix$user', data);
    } catch (_) {}
  }

  /// 로그아웃하면 기기에 남긴 기록을 지운다
  static Future<void> clearSnapshots() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys().where(
        (k) => k.startsWith(_snapshotPrefix),
      )) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }

  Future<void> _restore(Map<String, dynamic> saved) async {
    List<dynamic> list(String key) => saved[key] as List? ?? const [];
    await _loadLocal();
    if (_disposed) return;
    pets
      ..clear()
      ..addAll(
        list('pets').map((j) => Pet.fromJson(Map<String, dynamic>.from(j))),
      );
    records
      ..clear()
      ..addAll(
        list(
          'records',
        ).map((j) => HealthRecord.fromJson(Map<String, dynamic>.from(j))),
      );
    defaultPetId = repository!.defaultPetId;
    if (!pets.any((p) => p.id == defaultPetId)) defaultPetId = null;
    if (!pets.any((p) => p.id == selectedPetId)) {
      selectedPetId = defaultPetId ?? (pets.isEmpty ? '' : pets.first.id);
    }
    if (records.isNotEmpty) selectedDate = records.first.date;
    _visits.restore(list('visits'));
    _foods.restore(list('foods'));
    _dailies.restore(list('dailies'));
    _preventions.restore(list('preventions'));
    _doses.restore(list('doses'));
    members
      ..clear()
      ..addAll(
        list(
          'members',
        ).map((j) => PetMember.fromJson(Map<String, dynamic>.from(j))),
      );
    _moodsSynced = false;
    for (final e in (saved['moods'] as Map? ?? const {}).entries) {
      final mood = Mood.values.asNameMap()[e.value];
      if (mood != null) _moods.putIfAbsent(e.key as String, () => mood);
    }
    for (final e in (saved['moodBy'] as Map? ?? const {}).entries) {
      if (e.value is String) _moodBy[e.key as String] = e.value as String;
    }
    offline = true;
    notifyListeners();
  }

  // ── 가족 공유 (supabase/add_family.sql) ──
  /// 내가 가족인 반려견들의 가족 목록
  final List<PetMember> members = [];
  DateTime? _loadedAt;
  FamilyRepository? get _familyRepo =>
      repository is FamilyRepository ? repository as FamilyRepository : null;
  bool get canShare => _familyRepo != null;
  String? get myId => repository?.userKey;

  Future<List<PetMember>> _loadMembers() async {
    try {
      return await _familyRepo?.loadMembers() ?? [];
    } catch (_) {
      return []; // 가족 표가 아직 없으면 혼자 쓰는 것처럼
    }
  }

  /// 지금 보는 반려견의 가족, 나부터
  List<PetMember> get family =>
      members.where((m) => m.petId == selectedPetId).toList()..sort(
        (a, b) => (a.userId == myId ? 0 : 1) - (b.userId == myId ? 0 : 1),
      );

  /// 기록을 남긴 사람 이름. 내가 남겼거나 혼자 쓰면 null (목록에 적지 않는다).
  String? authorOf(String? by) {
    if (by == null || by == myId || family.length < 2) return null;
    final name = members
        .where((m) => m.userId == by && m.name.trim().isNotEmpty)
        .firstOrNull
        ?.name;
    return name ?? '가족';
  }

  /// 내 이름 (가족에게 보이는 이름)
  String get myName =>
      members
          .where((m) => m.userId == myId && m.name.trim().isNotEmpty)
          .firstOrNull
          ?.name ??
      '';

  Future<String> createInvite() => _familyRepo!.createInvite(selectedPetId);

  /// 초대 코드로 가족이 되고, 그 반려견을 보여준다
  Future<void> joinPet(String code, String name) async {
    final petId = await _familyRepo!.joinPet(code, name);
    await load();
    if (pets.any((p) => p.id == petId)) selectPet(petId);
  }

  Future<void> setMyName(String name) async {
    await _familyRepo!.setMyName(name);
    for (var i = 0; i < members.length; i++) {
      final m = members[i];
      if (m.userId == myId) {
        members[i] = PetMember(petId: m.petId, userId: m.userId, name: name);
      }
    }
    notifyListeners();
  }

  /// 가족에서 뺀다. 나 자신이면 이 반려견에서 나간다.
  Future<void> removeMember(String userId) async {
    final petId = selectedPetId;
    await _familyRepo!.removeMember(petId, userId);
    if (userId == myId) {
      await load();
    } else {
      members.removeWhere((m) => m.petId == petId && m.userId == userId);
      notifyListeners();
    }
  }

  // 실시간 반영: 가족이 기록을 남기면 잠깐 모았다가 다시 받아온다
  void Function()? _unwatch;
  Timer? _changeTimer;
  static const changeDelay = Duration(seconds: 2);

  /// 가족과 함께 쓰는 반려견이 있는지 (혼자면 내 저장 때문에 다시 받지 않는다)
  bool get _shared {
    final count = <String, int>{};
    for (final m in members) {
      count[m.petId] = (count[m.petId] ?? 0) + 1;
    }
    return count.values.any((n) => n > 1);
  }

  void _watchFamily() {
    final repo = _familyRepo;
    if (repo == null || _unwatch != null) return;
    try {
      _unwatch = repo.watchChanges(_onFamilyChange);
    } catch (_) {} // 실시간이 안 되면 앱을 다시 볼 때 받아온다
  }

  void _onFamilyChange(String table) {
    if (_disposed || (table != 'pet_members' && !_shared)) return;
    _changeTimer?.cancel();
    _changeTimer = Timer(changeDelay, () {
      if (!_disposed) load().catchError((_) {});
    });
  }

  /// 앱을 다시 볼 때 가족이 남긴 기록을 받아온다 (1분에 한 번까지)
  Future<void> refresh() async {
    final at = _loadedAt;
    if (!offline &&
        at != null &&
        DateTime.now().difference(at).inSeconds < 60) {
      return;
    }
    await load();
  }

  // ── 찾기 대화 (앱을 켜 둔 동안, 반려견별로) ──
  final Map<String, List<(String, SearchAnswer?)>> _chats = {};
  List<(String, SearchAnswer?)> get searchChat =>
      _chats.putIfAbsent(selectedPetId, () => []);

  /// 답이 오면 채운다. 그사이 다른 탭으로 옮겨도 대화에 남는다.
  void answerChat(
    List<(String, SearchAnswer?)> chat,
    int index,
    SearchAnswer answer,
  ) {
    chat[index] = (chat[index].$1, answer);
    if (!_disposed) notifyListeners();
  }

  String newPetId() => isCloud
      ? const Uuid().v4()
      : 'pet-${DateTime.now().microsecondsSinceEpoch}';
  final pets = [Pet(id: 'tori')];
  String selectedPetId = 'tori';
  String? defaultPetId = 'tori';
  DateTime selectedDate = DateTime(2026, 9, 22);
  int _sequence = 0;
  final List<HealthRecord> records = [
    HealthRecord(
      id: 'today',
      petId: 'tori',
      date: DateTime(2026, 9, 22, 10, 30),
      food: '더텐 오븐베이크',
      memo: '아침 식사 전 한 차례 구토',
      hasPhoto: true,
    ),
    HealthRecord(
      id: 'memo',
      petId: 'tori',
      date: DateTime(2026, 9, 22, 15),
      kind: '메모',
      memo: '오후 산책 후 컨디션 정상',
    ),
    HealthRecord(
      id: 'past1',
      petId: 'tori',
      date: DateTime(2026, 9, 10, 8),
      food: '더텐 오븐베이크',
      memo: '아침 공복 상태',
      hasPhoto: true,
    ),
    HealthRecord(
      id: 'past2',
      petId: 'tori',
      date: DateTime(2026, 8, 28, 17),
      meal: '식사 후',
      memo: '산책 후 한 차례 구토',
      hasPhoto: true,
      foam: '없음',
    ),
    HealthRecord(
      id: 'past3',
      petId: 'tori',
      date: DateTime(2026, 7, 13, 9),
      meal: '식사 후',
      memo: '사료 변경 첫날',
      hasPhoto: true,
      solid: '없음',
    ),
  ];
  // ── 생활 기록 (병원 · 먹는 것 · 일상 · 오늘 컨디션) ──
  static DateTime _inDays(int days, [int hour = 0, int minute = 0]) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + days, hour, minute);
  }

  final _visits = LifeBox<HospitalVisit>(
    prefsKey: 'hospital_visits',
    idOf: (v) => v.id,
    toJson: (v) => v.toJson(),
    fromJson: HospitalVisit.fromJson,
    copyOf: (v) => v.copy(),
  );
  final _foods = LifeBox<FoodLog>(
    prefsKey: 'food_logs',
    idOf: (f) => f.id,
    toJson: (f) => f.toJson(),
    fromJson: FoodLog.fromJson,
    copyOf: (f) => f.copy(),
  );
  final _dailies = LifeBox<DailyLog>(
    prefsKey: 'daily_logs',
    idOf: (d) => d.id,
    toJson: (d) => d.toJson(),
    fromJson: DailyLog.fromJson,
  );
  final _preventions = LifeBox<Prevention>(
    prefsKey: 'preventions',
    idOf: (p) => p.id,
    toJson: (p) => p.toJson(),
    fromJson: Prevention.fromJson,
  );
  final _doses = LifeBox<MedDose>(
    prefsKey: 'medication_doses',
    idOf: (d) => d.id,
    toJson: (d) => d.toJson(),
    fromJson: MedDose.fromJson,
  );

  List<HospitalVisit> get visits => _visits.items;
  List<FoodLog> get foods => _foods.items;
  List<DailyLog> get dailies => _dailies.items;
  List<Prevention> get allPreventions => _preventions.items;

  // ── 약 복용 (처방 기간에만 홈에 나타난다) ──
  /// 남아 있는 병원 기록의 복용 기록만 (기록을 지우면 복용 기록도 함께 사라진다)
  List<MedDose> get doses {
    final ids = {for (final v in visits) v.id};
    return _doses.items.where((d) => ids.contains(d.visitId)).toList();
  }

  /// 선택한 반려견의 오늘 복용 중인 약 (처방 기간 안)
  List<HospitalVisit> get todayMeds {
    final now = DateTime.now();
    return visits
        .where((v) => v.petId == selectedPetId && v.medDayOf(now) != null)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  /// 그날 그 시간에 남긴 복용 기록 (먼저 남긴 것부터). 둘 이상이면 두 번 기록된 것.
  List<MedDose> dosesAt(String visitId, DateTime day, String slot) =>
      doses
          .where(
            (d) => d.visitId == visitId && sameDay(d.day, day) && d.slot == slot,
          )
          .toList()
        ..sort((a, b) => a.givenAt.compareTo(b.givenAt));

  /// 아직 서버에 못 올려 가족이 모르는 복용 기록인지
  bool isDosePending(String id) => _doses.pending.contains(id);

  /// 가족이 남긴 최신 복용 기록을 보고 있는지. false면 '먹였어요' 전에 가족에게 확인하게 한다.
  bool get dosesLive => !isCloud || (!offline && _doses.synced);

  /// 처방 시간 중 지난 것(+ 미리 남긴 것) 몇 번 중 몇 번 기록했는지.
  /// 기록이 없다고 안 먹인 것은 아니므로 '복용 기록'으로만 센다.
  /// [extra]: 한 시간에 기록이 둘 이상일 때 두 번째부터의 건수(중복 기록).
  /// 실제로 두 번 먹였는지 잘못 누른 것인지는 앱이 알 수 없으므로 따로 센다.
  ({int due, int recorded, int extra}) doseCount(
    HospitalVisit v, {
    DateTime? now,
  }) {
    if (!v.tracksMedicine) return (due: 0, recorded: 0, extra: 0);
    final at = now ?? DateTime.now();
    final mine = doses.where((d) => d.visitId == v.id).toList();
    var due = 0, recorded = 0, extra = 0;
    for (var i = 0; i < v.medDays!; i++) {
      final start = v.medStart!;
      final day = DateTime(start.year, start.month, start.day + i);
      for (final t in v.medTimes) {
        final n = mine.where((d) => sameDay(d.day, day) && d.slot == t).length;
        if (n > 0) recorded++;
        if (n > 1) extra += n - 1;
        if (n > 0 || !slotTime(day, t).isAfter(at)) due++;
      }
    }
    return (due: due, recorded: recorded, extra: extra);
  }

  /// '먹였어요' 한 번 탭
  Future<void> giveDose(HospitalVisit v, String slot, {DateTime? day}) async {
    final now = DateTime.now();
    final d = day ?? now;
    await _put(
      _doses,
      MedDose(
        id: _newId('dose'),
        petId: v.petId,
        visitId: v.id,
        day: DateTime(d.year, d.month, d.day),
        slot: slot,
        givenAt: now,
        by: myId,
      ),
      _life?.saveDose,
    );
  }

  /// 잘못 누른 복용 기록 지우기
  Future<void> undoDose(String id) => _remove(_doses, id, _life?.deleteDose);

  /// 선택한 반려견의 예방 일정, 다음 날짜 순 (끝낸 '한 번만' 일정은 뒤로)
  List<Prevention> get preventions =>
      allPreventions.where((p) => p.petId == selectedPetId).toList()
        ..sort((a, b) {
          if (a.done != b.done) return a.done ? 1 : -1;
          return a.next.compareTo(b.next);
        });

  /// 예시 모드(서버 없음)에서 보여줄 생활 기록
  void _seedLife() {
    visits.add(
      HospitalVisit(
        id: 'v1',
        petId: 'tori',
        date: _inDays(-3, 15),
        clinic: 'OO동물병원',
        reason: '재진',
        tests: ['피검사'],
        memo: '간 수치 조금 높음. 2주 뒤 재검. 위장약 5일.',
        cost: 45000,
        nextVisit: _inDays(17),
        medicine: '위장약',
        medTrack: true,
        medStart: _inDays(-1),
        medDays: 5,
        medTimes: ['08:00', '19:00'],
        photos: [
          Attachment(id: 'p1', kind: '결과지'),
          Attachment(id: 'p2', kind: '영수증'),
        ],
      ),
    );
    _doses.items.addAll([
      MedDose(
        id: 'dose1',
        petId: 'tori',
        visitId: 'v1',
        day: _inDays(-1),
        slot: '08:00',
        givenAt: _inDays(-1, 8, 5),
      ),
      MedDose(
        id: 'dose2',
        petId: 'tori',
        visitId: 'v1',
        day: _inDays(-1),
        slot: '19:00',
        givenAt: _inDays(-1, 19, 20),
      ),
      MedDose(
        id: 'dose3',
        petId: 'tori',
        visitId: 'v1',
        day: _inDays(0),
        slot: '08:00',
        givenAt: _inDays(0, 8, 12),
      ),
    ]);
    allPreventions.addAll([
      Prevention(
        id: 'hw',
        petId: 'tori',
        name: '심장사상충 약',
        next: _inDays(3),
        last: _inDays(-28),
      ),
      Prevention(
        id: 'worm',
        petId: 'tori',
        name: '구충제',
        cycle: '3개월마다',
        next: _inDays(20),
        last: _inDays(-71),
      ),
      Prevention(
        id: 'dhppl',
        petId: 'tori',
        name: '종합백신',
        cycle: '매년',
        next: _inDays(110),
        last: _inDays(-255),
      ),
      Prevention(
        id: 'rabies',
        petId: 'tori',
        name: '광견병',
        cycle: '매년',
        next: _inDays(149),
        last: _inDays(-216),
      ),
    ]);
    foods.add(
      FoodLog(
        id: 'f1',
        petId: 'tori',
        date: _inDays(-6, 9),
        fromFood: '사료 A',
        toFood: '사료 B',
        way: '섞어서 천천히',
        watch: true,
        cost: 32000,
      ),
    );
    dailies.addAll([
      DailyLog(
        id: 'd1',
        petId: 'tori',
        date: _inDays(-1, 19, 10),
        minutes: 40,
        walkMood: '신나게',
        potty: ['소변', '대변'],
      ),
      DailyLog(
        id: 'd2',
        petId: 'tori',
        date: _inDays(-3, 15, 30),
        type: DailyLog.weight,
        weightKg: 5.6,
        place: '병원에서',
      ),
      DailyLog(
        id: 'd3',
        petId: 'tori',
        date: _inDays(-9, 14),
        type: DailyLog.groom,
        groomItems: ['목욕', '발톱'],
        cost: 10000,
      ),
      DailyLog(
        id: 'd4',
        petId: 'tori',
        date: _inDays(-39, 11),
        type: DailyLog.weight,
        weightKg: 5.5,
        place: '병원에서',
      ),
      DailyLog(
        id: 'd5',
        petId: 'tori',
        date: _inDays(-70, 11),
        type: DailyLog.weight,
        weightKg: 5.4,
        place: '집에서',
      ),
    ]);
  }

  String _newId(String prefix) => isCloud
      ? const Uuid().v4()
      : '$prefix-${DateTime.now().microsecondsSinceEpoch}';

  DateTime get _nowMinute {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, now.hour, now.minute);
  }

  HospitalVisit visitDraft() => HospitalVisit(
    id: _newId('visit'),
    petId: selectedPetId,
    date: _nowMinute,
  );
  FoodLog foodDraft() => FoodLog(
    id: _newId('food'),
    petId: selectedPetId,
    date: _nowMinute,
    fromFood: latestFood,
    way: '섞어서 천천히',
    amount: '조금',
  );
  DailyLog dailyDraft() => DailyLog(
    id: _newId('daily'),
    petId: selectedPetId,
    date: _nowMinute,
    walkMood: '보통',
    weightKg: lastWeight?.weightKg ?? _petWeight ?? 5.0,
    place: '집에서',
  );

  double? get _petWeight =>
      double.tryParse(pet.weight.replaceAll(RegExp(r'[^0-9.]'), ''));

  /// 가장 최근에 바꾼 사료 이름 (없으면 빈 글자)
  String get latestFood {
    final feeds =
        foods
            .where((f) => f.petId == selectedPetId && f.type == FoodLog.feed)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return feeds.isEmpty ? '' : feeds.first.toFood;
  }

  /// 선택한 반려견의 체중 기록, 최근순
  List<DailyLog> get weights =>
      dailies
          .where((d) => d.petId == selectedPetId && d.type == DailyLog.weight)
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  DailyLog? get lastWeight => weights.firstOrNull;

  /// 지금 '3일 동안 지켜보기' 중인 먹는 것 기록 (가장 최근 것)
  FoodLog? get watching {
    final today = _inDays(0);
    final list = foods.where((f) {
      if (f.petId != selectedPetId || !f.watch) return false;
      final d = DateTime(f.date.year, f.date.month, f.date.day);
      final days = today.difference(d).inDays;
      return days >= 0 && days < FoodLog.watchDays;
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
    return list.firstOrNull;
  }

  /// 어떤 날 직전 [days]일 안에 사료를 바꾸거나 새 간식을 먹은 기록 (가장 가까운 것)
  FoodLog? foodChangeBefore(DateTime day, {int days = FoodLog.watchDays}) {
    final list = foods.where((f) {
      if (f.petId != selectedPetId || f.type == FoodLog.other) return false;
      final gap = DateTime(
        day.year,
        day.month,
        day.day,
      ).difference(DateTime(f.date.year, f.date.month, f.date.day)).inDays;
      return gap >= 0 && gap <= days;
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
    return list.firstOrNull;
  }

  // ── 서버와 맞추기 ──
  // 서버 테이블(supabase/add_life_records.sql, add_food_daily.sql)이 있으면 서버에 저장하고,
  // 없거나 연결이 안 되면 이 기기에 보관했다가 다음에 앱을 열 때 올린다.
  LifeRepository? get _life =>
      repository is LifeRepository ? repository as LifeRepository : null;

  /// 서버의 병원 기록 테이블을 쓸 수 있는지. false면 기기에만 저장 중.
  bool get lifeSynced => _visits.synced;

  static const _offlineWarning = '서버에 저장하지 못해 이 기기에 보관했어요. 다음에 앱을 열 때 다시 올려요.';

  Future<void> _syncLife() async {
    final life = _life;
    if (life == null) return;
    await _visits.sync(life.loadVisits, life.saveVisit);
    await _foods.sync(life.loadFoods, life.saveFood);
    await _dailies.sync(life.loadDailies, life.saveDaily);
    await _preventions.sync(life.loadPreventions, life.savePrevention);
    await _doses.sync(life.loadDoses, life.saveDose);
    await _syncMoods(life);
  }

  Future<void> _put<T>(
    LifeBox<T> box,
    T item,
    Future<void> Function(T)? remote,
  ) async {
    box.put(item);
    lastWarning = null;
    notifyListeners();
    if (!isCloud) return;
    if (!await box.store(item, remote)) lastWarning = _offlineWarning;
  }

  Future<void> _remove<T>(
    LifeBox<T> box,
    String id,
    Future<void> Function(String)? remote,
  ) async {
    if (isCloud) {
      await box.remove(id, remote);
    } else {
      box.items.removeWhere((x) => box.idOf(x) == id);
    }
    if (!_disposed) notifyListeners();
  }

  /// 병원 기록 저장. [prevented]는 이번 방문에서 한 예방 일정 (접종 · 예방).
  Future<void> saveVisit(
    HospitalVisit visit, {
    List<Prevention> prevented = const [],
  }) async {
    final before = visits.where((v) => v.id == visit.id).firstOrNull;
    await _put(_visits, visit, _life?.saveVisit);
    await _dropPhotos(before?.photos, visit.photos);
    for (final p in prevented) {
      final warning = lastWarning;
      await completePrevention(p, on: visit.date);
      lastWarning ??= warning;
    }
  }

  Future<void> deleteVisit(String id) async {
    final before = visits.where((v) => v.id == id).firstOrNull;
    await _remove(_visits, id, _life?.deleteVisit);
    await _dropPhotos(before?.photos, const []);
  }

  Future<void> saveFood(FoodLog log) async {
    final before = foods.where((f) => f.id == log.id).firstOrNull;
    await _put(_foods, log, _life?.saveFood);
    await _dropPhotos(before?.photos, log.photos);
  }

  Future<void> deleteFood(String id) async {
    final before = foods.where((f) => f.id == id).firstOrNull;
    await _remove(_foods, id, _life?.deleteFood);
    await _dropPhotos(before?.photos, const []);
  }

  /// 기록에서 뺀 사진을 서버 저장소와 기기에서 지운다 (실패해도 기록은 그대로)
  Future<void> _dropPhotos(
    List<Attachment>? before,
    List<Attachment> now,
  ) async {
    if (before == null) return;
    final kept = {for (final a in now) a.id};
    final gone = before.where((a) => !kept.contains(a.id)).toList();
    for (final a in gone) {
      await AttachmentFiles.remove(a.file);
    }
    final paths = [for (final a in gone) ?a.path];
    if (paths.isEmpty || _life == null) return;
    try {
      await _life!.removePhotos(paths);
    } catch (_) {}
  }

  // ── 예방 일정 ──
  Prevention preventionDraft() => Prevention(
    id: _newId('prev'),
    petId: selectedPetId,
    name: '',
    next: _inDays(30),
    by: myId,
  );

  Future<void> savePrevention(Prevention p) =>
      _put(_preventions, p, _life?.savePrevention);
  Future<void> deletePrevention(String id) =>
      _remove(_preventions, id, _life?.deletePrevention);

  /// '했어요': 지난번을 [on](기본 오늘)으로, 다음 날짜는 주기대로. '한 번만'이면 끝냄.
  Future<void> completePrevention(Prevention p, {DateTime? on}) {
    final day = on ?? DateTime.now();
    final done = DateTime(day.year, day.month, day.day);
    // 예정일 즈음에 했으면 예정일 기준으로, 많이 늦거나 일찍 했으면 한 날 기준으로 다음을 잡는다
    final base = (done.difference(p.next).inDays.abs() <= 7) ? p.next : done;
    final next = Prevention.after(base, p.cycle);
    p
      ..last = done
      ..done = next == null
      ..next = next ?? p.next;
    return savePrevention(p);
  }

  /// 일상 기록 저장. 가장 최근 체중이면 반려견 프로필의 체중도 함께 바꾼다.
  Future<void> saveDaily(DailyLog log) async {
    final before = _latestWeight(log.id);
    await _put(_dailies, log, _life?.saveDaily);
    if (before != null && lastWeight?.id != log.id) {
      await _undoPetWeight(before);
    }
    if (log.type == DailyLog.weight && lastWeight?.id == log.id) {
      final warning = lastWarning;
      try {
        await savePet(pet.copy()..weight = log.weightText);
      } catch (_) {}
      lastWarning = warning;
    }
  }

  Future<void> deleteDaily(String id) async {
    final before = _latestWeight(id);
    await _remove(_dailies, id, _life?.deleteDaily);
    if (before != null) await _undoPetWeight(before);
  }

  /// [id]가 가장 최근 체중이면 그 기록
  DailyLog? _latestWeight(String id) =>
      lastWeight?.id == id ? lastWeight : null;

  /// 체중을 지우거나 고쳐 최근 체중이 바뀌면, 그 값이 들어가 있던 프로필 체중도 되돌린다
  Future<void> _undoPetWeight(DailyLog old) async {
    final now = _petWeight;
    if (now == null || (now - old.weightKg).abs() > 0.05) return;
    final warning = lastWarning;
    try {
      await savePet(pet.copy()..weight = lastWeight?.weightText ?? '');
    } catch (_) {}
    lastWarning = warning;
  }

  /// 앞으로의 일정 + 날짜가 지났는데 아직 안 한 예방 일정, 날짜순. 예방 일정과 병원 기록의 "다음 방문일"이 들어온다.
  List<Schedule> get upcoming {
    final today = _inDays(0);
    return [
          for (final p in allPreventions)
            if (!p.done)
              Schedule(
                id: 'prev-${p.id}',
                petId: p.petId,
                title: p.name,
                date: p.next,
                detail: p.cycle,
                iconKind: p.iconKind,
                prevention: p,
              ),
          for (final v in visits)
            if (v.nextVisit != null)
              Schedule(
                id: 'next-${v.id}',
                petId: v.petId,
                title: v.tests.isEmpty ? '병원 재방문' : '${v.tests.first} 재검',
                date: v.nextVisit!,
                detail: v.clinic,
                visit: v,
              ),
        ]
        .where(
          (s) =>
              s.petId == selectedPetId &&
              (s.prevention != null || !s.date.isBefore(today)),
        )
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  /// 어느 달의 지출. 병원 · 먹는 것 · 미용 기록에 넣은 금액이 자동으로 합쳐진다.
  List<Expense> expensesOf(int year, int month) =>
      [
            for (final v in visits)
              if (v.cost > 0)
                Expense(
                  petId: v.petId,
                  category: '병원',
                  amount: v.cost,
                  date: v.date,
                ),
            for (final f in foods)
              if (f.cost > 0)
                Expense(
                  petId: f.petId,
                  category: f.expenseCategory,
                  amount: f.cost,
                  date: f.date,
                ),
            for (final d in dailies)
              if (d.cost > 0)
                Expense(
                  petId: d.petId,
                  category: d.type == DailyLog.groom ? '미용' : '기타',
                  amount: d.cost,
                  date: d.date,
                ),
          ]
          .where(
            (e) =>
                e.petId == selectedPetId &&
                e.date.year == year &&
                e.date.month == month,
          )
          .toList();

  List<Expense> get monthExpenses {
    final now = DateTime.now();
    return expensesOf(now.year, now.month);
  }

  /// 반려견별 · 날짜별 컨디션 ("petId|2026-11-11" → 좋음)
  final Map<String, Mood> _moods = {};
  final Map<String, String> _moodBy = {}; // 그 컨디션을 마지막에 남긴 사람 (서버 user_id)
  final Set<String> _pendingMoods = {}; // 아직 서버에 못 올린 컨디션
  bool _moodsSynced = false;
  static const _moodPrefix = 'mood|';
  Mood? get todayMood => _moods['$selectedPetId|${dayKey(DateTime.now())}'];
  Mood? moodOf(String petId, DateTime day) => _moods['$petId|${dayKey(day)}'];

  /// 오늘 남긴 건강 이상 기록을 "구토 1번 · 설사 1번"처럼. 없으면 null.
  /// 홈 컨디션 칸에 보여 주기만 하고 컨디션을 대신 정하지는 않는다.
  String? get todaySymptomNote {
    final now = DateTime.now();
    final counts = <String, int>{};
    for (final r in records) {
      if (r.petId != selectedPetId || !sameDay(r.date, now)) continue;
      counts[r.kind] = (counts[r.kind] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    return counts.entries.map((e) => '${e.key} ${e.value}번').join(' · ');
  }

  /// 그날 컨디션을 남긴 가족 이름. 내가 남겼거나 혼자 쓰면 null
  String? moodAuthorOf(String petId, DateTime day) =>
      authorOf(_moodBy['$petId|${dayKey(day)}']);

  /// 선택한 반려견의 컨디션 기록 (날짜 → 컨디션)
  Map<DateTime, Mood> get moods => {
    for (final e in _moods.entries)
      if (e.key.startsWith('$selectedPetId|'))
        DateTime.parse(e.key.substring(selectedPetId.length + 1)): e.value,
  };

  Future<void> _syncMoods(LifeRepository life) async {
    final Map<String, MoodMark> remote;
    try {
      remote = await life.loadMoods();
    } catch (_) {
      _moodsSynced = false;
      return;
    }
    _moodsSynced = true;
    final local = {
      for (final key in _pendingMoods)
        if (_moods[key] != null) key: _moods[key]!,
    };
    for (final e in local.entries) {
      try {
        final parts = e.key.split('|');
        await life.saveMood(parts[0], DateTime.parse(parts[1]), e.value);
        _pendingMoods.remove(e.key);
      } catch (_) {}
    }
    _moods
      ..clear()
      ..addAll(remote.map((k, v) => MapEntry(k, v.mood)))
      ..addAll(local);
    _moodBy
      ..clear()
      ..addAll({
        for (final e in remote.entries)
          if (e.value.by != null) e.key: e.value.by!,
      });
    final me = myId;
    for (final key in local.keys) {
      if (me == null) {
        _moodBy.remove(key);
      } else {
        _moodBy[key] = me;
      }
    }
    await _persistMoods();
  }

  /// [on]을 주면 지난 날 컨디션을 남긴다
  Future<void> setMood(Mood mood, {DateTime? on}) async {
    final day = on ?? DateTime.now();
    final petId = selectedPetId;
    final key = '$petId|${dayKey(day)}';
    _moods[key] = mood;
    final me = myId;
    if (me == null) {
      _moodBy.remove(key);
    } else {
      _moodBy[key] = me;
    }
    notifyListeners();
    if (!isCloud) return;
    if (_moodsSynced) {
      try {
        await _life!.saveMood(petId, day, mood);
        _pendingMoods.remove(key);
        await _persistMoods();
        return;
      } catch (_) {}
    }
    _pendingMoods.add(key);
    await _persistMoods();
  }

  /// 아직 서버에 못 올린 컨디션만 기기에 적어 둔다
  Future<void> _persistMoods() async {
    if (!isCloud) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys().where((k) => k.startsWith(_moodPrefix))) {
        if (!_pendingMoods.contains(k.substring(_moodPrefix.length))) {
          await prefs.remove(k);
        }
      }
      for (final key in _pendingMoods) {
        await prefs.setString('$_moodPrefix$key', _moods[key]!.name);
      }
    } catch (_) {}
  }

  /// 기기에 적어 둔 것(아직 서버에 못 올린 것)을 읽는다
  Future<void> _loadLocal() async {
    await _visits.loadLocal();
    await _foods.loadLocal();
    await _dailies.loadLocal();
    await _preventions.loadLocal();
    await _doses.loadLocal();
    try {
      final prefs = await SharedPreferences.getInstance();
      _read.addAll(prefs.getStringList(_readPrefKey) ?? const []);
      // 예전에는 사람 구분 없이 남겼다: 지금 로그인한 사람의 것으로 옮긴다
      final old = prefs.getStringList(_readKey);
      if (old != null && repository?.userKey != null) {
        _read.addAll(old);
        await prefs.setStringList(_readPrefKey, _read.toList());
        await prefs.remove(_readKey);
      }
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys().where((k) => k.startsWith(_moodPrefix))) {
        final mood = Mood.values.asNameMap()[prefs.getString(k)];
        if (mood == null) continue;
        final key = k.substring(_moodPrefix.length);
        _moods[key] = mood;
        _pendingMoods.add(key);
      }
    } catch (_) {}
  }

  // ── 알림 ──
  /// 휴대폰 알림을 다시 잡는 함수 (앱에서 넣어 줌, 테스트에서는 없음)
  void Function(DemoStore store)? onRemindersChanged;

  @override
  void notifyListeners() {
    super.notifyListeners();
    onRemindersChanged?.call(this);
  }

  final Set<String> _read = {};
  final Set<String> _readSent = {}; // 서버에 남은 읽음
  static const _readKey = 'notice_read';
  String get _readPrefKey => '${_readKey}_${repository?.userKey ?? 'guest'}';
  NoticeReadRepository? get _readRepo => repository is NoticeReadRepository
      ? repository as NoticeReadRepository
      : null;

  /// 서버의 읽음을 받아 합치고, 이 기기에서만 읽은 것을 올린다.
  /// 표가 아직 없거나 인터넷이 없으면 기기에만 남겨 두었다가 다음에 올린다.
  Future<void> _syncReads() async {
    final repo = _readRepo;
    if (repo == null) return;
    try {
      _readSent.addAll(await repo.loadNoticeReads());
      _read.addAll(_readSent);
      await _persistReads();
      await _sendReads();
    } catch (_) {}
  }

  Future<void> _sendReads() async {
    final repo = _readRepo;
    final pending = _read.difference(_readSent);
    if (repo == null || pending.isEmpty) return;
    try {
      await repo.saveNoticeReads(pending);
      _readSent.addAll(pending);
    } catch (_) {}
  }

  Future<void> _persistReads() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_readPrefKey, _read.toList());
    } catch (_) {}
  }

  /// 사료를 바꾼 지 며칠째인지 (바꾼 날 = 1일째)
  static int watchDay(FoodLog f) =>
      _inDays(
        0,
      ).difference(DateTime(f.date.year, f.date.month, f.date.day)).inDays +
      1;

  /// 알림 화면 목록: 예방 일정 · 재검 · AI 분석 · 병원 요약. 최근순.
  List<Notice> get notices {
    final now = DateTime.now();
    final today = _inDays(0);
    int left(DateTime d) =>
        DateTime(d.year, d.month, d.day).difference(today).inDays;
    DateTime arrive(DateTime day, [int hour = 9]) {
      final at = DateTime(day.year, day.month, day.day, hour);
      return at.isAfter(now) ? today : at;
    }

    String md(DateTime d) => '${d.month}월 ${d.day}일';
    final list = <Notice>[];
    for (final p in preventions) {
      if (p.done) continue;
      final n = left(p.next);
      if (n > 3 || n < -14) continue;
      list.add(
        Notice(
          id: 'prev-${p.id}-${dayKey(p.next)}',
          icon: switch (p.iconKind) {
            'bug' => AppIcons.bug,
            'syringe' => AppIcons.syringe,
            _ => AppIcons.pill,
          },
          color: RecordKind.hospital.color,
          tint: RecordKind.hospital.tint,
          title: n > 0
              ? '${p.name} D-$n'
              : n == 0
              ? '오늘은 ${p.name} 날이에요'
              : '${p.name} 날이 ${-n}일 지났어요',
          sub: n >= 0 ? '${md(p.next)}에 ${p.verb}' : "했다면 '했어요'를 눌러 주세요",
          at: arrive(n < 0 ? p.next : p.next.subtract(const Duration(days: 3))),
          route: '/prevention',
        ),
      );
    }
    for (final v in visits) {
      final next = v.nextVisit;
      if (v.petId != selectedPetId || next == null) continue;
      final n = left(next);
      if (n < 0 || n > 21) continue;
      final what = v.tests.isEmpty ? '병원 재방문' : '${v.tests.first} 재검';
      final from = next.subtract(const Duration(days: 21));
      list.add(
        Notice(
          id: 'revisit-${v.id}-${dayKey(next)}',
          icon: AppIcons.hospital,
          color: RecordKind.hospital.color,
          tint: RecordKind.hospital.tint,
          title: n == 0 ? '오늘 $what 날이에요' : '$what까지 $n일',
          sub: [md(next), if (v.clinic.isNotEmpty) v.clinic].join(' · '),
          at: arrive(v.date.isAfter(from) ? v.date : from),
          route: '/hospital',
          arguments: v,
        ),
      );
      // 병원 가기 일주일 전부터: 보여줄 요약
      final recent = records.where(
        (r) =>
            r.petId == selectedPetId &&
            r.kind != '메모' &&
            today.difference(r.date).inDays <= 30,
      );
      if (n <= 7 && recent.isNotEmpty) {
        final photos = recent.where((r) => r.hasPhoto).length;
        list.add(
          Notice(
            id: 'summary-${dayKey(next)}',
            icon: AppIcons.document,
            color: AppColors.textSecondary,
            tint: AppColors.fill,
            title: '병원에 보여줄 요약이 준비됐어요',
            sub: [
              '최근 30일 기록 ${recent.length}개',
              if (photos > 0) '사진 $photos장 포함',
            ].join(' · '),
            at: arrive(next.subtract(const Duration(days: 7))),
            route: '/summary',
          ),
        );
      }
    }
    for (final r in records) {
      if (r.petId != selectedPetId || r.analysis == null) continue;
      if (now.difference(r.date).inDays > 7) continue;
      final similar = similarCache[r.id]?.length ?? 0;
      list.add(
        Notice(
          id: 'ai-${r.id}',
          icon: AppIcons.spark,
          color: AppColors.primary,
          tint: AppColors.primary50,
          title: 'AI 분석이 끝났어요',
          sub: [
            recordTitle(r),
            if (r.featuresConfirmed) featureLine(r),
            if (similar > 0) '비슷했던 기록 $similar개도 찾았어요',
          ].join(' · '),
          at: r.date.isAfter(now) ? now : r.date,
          route: '/detail',
          arguments: r.id,
        ),
      );
    }
    return list..sort((a, b) => b.at.compareTo(a.at));
  }

  bool isRead(Notice n) => _read.contains(n.id);
  int get unreadCount => notices.where((n) => !isRead(n)).length;

  Future<void> markRead(Iterable<Notice> list) async {
    _read.addAll(list.map((n) => n.id));
    notifyListeners();
    if (!isCloud) return;
    await _persistReads();
    await _sendReads();
  }

  /// 선택한 반려견의 모든 기록을 한 줄 모양으로, 최근순.
  List<TimelineEntry> timeline({bool withMoods = true}) {
    final list = <TimelineEntry>[
      for (final r in records)
        if (r.petId == selectedPetId)
          r.kind == '메모'
              ? TimelineEntry(
                  date: r.date,
                  kind: RecordKind.memo,
                  icon: AppIcons.memo,
                  title: recordTitle(r),
                  recordId: r.id,
                  by: authorOf(r.by),
                )
              : TimelineEntry(
                  date: r.date,
                  kind: RecordKind.health,
                  icon: AppIcons.pulse,
                  title: recordTitle(r),
                  sub: [
                    if (r.isVomit && r.color != '미확인') colorShort(r.color),
                    if (r.isVomit && r.foam == '있음') '거품',
                  ].join(' · '),
                  recordId: r.id,
                  by: authorOf(r.by),
                ),
      for (final v in visits)
        if (v.petId == selectedPetId)
          TimelineEntry(
            date: v.date,
            kind: RecordKind.hospital,
            icon: AppIcons.hospital,
            title: v.title,
            sub: [
              if (v.medicine.isNotEmpty) v.medicine,
              if (v.cost > 0) '${won(v.cost)}원',
            ].join(' · '),
            visit: v,
            by: authorOf(v.by),
          ),
      for (final f in foods)
        if (f.petId == selectedPetId)
          TimelineEntry(
            date: f.date,
            kind: RecordKind.food,
            icon: AppIcons.food,
            title: f.title,
            sub: [
              if (f.detail.isNotEmpty) f.detail,
              if (f.cost > 0) '${won(f.cost)}원',
            ].join(' · '),
            food: f,
            by: authorOf(f.by),
          ),
      for (final d in dailies)
        if (d.petId == selectedPetId)
          TimelineEntry(
            date: d.date,
            kind: RecordKind.daily,
            icon: switch (d.type) {
              DailyLog.walk => AppIcons.walk,
              DailyLog.weight => AppIcons.weight,
              DailyLog.groom => AppIcons.groom,
              _ => AppIcons.more,
            },
            title: d.label,
            sub: d.detail,
            daily: d,
            by: authorOf(d.by),
          ),
      if (withMoods)
        for (final e in moods.entries)
          TimelineEntry(
            date: e.key,
            kind: RecordKind.daily,
            icon: e.value == Mood.bad ? AppIcons.bad : AppIcons.good,
            title: '컨디션 ${e.value.label}',
            hasTime: false,
            mood: e.value,
            by: moodAuthorOf(selectedPetId, e.key),
          ),
    ];
    return list..sort((a, b) => b.date.compareTo(a.date));
  }

  /// 어떤 날 앞뒤 [days]일 안에 있었던 다른 일 (유사 기록의 "그 무렵 있었던 일")
  List<TimelineEntry> eventsAround(
    DateTime day, {
    String? exceptRecordId,
    int days = 5,
    bool withOkay = false, // 컨디션 '보통'도 넣을지
  }) {
    final base = DateTime(day.year, day.month, day.day);
    return timeline().where((e) {
      if (e.recordId != null && e.recordId == exceptRecordId) return false;
      if (!withOkay && e.mood == Mood.okay) return false;
      final d = DateTime(e.date.year, e.date.month, e.date.day);
      return d.difference(base).inDays.abs() <= days;
    }).toList()..sort((a, b) => a.date.compareTo(b.date));
  }

  /// 선택한 반려견의 한 달 건강 리포트 (services/health_report.dart)
  MonthReport monthReport(int year, int month) => buildMonthReport(
    petId: selectedPetId,
    year: year,
    month: month,
    records: records,
    dailies: dailies,
    moods: moods,
    visits: visits,
    foods: foods,
  );

  /// 선택한 반려견의 가장 오래된 기록 날짜 (리포트에서 앞 달로 넘길 수 있는 끝)
  DateTime? get firstEntryDate => timeline().lastOrNull?.date;

  /// 유사 기록 검색 결과를 기억해 두었다가 상세 화면에서 1위를 바로 보여준다.
  final Map<String, List<String>> similarCache = {};
  void rememberSimilar(String recordId, List<String> matchIds) {
    similarCache[recordId] = matchIds;
    notifyListeners();
  }

  Pet get pet => pets.firstWhere((p) => p.id == selectedPetId);
  HealthRecord? record(String id) {
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  HealthRecord draft({String kind = '구토'}) => HealthRecord(
    id: isCloud ? const Uuid().v4() : 'new-${++_sequence}',
    petId: defaultPetId ?? selectedPetId,
    kind: kind,
    meal: '모름', // 고르지 않으면 공복으로 남지 않게
    date: isCloud ? DateTime.now() : DateTime(2026, 9, 22, 10, 30),
    color: isCloud ? '미확인' : '노란색 계열',
    solid: isCloud ? '미확인' : '있음',
    foam: isCloud ? '미확인' : '있음',
    red: isCloud ? '미확인' : '없음',
  );
  Future<void> save(HealthRecord record) async {
    if (repository != null) record = await repository!.saveRecord(record);
    if (_disposed) return;
    lastWarning = repository?.takeWarning();
    final i = records.indexWhere((r) => r.id == record.id);
    if (i < 0) {
      records.insert(0, record.copy());
    } else {
      records[i] = record.copy();
    }
    selectedDate = record.date;
    selectedPetId = record.petId;
    notifyListeners();
  }

  Future<void> delete(String id) async {
    final existing = record(id);
    if (existing != null && repository != null) {
      await repository!.deleteRecord(existing);
    }
    if (_disposed) return;
    lastWarning = repository?.takeWarning();
    records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  void selectDate(DateTime date) {
    selectedDate = date;
    notifyListeners();
  }

  void selectPet(String id) {
    selectedPetId = id;
    notifyListeners();
  }

  Future<void> savePet(Pet pet) async {
    if (repository != null) await repository!.savePet(pet);
    if (_disposed) return;
    final i = pets.indexWhere((p) => p.id == pet.id);
    if (i < 0) {
      pets.add(pet);
    } else {
      pets[i] = pet;
    }
    selectedPetId = pet.id;
    final me = myId;
    if (me != null &&
        !members.any((m) => m.petId == pet.id && m.userId == me)) {
      members.add(PetMember(petId: pet.id, userId: me, name: myName));
    }
    notifyListeners();
  }

  Future<void> setDefault(bool value) async {
    if (repository != null) {
      await repository!.setDefaultPet(value ? selectedPetId : null);
    }
    if (_disposed) return;
    defaultPetId = value ? selectedPetId : null;
    notifyListeners();
  }
}

/// 추가 패키지 없이 공유하는 상태입니다. 이전 화면에서도 저장 결과를 조회합니다.
class DemoScope extends InheritedNotifier<DemoStore> {
  const DemoScope({super.key, required DemoStore store, required super.child})
    : super(notifier: store);
  static DemoStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DemoScope>()!.notifier!;
}
