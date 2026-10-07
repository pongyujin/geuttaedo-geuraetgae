import 'package:flutter/material.dart';
import '../models/health_record.dart';

/// 앱을 종료하면 초기화되는 메모리 전용 데이터입니다.
/// 네트워크 요청, 실제 AI 분석, 영구 저장은 수행하지 않습니다.
class DemoStore extends ChangeNotifier {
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
  Pet get pet => pets.firstWhere((p) => p.id == selectedPetId);
  HealthRecord? record(String id) {
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  HealthRecord draft({String kind = '구토'}) => HealthRecord(
    id: 'new-${++_sequence}',
    petId: defaultPetId ?? selectedPetId,
    kind: kind,
    date: DateTime(2026, 9, 22, 10, 30),
  );
  void save(HealthRecord record) {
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

  void delete(String id) {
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

  void savePet(Pet pet) {
    final i = pets.indexWhere((p) => p.id == pet.id);
    if (i < 0) {
      pets.add(pet);
    } else {
      pets[i] = pet;
    }
    selectedPetId = pet.id;
    notifyListeners();
  }

  void setDefault(bool value) {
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
