import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/life_record.dart';
import '../state/demo_store.dart';
import 'korean.dart';

/// 알림 설정: 저녁 질문(지켜보기 중), 예방 일정 미리 알림
class NotifySettings {
  NotifySettings({
    this.evening = true,
    this.eveningTime = const TimeOfDay(hour: 20, minute: 0),
    this.prevention = true,
    this.preventionTime = const TimeOfDay(hour: 9, minute: 0),
  });
  bool evening, prevention;
  TimeOfDay eveningTime, preventionTime;

  static String timeText(TimeOfDay t) {
    final pm = t.hour >= 12;
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '${pm ? '오후' : '오전'} $h:${t.minute.toString().padLeft(2, '0')}';
  }

  String get summary => [
    evening ? '저녁 질문 ${timeText(eveningTime)}' : '저녁 질문 끔',
    prevention ? '예방 일정 ${timeText(preventionTime)}' : '예방 일정 알림 끔',
  ].join(' · ');
}

/// 휴대폰 로컬 알림 (flutter_local_notifications).
/// 기록이 바뀔 때마다 앞으로의 알림을 모두 지우고 다시 잡는다.
/// 테스트와 웹에서는 아무것도 하지 않는다 (init을 부르지 않으면 꺼진 상태).
abstract final class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static final settings = ValueNotifier(NotifySettings());
  static Timer? _debounce;
  static String _lastPlan = '';

  /// 알림을 눌렀을 때 (앱에서 알림 화면을 연다)
  static VoidCallback? onOpen;

  static Future<void> init() async {
    await _loadSettings();
    if (kIsWeb) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (_) => onOpen?.call(),
      );
      _ready = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        // 첫 화면이 그려진 뒤에 연다
        Future.delayed(const Duration(milliseconds: 600), () => onOpen?.call());
      }
    } catch (_) {
      _ready = false;
    }
  }

  static Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      TimeOfDay? time(String key) {
        final v = prefs.getInt(key);
        return v == null ? null : TimeOfDay(hour: v ~/ 60, minute: v % 60);
      }

      settings.value = NotifySettings(
        evening: prefs.getBool('notify_evening') ?? true,
        eveningTime:
            time('notify_evening_time') ?? const TimeOfDay(hour: 20, minute: 0),
        prevention: prefs.getBool('notify_prevention') ?? true,
        preventionTime:
            time('notify_prevention_time') ??
            const TimeOfDay(hour: 9, minute: 0),
      );
    } catch (_) {}
  }

  static Future<void> saveSettings(NotifySettings s, DemoStore store) async {
    settings.value = NotifySettings(
      evening: s.evening,
      eveningTime: s.eveningTime,
      prevention: s.prevention,
      preventionTime: s.preventionTime,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('notify_evening', s.evening);
      await prefs.setInt(
        'notify_evening_time',
        s.eveningTime.hour * 60 + s.eveningTime.minute,
      );
      await prefs.setBool('notify_prevention', s.prevention);
      await prefs.setInt(
        'notify_prevention_time',
        s.preventionTime.hour * 60 + s.preventionTime.minute,
      );
    } catch (_) {}
    schedule(store);
  }

  /// 기록이 바뀌면 불린다. 잠깐 모았다가 한 번에 다시 잡는다.
  static void schedule(DemoStore store) {
    if (!_ready) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () => _apply(store));
  }

  /// 앞으로 울릴 알림 목록
  static List<({DateTime at, String title, String body})> plan(
    DemoStore store,
    NotifySettings s, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    DateTime at(DateTime day, TimeOfDay t) =>
        DateTime(day.year, day.month, day.day, t.hour, t.minute);
    final out = <({DateTime at, String title, String body})>[];

    // 지켜보기 중이면 저녁마다: 사료 바꾼 날부터 3일 동안
    if (s.evening) {
      for (final pet in store.pets) {
        final watched =
            store.foods
                .where((f) => f.petId == pet.id && f.watch)
                .where((f) => f.type != FoodLog.other)
                .toList()
              ..sort((a, b) => b.date.compareTo(a.date));
        final f = watched.firstOrNull;
        if (f == null) continue;
        final what = f.type == FoodLog.feed
            ? '${ro(f.toFood)} 사료를 바꾼 지'
            : '${josa(f.snack, '을', '를')} 처음 먹은 지';
        for (var i = 0; i < FoodLog.watchDays; i++) {
          final day = DateTime(f.date.year, f.date.month, f.date.day + i);
          final when = at(day, s.eveningTime);
          if (!when.isAfter(current)) continue;
          if (sameDayKey(day, current) && store.moodOf(pet.id, day) != null) {
            continue; // 오늘 이미 답함
          }
          out.add((
            at: when,
            title: '오늘 ${pet.name} 어땠나요?',
            body: '$what ${i + 1}일째예요. 눌러서 컨디션을 남겨 주세요.',
          ));
        }
      }
    }

    // 예방 일정: 정한 날만큼 미리 (당일 / 하루 전 / 3일 전)
    if (s.prevention) {
      for (final p in store.allPreventions) {
        if (p.done) continue;
        final pet = store.pets.where((x) => x.id == p.petId).firstOrNull;
        final days = p.remindDays;
        final when = at(
          p.next.subtract(Duration(days: days)),
          s.preventionTime,
        );
        if (!when.isAfter(current)) continue;
        out.add((
          at: when,
          title: days == 0 ? '오늘은 ${p.name} 날이에요' : '${p.name} D-$days',
          body:
              '${pet == null ? '' : '${pet.name} · '}${p.next.month}월 ${p.next.day}일에 ${p.verb}',
        ));
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    // iOS는 앱마다 64개까지 잡을 수 있다
    return out.take(60).toList();
  }

  static bool sameDayKey(DateTime a, DateTime b) => dayKey(a) == dayKey(b);

  static Future<void> _apply(DemoStore store) async {
    final items = plan(store, settings.value);
    final key = items.map((e) => '${e.at}|${e.title}|${e.body}').join('\n');
    if (key == _lastPlan) return;
    try {
      if (items.isNotEmpty) await _askPermission();
      await _plugin.cancelAll();
      const details = NotificationDetails(
        iOS: DarwinNotificationDetails(),
        android: AndroidNotificationDetails(
          'reminders',
          '기록 알림',
          channelDescription: '지켜보기 저녁 질문, 예방 일정 미리 알림',
        ),
      );
      var id = 0;
      for (final e in items) {
        await _plugin.zonedSchedule(
          id: id++,
          // 기기 시간대로 정한 시각을 그대로 한 순간(UTC)으로 넘긴다
          scheduledDate: tz.TZDateTime.from(e.at.toUtc(), tz.UTC),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: e.title,
          body: e.body,
        );
      }
      _lastPlan = key;
    } catch (_) {}
  }

  static bool _asked = false;
  static Future<void> _askPermission() async {
    if (_asked) return;
    _asked = true;
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: false, sound: true);
  }
}
