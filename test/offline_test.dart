import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/services/server_config.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'life_sync_test.dart' show LifeMemoryRepository;

class OfflineRepository extends LifeMemoryRepository {
  bool down = false;
  @override
  Future<List<Pet>> loadPets() async {
    if (down) throw StateError('no network');
    return super.loadPets();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(OfflineRepository, DemoStore)> online() async {
    final repo = OfflineRepository()..userKey = 'user-a';
    repo.records.add(
      HealthRecord(
        id: 'r1',
        petId: 'pet',
        date: DateTime(2026, 11, 1, 9),
        photoPath: 'user-a/r1/x.jpg',
        analysis: {'color': 'yellow'},
      ),
    );
    final store = DemoStore(repository: repo);
    await store.load();
    await store.saveVisit(store.visitDraft()..clinic = '튼튼동물병원');
    await store.setMood(Mood.bad, on: DateTime(2026, 11, 2));
    await store.saveSnapshot();
    return (repo, store);
  }

  test('인터넷 없이 켜면 마지막 기록으로 시작하고, 연결되면 다시 맞춘다', () async {
    final (repo, _) = await online();
    repo
      ..down = true
      ..offline = true;
    final store = DemoStore(repository: repo);
    await store.load();
    expect(store.offline, isTrue);
    expect(store.pets.single.name, '콩이');
    expect(store.records.single.hasPhoto, isTrue);
    expect(store.records.single.analysis, {'color': 'yellow'});
    expect(store.visits.single.clinic, '튼튼동물병원');
    expect(store.moodOf('pet', DateTime(2026, 11, 2)), Mood.bad);

    // 오프라인에서 남긴 생활 기록은 보관하고, 서버에 있는 기록은 지우지 못한다
    final offlineVisit = store.visitDraft()..clinic = '오프라인병원';
    await store.saveVisit(offlineVisit);
    await expectLater(
      store.deleteVisit(store.visits.first.id),
      throwsFormatException,
    );
    expect(store.visits.length, 2);

    // 오프라인으로 다시 켜도 둘 다 보인다
    final again = DemoStore(repository: repo);
    await again.load();
    expect(again.visits.length, 2);

    repo
      ..down = false
      ..offline = false;
    await again.load();
    expect(again.offline, isFalse);
    expect(again.visits.length, 2);
    expect(repo.visits.length, 2);
  });

  test('다른 사람으로 로그인하면 남의 기록을 보여주지 않는다', () async {
    final (repo, _) = await online();
    repo
      ..down = true
      ..offline = true
      ..userKey = 'user-b';
    await expectLater(
      DemoStore(repository: repo).load(),
      throwsA(isA<StateError>()),
    );
    // 로그아웃하면 기기에 남긴 것도 지운다
    await DemoStore.clearSnapshots();
    repo.userKey = 'user-a';
    await expectLater(
      DemoStore(repository: repo).load(),
      throwsA(isA<StateError>()),
    );
  });

  test('최근 체중을 지우면 프로필 체중도 그 전 값으로 돌아간다', () async {
    final (_, store) = await online();
    DailyLog weight(double kg, int day) => store.dailyDraft()
      ..type = DailyLog.weight
      ..weightKg = kg
      ..date = DateTime(2026, 11, day);
    await store.saveDaily(weight(5.4, 1));
    final wrong = weight(54, 5);
    await store.saveDaily(wrong);
    expect(store.pet.weight, '54.0kg');
    await store.deleteDaily(wrong.id);
    expect(store.pet.weight, '5.4kg');
    // 프로필에서 따로 고친 체중은 건드리지 않는다
    await store.savePet(store.pet.copy()..weight = '6.0kg');
    await store.deleteDaily(store.lastWeight!.id);
    expect(store.pet.weight, '6.0kg');
  });

  test('서버가 알려 준 주소를 예비 주소로 기억하고, 이상한 주소는 무시한다', () async {
    addTearDown(() => ServerConfig.fallbackUrl = localServerFallbackUrl);
    await ServerConfig.learn({'lan_url': 'http://192.168.0.7:8766'});
    expect(ServerConfig.fallbackUrl, 'http://192.168.0.7:8766');
    await ServerConfig.learn({'lan_url': 'http://8.8.8.8:8766'});
    await ServerConfig.learn({'lan_url': null});
    expect(ServerConfig.fallbackUrl, 'http://192.168.0.7:8766');
    ServerConfig.fallbackUrl = localServerFallbackUrl;
    await ServerConfig.load();
    expect(ServerConfig.fallbackUrl, 'http://192.168.0.7:8766');
  });
}
