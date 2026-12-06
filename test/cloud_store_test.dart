import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/health_record.dart';
import 'package:geuttaedo_geuraetgae/services/record_repository.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';

class MemoryRepository implements RecordRepository {
  final pets = <Pet>[Pet(id: 'pet', name: '콩이')];
  final records = <HealthRecord>[];
  bool fail = false;
  @override
  String? defaultPetId = 'pet';
  @override
  Future<List<Pet>> loadPets() async => pets.map((p) => p.copy()).toList();
  @override
  Future<List<HealthRecord>> loadRecords() async =>
      records.map((r) => r.copy()).toList();
  @override
  Future<HealthRecord> saveRecord(HealthRecord record) async {
    if (fail) throw StateError('offline');
    final saved = record.copy();
    records.removeWhere((r) => r.id == saved.id);
    records.insert(0, saved);
    return saved;
  }

  @override
  Future<void> deleteRecord(HealthRecord record) async {
    if (fail) throw StateError('offline');
    records.removeWhere((r) => r.id == record.id);
  }

  @override
  Future<void> savePet(Pet pet) async {
    if (fail) throw StateError('offline');
    pets.removeWhere((p) => p.id == pet.id);
    pets.add(pet.copy());
  }

  @override
  Future<void> setDefaultPet(String? id) async => defaultPetId = id;
  @override
  String? userKey;
  @override
  String? takeWarning() => null;
  @override
  Future<String> photoUrl(String path) async => 'https://example.test/$path';
}

void main() {
  test('새 상태에서 저장한 기록·사진 경로 복원, 수정·삭제 반영', () async {
    final repository = MemoryRepository();
    final first = DemoStore(repository: repository);
    await first.load();
    expect(first.records, isEmpty);
    expect(first.pet.name, '콩이');
    final draft = first.draft()
      ..memo = '아침 기록'
      ..photoPath = 'user/record/photo.jpg'
      ..hasPhoto = true;
    expect(draft.red, '미확인');
    await first.save(draft);
    final restarted = DemoStore(repository: repository);
    await restarted.load();
    expect(restarted.record(draft.id)!.photoPath, draft.photoPath);
    await restarted.save(draft.copy()..memo = '수정');
    await first.load();
    expect(first.record(draft.id)!.memo, '수정');
    await restarted.delete(draft.id);
    await first.load();
    expect(first.records, isEmpty);
    first.dispose();
    restarted.dispose();
  });
  test('저장·삭제 실패 시 기존 기록 보존', () async {
    final repository = MemoryRepository();
    final store = DemoStore(repository: repository);
    await store.load();
    final original = store.draft()..memo = '원본';
    await store.save(original);
    repository.fail = true;
    await expectLater(
      store.save(original.copy()..memo = '변경'),
      throwsStateError,
    );
    expect(store.record(original.id)!.memo, '원본');
    await expectLater(store.delete(original.id), throwsStateError);
    expect(store.record(original.id), isNotNull);
    store.dispose();
  });
  test('로그아웃으로 상태가 해제된 후 응답해도 알림을 발행하지 않음', () async {
    final store = DemoStore(repository: MemoryRepository());
    final loading = store.load();
    store.dispose();
    await loading;
    expect(store.records, isEmpty);
  });
}
