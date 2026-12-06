import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/life_record.dart';
import '../state/demo_store.dart';

/// 아이폰 홈 화면 위젯과 앱 사이 (supabase/add_widget.sql, ios/GeuttaedoWidget).
///
/// - 위젯은 앱의 로그인 토큰을 쓰지 않는다. 기기마다 '위젯 열쇠'를 만들어 서버에 등록하고,
///   위젯은 공개 키 + 열쇠로 widget_today · widget_set_mood · widget_give_dose · widget_add_walk 만 부른다.
/// - 앱은 위젯이 그릴 것(반려견 이름, 오늘 건강 이상, 지켜보기, 처방 일정, 다가오는 일정)을
///   App Group에 적어 두고, 위젯은 컨디션과 복용 기록만 서버에서 새로 받아온다.
/// - 위젯이 인터넷 없이 눌린 것은 위젯 쪽에 쌓였다가 앱을 열 때 여기서 올린다.

class WidgetBridge {
  static const _channel = MethodChannel('geuttaedo/widget');
  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static String? _lastJson;
  static Timer? _debounce;

  /// 기록이 바뀔 때마다 부른다 (0.8초 모아서 한 번)
  static void update(DemoStore store) {
    if (!_supported || !store.isCloud) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () => _write(store));
  }

  static Future<void> _write(DemoStore store) async {
    try {
      final user = store.myId;
      if (user == null || store.pets.isEmpty) return;
      final token = await _token(user);
      final snap = snapshot(store);
      if (snap == null) return;
      snap['token'] = token;
      snap['url'] = _url;
      snap['key'] = _key;
      final json = jsonEncode(snap);
      if (json == _lastJson) return;
      _lastJson = json;
      await _channel.invokeMethod('save', json);
    } catch (_) {
      // 위젯이 없는 빌드이거나 서버 함수가 아직 없으면 조용히 넘어간다
    }
  }

  // 서버 주소와 공개 키 (main.dart에서 넣어 줌)
  static String _url = '', _key = '';
  static void configure({required String url, required String key}) {
    _url = url;
    _key = key;
  }

  /// 이 기기 · 이 사람의 위젯 열쇠. 처음이면 만들어 서버에 등록한다.
  static Future<String> _token(String user) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'widget_token_$user';
    var token = prefs.getString(key);
    if (token == null) {
      final r = Random.secure();
      token = List.generate(
        32,
        (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      await prefs.setString(key, token);
    }
    if (prefs.getBool('${key}_ok') != true) {
      await Supabase.instance.client.rpc(
        'widget_register',
        params: {'p_token': token},
      );
      await prefs.setBool('${key}_ok', true);
    }
    return token;
  }

  /// 위젯이 그릴 것. 선택한 반려견 기준.
  @visibleForTesting
  static Map<String, dynamic>? snapshot(DemoStore store, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final today = DateTime(at.year, at.month, at.day);
    final pet = store.pets
        .where((p) => p.id == store.selectedPetId)
        .firstOrNull;
    if (pet == null) return null;
    final watch = store.watching;
    final mood = store.moodOf(pet.id, today);
    return {
      'v': 1,
      'pet': {'id': pet.id, 'name': pet.name},
      'day': dayKey(today),
      'mood': mood?.name,
      'moodBy': store.moodAuthorOf(pet.id, today),
      'symptom': store.todaySymptomNote,
      // 앱에서 산책을 남기면 위젯도 다시 그리도록 (위젯은 서버에서 산책 목록을 받는다)
      'walks': store.dailies
          .where(
            (d) =>
                d.petId == pet.id &&
                d.type == DailyLog.walk &&
                dayKey(d.date) == dayKey(today),
          )
          .length,
      // 가족이 먹인 기록이 앱에 들어오면 위젯도 다시 그리도록 (위젯은 서버에서 복용 기록을 받는다)
      'doses': store.doses
          .where((d) => d.petId == pet.id && dayKey(d.day) == dayKey(today))
          .length,
      'watch': watch == null || watch.type == FoodLog.other
          ? null
          : {
              'label': watch.type == FoodLog.feed ? '사료 바꾼 지' : '새 간식 먹은 지',
              'start': dayKey(watch.date),
            },
      'meds': [
        for (final v in store.visits)
          if (v.petId == pet.id &&
              v.tracksMedicine &&
              !v.medEnd!.isBefore(today))
            {
              'visit': v.id,
              'name': v.medicine.isEmpty ? '처방 약' : v.medicine,
              'start': dayKey(v.medStart!),
              'days': v.medDays,
              'times': v.sortedTimes,
            },
      ],
      'plans': [
        for (final s in store.upcoming)
          if (s.petId == pet.id && s.date.difference(today).inDays <= 30)
            {'title': s.title, 'date': dayKey(s.date)},
      ].take(5).toList(),
      'updated': at.toIso8601String(),
    };
  }

  /// 위젯이 인터넷 없이 눌린 것을 올리고 다시 받아온다 (앱을 열 때)
  static Future<void> flushPending(DemoStore store) async {
    if (!_supported || !store.isCloud) return;
    try {
      final raw = await _channel.invokeMethod<String>('takePending');
      if (raw == null || raw.isEmpty) return;
      final user = store.myId;
      if (user == null) return;
      final token = await _token(user);
      final client = Supabase.instance.client;
      final failed = <dynamic>[];
      for (final p in jsonDecode(raw) as List) {
        try {
          if (p['type'] == 'mood') {
            await client.rpc(
              'widget_set_mood',
              params: {
                'p_token': token,
                'p_pet': p['pet'],
                'p_day': p['day'],
                'p_mood': p['mood'],
              },
            );
          } else if (p['type'] == 'dose') {
            await client.rpc(
              'widget_give_dose',
              params: {
                'p_token': token,
                'p_pet': p['pet'],
                'p_visit': p['visit'],
                'p_day': p['day'],
                'p_slot': p['slot'],
                'p_id': p['id'],
              },
            );
          } else if (p['type'] == 'walk') {
            // 시간(분)은 서버가 지난 산책 시간으로 넣는다 (supabase/add_widget_walk.sql)
            await client.rpc(
              'widget_add_walk',
              params: {
                'p_token': token,
                'p_pet': p['pet'],
                'p_at': p['at'],
                'p_id': p['id'],
              },
            );
          }
        } catch (_) {
          failed.add(p);
        }
      }
      if (failed.isNotEmpty) {
        await _channel.invokeMethod('putPending', jsonEncode(failed));
      }
      await store.load();
    } catch (_) {}
  }

  /// 로그아웃: 열쇠를 서버에서 지우고 위젯을 비운다
  static Future<void> signOut() async {
    if (!_supported) return;
    _lastJson = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k
          in prefs
              .getKeys()
              .where((k) => k.startsWith('widget_token_'))
              .toList()) {
        final t = prefs.get(k);
        if (t is String) {
          try {
            await Supabase.instance.client.rpc(
              'widget_revoke',
              params: {'p_token': t},
            );
          } catch (_) {}
        }
        await prefs.remove(k);
      }
      await _channel.invokeMethod('clear');
    } catch (_) {}
  }
}
