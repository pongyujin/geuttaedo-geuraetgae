import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// 생활 기록 한 종류(병원 · 먹는 것 · 일상)의 보관함.
/// 서버 테이블이 있으면 서버에 저장하고, 없거나 연결이 안 되면 이 기기에 보관했다가
/// 다음에 앱을 열 때 올린다. 기기에는 "아직 서버에 못 올린 것"만 적어 둔다.
class LifeBox<T> {
  LifeBox({
    required this.prefsKey,
    required this.idOf,
    required this.toJson,
    required this.fromJson,
    this.copyOf,
  });
  final String prefsKey;

  /// 메모리 안 복사 (방금 고른 사진처럼 기기에 적지 않는 값도 함께 옮긴다)
  final T Function(T)? copyOf;
  final String Function(T) idOf;
  final Map<String, dynamic> Function(T) toJson;
  final T Function(Map<String, dynamic>) fromJson;

  final List<T> items = [];
  final Set<String> pending = {}; // 아직 서버에 못 올린 것
  bool synced = false; // 서버 테이블을 쓸 수 있는지

  T _copy(T item) => copyOf?.call(item) ?? fromJson(toJson(item));

  /// 기기에 적어 둔 것을 읽는다
  Future<void> loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null) return;
      items
        ..clear()
        ..addAll(
          (jsonDecode(raw) as List).map(
            (j) => fromJson(Map<String, dynamic>.from(j as Map)),
          ),
        );
      pending
        ..clear()
        ..addAll(items.map(idOf));
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final local = items.where((x) => pending.contains(idOf(x)));
      if (local.isEmpty) {
        await prefs.remove(prefsKey);
      } else {
        await prefs.setString(prefsKey, jsonEncode(local.map(toJson).toList()));
      }
    } catch (_) {}
  }

  /// 서버 것을 불러오고, 기기에 남아 있던 것을 올린다 (기기 쪽이 더 새 것).
  Future<void> sync(
    Future<List<T>> Function() load,
    Future<void> Function(T) save,
  ) async {
    final List<T> remote;
    try {
      remote = await load();
    } catch (_) {
      // 테이블이 아직 없거나 연결이 안 됨: 기기에 있는 것으로 계속 쓴다
      synced = false;
      return;
    }
    synced = true;
    final local = items.where((x) => pending.contains(idOf(x))).toList();
    for (final x in local) {
      try {
        await save(x);
        pending.remove(idOf(x));
      } catch (_) {}
    }
    final localIds = local.map(idOf).toSet();
    items
      ..clear()
      ..addAll(remote.where((x) => !localIds.contains(idOf(x))))
      ..addAll(local);
    await _persist();
  }

  /// 오프라인으로 시작할 때: 마지막으로 받은 서버 기록을 채운다 (못 올린 기기 기록이 우선)
  void restore(List<dynamic> saved) {
    final have = items.where((x) => pending.contains(idOf(x))).toList();
    final ids = have.map(idOf).toSet();
    items
      ..clear()
      ..addAll(
        saved
            .map((j) => fromJson(Map<String, dynamic>.from(j as Map)))
            .where((x) => !ids.contains(idOf(x))),
      )
      ..addAll(have);
    synced = false;
  }

  /// 화면에 먼저 반영한다 (저장 전)
  void put(T item) {
    final i = items.indexWhere((x) => idOf(x) == idOf(item));
    if (i < 0) {
      items.add(_copy(item));
    } else {
      items[i] = _copy(item);
    }
  }

  /// 서버에 저장한다. 실패해서 기기에 보관했으면 false.
  Future<bool> store(T item, Future<void> Function(T)? remote) async {
    var ok = true;
    if (synced && remote != null) {
      // 보관함 안의 것을 올린다: 올리면서 적히는 사진 경로가 화면에 보이는 기록에 남도록
      final boxed = items.where((x) => idOf(x) == idOf(item)).firstOrNull;
      try {
        await remote(boxed ?? item);
        pending.remove(idOf(item));
        await _persist();
        return true;
      } catch (_) {
        ok = false;
      }
    }
    pending.add(idOf(item));
    await _persist();
    return ok;
  }

  /// 서버에 올라간 기록은 서버에서 먼저 지운다. 실패하면 그대로 두고 오류를 던진다.
  Future<void> remove(String id, Future<void> Function(String)? remote) async {
    if (!synced && !pending.contains(id)) {
      throw const FormatException('인터넷에 연결된 뒤에 지울 수 있어요.');
    }
    if (synced && remote != null && !pending.contains(id)) await remote(id);
    items.removeWhere((x) => idOf(x) == id);
    pending.remove(id);
    await _persist();
  }
}
