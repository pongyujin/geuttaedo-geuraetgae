import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/services/record_repository.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_store_test.dart' show MemoryRepository;

/// 병원 기록 · 컨디션 서버 저장소 흉내. [missing]이면 테이블이 아직 없는 상태.
class LifeMemoryRepository extends MemoryRepository implements LifeRepository {
  final visits = <String, HospitalVisit>{};
  final moods = <String, Mood>{};
  final moodBy = <String, String>{}; // 컨디션을 마지막에 남긴 사람
  bool missing = false, offline = false;
  void _check() {
    if (missing || offline) throw StateError('unavailable');
  }

  @override
  Future<List<HospitalVisit>> loadVisits() async {
    _check();
    return visits.values.map((v) => v.copy()).toList();
  }

  @override
  Future<void> saveVisit(HospitalVisit visit) async {
    _check();
    visits[visit.id] = visit.copy();
  }

  @override
  Future<void> deleteVisit(String id) async {
    _check();
    visits.remove(id);
  }

  final foods = <String, FoodLog>{};
  final dailies = <String, DailyLog>{};
  bool foodTablesMissing = false; // 먹는 것 · 일상 테이블만 아직 없는 상태
  void _checkFood() {
    _check();
    if (foodTablesMissing) throw StateError('no table');
  }

  @override
  Future<List<FoodLog>> loadFoods() async {
    _checkFood();
    return foods.values.map((f) => f.copy()).toList();
  }

  @override
  Future<void> saveFood(FoodLog log) async {
    _checkFood();
    foods[log.id] = log.copy();
  }

  @override
  Future<void> deleteFood(String id) async {
    _checkFood();
    foods.remove(id);
  }

  @override
  Future<List<DailyLog>> loadDailies() async {
    _checkFood();
    return dailies.values.map((d) => d.copy()).toList();
  }

  @override
  Future<void> saveDaily(DailyLog log) async {
    _checkFood();
    dailies[log.id] = log.copy();
  }

  @override
  Future<void> deleteDaily(String id) async {
    _checkFood();
    dailies.remove(id);
  }

  final preventions = <String, Prevention>{};
  final removedPhotos = <String>[];
  bool preventionTableMissing = false;
  void _checkPrevention() {
    _check();
    if (preventionTableMissing) throw StateError('no table');
  }

  @override
  Future<List<Prevention>> loadPreventions() async {
    _checkPrevention();
    return preventions.values.map((p) => p.copy()).toList();
  }

  @override
  Future<void> savePrevention(Prevention p) async {
    _checkPrevention();
    preventions[p.id] = p.copy();
  }

  @override
  Future<void> deletePrevention(String id) async {
    _checkPrevention();
    preventions.remove(id);
  }

  final doses = <String, MedDose>{};
  bool doseTableMissing = false;

  @override
  Future<List<MedDose>> loadDoses() async {
    _check();
    if (doseTableMissing) throw StateError('no table');
    return doses.values.map((d) => MedDose.fromJson(d.toJson())).toList();
  }

  @override
  Future<void> saveDose(MedDose d) async {
    _check();
    if (doseTableMissing) throw StateError('no table');
    doses[d.id] = MedDose.fromJson({...d.toJson(), 'by': userKey});
  }

  @override
  Future<void> deleteDose(String id) async {
    _check();
    doses.remove(id);
  }

  @override
  Future<void> removePhotos(List<String> paths) async {
    _check();
    removedPhotos.addAll(paths);
  }

  @override
  Future<Map<String, MoodMark>> loadMoods() async {
    _check();
    return {
      for (final e in moods.entries) e.key: (mood: e.value, by: moodBy[e.key]),
    };
  }

  @override
  Future<void> saveMood(String petId, DateTime day, Mood mood) async {
    _check();
    moods['$petId|${dayKey(day)}'] = mood;
    if (userKey != null) moodBy['$petId|${dayKey(day)}'] = userKey!;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('테이블이 있으면 병원 기록 · 컨디션을 서버에 저장하고 다시 불러온다', () async {
    final repo = LifeMemoryRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    expect(store.lifeSynced, isTrue);
    final visit = store.visitDraft()
      ..clinic = '테스트병원'
      ..cost = 30000
      ..tests = ['피검사'];
    await store.saveVisit(visit);
    await store.setMood(Mood.bad);
    expect(repo.visits[visit.id]!.clinic, '테스트병원');
    expect(repo.moods.values, [Mood.bad]);

    final restarted = DemoStore(repository: repo);
    await restarted.load();
    expect(restarted.visits.single.cost, 30000);
    expect(restarted.todayMood, Mood.bad);

    await restarted.deleteVisit(visit.id);
    expect(repo.visits, isEmpty);
  });

  test('테이블이 없으면 기기에 보관했다가, 테이블이 생기면 서버로 올린다', () async {
    final repo = LifeMemoryRepository()..missing = true;
    final store = DemoStore(repository: repo);
    await store.load();
    expect(store.lifeSynced, isFalse);
    final visit = store.visitDraft()..clinic = '기기에만';
    await store.saveVisit(visit);
    await store.setMood(Mood.good);
    expect(repo.visits, isEmpty);

    // 앱을 다시 열어도 기기에 남아 있다
    final again = DemoStore(repository: repo);
    await again.load();
    expect(again.visits.single.clinic, '기기에만');
    expect(again.todayMood, Mood.good);

    // SQL을 실행해 테이블이 생긴 뒤: 자동으로 올라가고 기기 보관분은 비운다
    repo.missing = false;
    final synced = DemoStore(repository: repo);
    await synced.load();
    expect(synced.lifeSynced, isTrue);
    expect(repo.visits[visit.id]!.clinic, '기기에만');
    expect(repo.moods.values, [Mood.good]);
    expect(synced.visits.single.clinic, '기기에만');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });

  test('저장 중 연결이 끊기면 기기에 보관하고 알린 뒤, 다음에 올린다', () async {
    final repo = LifeMemoryRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    repo.offline = true;
    final visit = store.visitDraft()..clinic = '끊김';
    await store.saveVisit(visit);
    expect(store.lastWarning, isNotNull);
    expect(repo.visits, isEmpty);
    // 서버에 있는 기록은 연결이 끊긴 동안 지울 수 없다
    repo.offline = false;
    final other = store.visitDraft()..clinic = '서버에 있음';
    await store.saveVisit(other);
    repo.offline = true;
    await expectLater(store.deleteVisit(other.id), throwsStateError);
    expect(store.visits.map((v) => v.id), contains(other.id));

    repo.offline = false;
    final next = DemoStore(repository: repo);
    await next.load();
    expect(repo.visits.keys, containsAll([visit.id, other.id]));
    expect(next.visits, hasLength(2));
  });

  test('먹는 것 · 일상: 지출 · 체중 · 지켜보기에 반영되고, 테이블이 없으면 기기에 보관했다가 올린다', () async {
    final repo = LifeMemoryRepository()..foodTablesMissing = true;
    final store = DemoStore(repository: repo);
    await store.load();
    expect(store.lifeSynced, isTrue); // 병원 테이블은 있음

    final feed = store.foodDraft()
      ..fromFood = 'A'
      ..toFood = 'B'
      ..cost = 32000;
    await store.saveFood(feed);
    final groom = store.dailyDraft()
      ..type = DailyLog.groom
      ..groomItems = ['목욕']
      ..cost = 35000;
    await store.saveDaily(groom);
    final weight = store.dailyDraft()
      ..type = DailyLog.weight
      ..weightKg = 5.7;
    await store.saveDaily(weight);
    expect(repo.foods, isEmpty);
    expect(store.lastWarning, isNull); // 테이블이 없는 것은 오류로 알리지 않는다

    expect(store.watching?.id, feed.id);
    expect(store.latestFood, 'B');
    expect(store.foodChangeBefore(DateTime.now())?.id, feed.id);
    expect(
      {for (final e in store.monthExpenses) e.category: e.amount},
      {'사료': 32000, '미용': 35000},
    );
    expect(store.pet.weight, '5.7kg'); // 최근 체중이 프로필에도 반영된다
    expect(
      store.timeline().map((e) => e.title),
      containsAll(['사료 변경 A → B', '미용 · 목욕', '체중 5.7kg']),
    );

    // add_food_daily.sql 을 실행한 뒤
    repo.foodTablesMissing = false;
    final synced = DemoStore(repository: repo);
    await synced.load();
    expect(repo.foods.keys, [feed.id]);
    expect(repo.dailies.keys, containsAll([groom.id, weight.id]));
    expect(synced.foods.single.toFood, 'B');
    await synced.deleteDaily(groom.id);
    expect(repo.dailies.keys, [weight.id]);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });

  test('예방 일정: 테이블이 없으면 기기에 두었다가 생기면 올린다', () async {
    final repo = LifeMemoryRepository()..preventionTableMissing = true;
    final store = DemoStore(repository: repo);
    await store.load();
    final p = store.preventionDraft()..name = '심장사상충 약';
    await store.savePrevention(p);
    expect(repo.preventions, isEmpty);
    expect(store.preventions.single.name, '심장사상충 약');

    repo.preventionTableMissing = false;
    final restarted = DemoStore(repository: repo);
    await restarted.load();
    expect(repo.preventions[p.id]!.name, '심장사상충 약');
    await restarted.completePrevention(restarted.preventions.single);
    expect(repo.preventions[p.id]!.last, isNotNull);
  });

  test('기록에서 뺀 사진은 저장소에서도 지운다', () async {
    final repo = LifeMemoryRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    final visit = store.visitDraft()
      ..photos = [
        Attachment(id: 'a', kind: '결과지', path: 'u/visit-x/a.jpg'),
        Attachment(id: 'b', kind: '영수증', path: 'u/visit-x/b.jpg'),
      ];
    await store.saveVisit(visit);
    final edited = store.visits.single.copy()..photos.removeAt(1);
    await store.saveVisit(edited);
    expect(repo.removedPhotos, ['u/visit-x/b.jpg']);
    await store.deleteVisit(visit.id);
    expect(repo.removedPhotos, ['u/visit-x/b.jpg', 'u/visit-x/a.jpg']);
  });
}
