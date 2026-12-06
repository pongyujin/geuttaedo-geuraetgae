import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/components/timeline_row.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/screens/family_screen.dart';
import 'package:geuttaedo_geuraetgae/services/family_repository.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'cloud_store_test.dart' show MemoryRepository;
import 'life_sync_test.dart' show LifeMemoryRepository;

/// 가족 공유 흉내: 서버처럼 내가 가족인 반려견의 기록만 돌려준다
class FamilyMemoryRepository extends MemoryRepository
    implements FamilyRepository {
  FamilyMemoryRepository() {
    userKey = 'me';
    pets.add(Pet(id: 'other', name: '보리'));
    records.addAll([
      HealthRecord(
        id: 'mine',
        petId: 'pet',
        date: DateTime(2026, 11, 2),
        by: 'me',
      ),
      HealthRecord(
        id: 'mom',
        petId: 'pet',
        date: DateTime(2026, 11, 3),
        by: 'mom',
        kind: '메모',
        memo: '약 줬어요',
      ),
      HealthRecord(
        id: 'bori',
        petId: 'other',
        date: DateTime(2026, 11, 4),
        by: 'aunt',
      ),
    ]);
  }
  void Function(String table)? onChange; // 실시간 흉내
  @override
  void Function() watchChanges(void Function(String table) onChange) {
    this.onChange = onChange;
    return () => this.onChange = null;
  }

  final members = <PetMember>[
    const PetMember(petId: 'pet', userId: 'me', name: '언니'),
    const PetMember(petId: 'pet', userId: 'mom', name: '엄마'),
    const PetMember(petId: 'other', userId: 'aunt', name: '이모'),
  ];
  final invites = <String, String>{};

  bool _mine(String petId) =>
      members.any((m) => m.petId == petId && m.userId == userKey);

  @override
  Future<List<Pet>> loadPets() async =>
      (await super.loadPets()).where((p) => _mine(p.id)).toList();
  @override
  Future<List<HealthRecord>> loadRecords() async =>
      (await super.loadRecords()).where((r) => _mine(r.petId)).toList();
  @override
  Future<List<PetMember>> loadMembers() async =>
      members.where((m) => _mine(m.petId)).toList();
  @override
  Future<String> createInvite(String petId) async {
    invites['BORI2345'] = petId;
    return 'BORI2345';
  }

  @override
  Future<String> joinPet(String code, String name) async {
    final petId = invites[code.toUpperCase().replaceAll('-', '')];
    if (petId == null) throw Exception('P0002 초대 코드가 맞지 않거나 기간이 지났어요.');
    members.add(PetMember(petId: petId, userId: userKey!, name: name));
    return petId;
  }

  @override
  Future<void> setMyName(String name) async {}
  @override
  Future<void> removeMember(String petId, String userId) async =>
      members.removeWhere((m) => m.petId == petId && m.userId == userId);
}

/// 가족 + 컨디션 · 예방 일정 서버 흉내 (엄마와 함께 '콩이'를 돌본다)
class FamilyLifeRepository extends LifeMemoryRepository
    implements FamilyRepository {
  FamilyLifeRepository() {
    userKey = 'me';
  }
  final members = <PetMember>[
    const PetMember(petId: 'pet', userId: 'me', name: '언니'),
    const PetMember(petId: 'pet', userId: 'mom', name: '엄마'),
  ];
  void Function(String table)? onChange;
  @override
  void Function() watchChanges(void Function(String table) onChange) {
    this.onChange = onChange;
    return () => this.onChange = null;
  }

  @override
  Future<List<PetMember>> loadMembers() async => [...members];
  @override
  Future<String> createInvite(String petId) async => 'ABCD2345';
  @override
  Future<String> joinPet(String code, String name) async => 'pet';
  @override
  Future<void> setMyName(String name) async {}
  @override
  Future<void> removeMember(String petId, String userId) async =>
      members.removeWhere((m) => m.petId == petId && m.userId == userId);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('가족이 남긴 기록에만 이름이 붙고, 가족인 반려견만 보여요', () async {
    final repo = FamilyMemoryRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    expect(store.pets.map((p) => p.id), ['pet']); // 보리는 아직 가족이 아님
    expect(store.family.map((m) => m.name), ['언니', '엄마']);
    final by = {for (final e in store.timeline()) e.recordId: e.by};
    expect(by['mine'], isNull);
    expect(by['mom'], '엄마');
    expect(store.myName, '언니');

    // 엄마를 내보내면 혼자라서 이름을 붙이지 않는다
    await store.removeMember('mom');
    expect(store.timeline().every((e) => e.by == null), isTrue);
  });

  test('초대 코드로 가족이 되면 그 반려견과 기록이 생기고, 나가면 사라져요', () async {
    final repo = FamilyMemoryRepository();
    repo.invites['BORI2345'] = 'other';
    final store = DemoStore(repository: repo);
    await store.load();
    await expectLater(store.joinPet('XXXX-0000', '언니'), throwsException);
    await store.joinPet('bori-2345', '언니');
    expect(store.pets.map((p) => p.id), containsAll(['pet', 'other']));
    expect(store.selectedPetId, 'other');
    expect(store.record('bori'), isNotNull);
    expect(store.timeline().single.by, '이모');
    await store.removeMember('me');
    expect(store.pets.map((p) => p.id), ['pet']);
    expect(store.record('bori'), isNull);
  });

  testWidgets('가족 화면: 초대 코드 만들기, 기록 줄에 가족 이름', (tester) async {
    final repo = FamilyMemoryRepository();
    final store = DemoStore(repository: repo);
    await tester.runAsync(store.load);
    await tester.pumpWidget(
      DemoScope(
        store: store,
        child: const MaterialApp(home: FamilyScreen()),
      ),
    );
    expect(find.text('콩이 가족 2명'), findsOneWidget);
    expect(find.text('언니 (나)'), findsOneWidget);
    await tester.tap(find.text('가족 초대 코드 만들기'));
    await tester.pumpAndSettle();
    expect(find.text('BORI-2345'), findsOneWidget);

    final mom = store.timeline().firstWhere((e) => e.recordId == 'mom');
    await tester.pumpWidget(
      DemoScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: TimelineRow(entry: mom, subtitle: '오전 12:00'),
          ),
        ),
      ),
    );
    expect(find.text('오전 12:00 · 엄마 기록'), findsOneWidget);
  });

  test('초대 코드 모양', () {
    expect(inviteCodeText('abcd2345'), 'ABCD-2345');
    expect(familyError(Exception('P0002')), contains('기간이 지났어요'));
  });

  test('컨디션 · 예방 일정에도 남긴 가족 이름이 붙어요', () async {
    final repo = FamilyLifeRepository();
    final day = DateTime(2026, 11, 5);
    repo.moods['pet|${dayKey(day)}'] = Mood.bad;
    repo.moodBy['pet|${dayKey(day)}'] = 'mom';
    repo.preventions['p1'] = Prevention(
      id: 'p1',
      petId: 'pet',
      name: '심장사상충 약',
      next: DateTime(2026, 12, 14),
      by: 'mom',
    );
    final store = DemoStore(repository: repo);
    await store.load();
    store.selectPet('pet');
    expect(store.moodAuthorOf('pet', day), '엄마');
    final moodEntry = store.timeline().firstWhere((e) => e.mood != null);
    expect(moodEntry.by, '엄마');
    expect(store.authorOf(store.preventions.single.by), '엄마');

    // 내가 컨디션을 고치면 내 기록이 된다 (이름 안 붙음)
    await store.setMood(Mood.good, on: day);
    expect(store.moodAuthorOf('pet', day), isNull);
    // 내가 만든 예방 일정은 이름이 안 붙는다
    expect(store.authorOf(store.preventionDraft().by), isNull);
  });

  test('가족이 기록을 남기면 실시간으로 다시 받아와요', () async {
    final repo = FamilyLifeRepository();
    final store = DemoStore(repository: repo);
    await store.load();
    expect(repo.onChange, isNotNull);
    expect(store.records.where((r) => r.id == 'live'), isEmpty);

    repo.records.add(
      HealthRecord(
        id: 'live',
        petId: 'pet',
        date: DateTime(2026, 11, 6),
        by: 'mom',
      ),
    );
    repo.onChange!('health_records');
    repo.onChange!('health_records'); // 여러 번 와도 한 번만 받아온다
    await Future<void>.delayed(
      DemoStore.changeDelay + const Duration(milliseconds: 300),
    );
    expect(store.record('live')?.by, 'mom');

    store.dispose();
    expect(repo.onChange, isNull);
  });
}
