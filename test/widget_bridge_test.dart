import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/services/widget_bridge.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';

/// 홈 화면 위젯에 넘기는 것: 선택한 반려견의 오늘 · 처방 일정 · 다가오는 일정
void main() {
  test('위젯 스냅샷: 이름, 처방 일정, 다가오는 일정', () {
    final store = DemoStore();
    final snap = WidgetBridge.snapshot(store)!;
    expect(snap['pet']['name'], '토리');
    final meds = snap['meds'] as List;
    expect(meds.single['name'], '위장약');
    expect(meds.single['times'], ['08:00', '19:00']);
    expect(meds.single['days'], 5);
    expect((snap['plans'] as List).length, lessThanOrEqualTo(5));
    expect(snap.containsKey('token'), isFalse); // 열쇠는 기기에서만 넣는다
  });

  test('처방이 끝난 약은 넘기지 않는다', () {
    final store = DemoStore();
    final later = DateTime.now().add(const Duration(days: 30));
    final snap = WidgetBridge.snapshot(store, now: later)!;
    expect(snap['meds'], isEmpty);
  });
  test('앱에서 산책을 남기면 스냅샷이 바뀌어 위젯이 다시 그려진다', () async {
    final store = DemoStore();
    final before = WidgetBridge.snapshot(store)!['walks'] as int;
    await store.saveDaily(
      DailyLog(id: 'w-new', petId: store.selectedPetId, date: DateTime.now()),
    );
    expect(WidgetBridge.snapshot(store)!['walks'], before + 1);
  });

  test('앱에 가족의 복용 기록이 들어오면 스냅샷이 바뀌어 위젯이 다시 그려진다', () async {
    final store = DemoStore();
    final before = WidgetBridge.snapshot(store)!['doses'] as int;
    await store.giveDose(store.visits.first, '19:00');
    expect(WidgetBridge.snapshot(store)!['doses'], before + 1);
  });
}
