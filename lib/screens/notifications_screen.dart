import 'package:flutter/material.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';
import '../models/life_record.dart';
import '../services/notification_service.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 16 알림 (design/prototype/Notifications.dc.html)
/// 맨 위 '지켜보는 중' 카드(바로 답하기 → 오늘 컨디션) → 오늘 / 이번 주 / 이전 알림 → 알림 설정.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static String _time(DateTime at, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final days = today.difference(day).inDays;
    if (days == 0) {
      return NotifySettings.timeText(TimeOfDay.fromDateTime(at));
    }
    if (days == 1) return '어제';
    if (days < 7) {
      return '${const ['월', '화', '수', '목', '금', '토', '일'][at.weekday - 1]}요일';
    }
    return '${at.month}월 ${at.day}일';
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final notices = store.notices;
    final groups = <String, List<Notice>>{};
    for (final n in notices) {
      final days = today
          .difference(DateTime(n.at.year, n.at.month, n.at.day))
          .inDays;
      final label = days <= 0
          ? '오늘'
          : days < 7
          ? '이번 주'
          : '이전';
      groups.putIfAbsent(label, () => []).add(n);
    }
    final watching = store.watching;
    final hasUnread = notices.any((n) => !store.isRead(n));

    return AppPage(
      title: '알림',
      trailing: hasUnread
          ? headerAction(
              '모두 읽음',
              () => store.markRead(notices),
              color: AppColors.white,
              size: 13,
            )
          : null,
      gap: 22,
      children: [
        if (watching != null) _WatchCard(food: watching),
        if (notices.isEmpty && watching == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: hint('새 알림이 없어요', align: TextAlign.center),
          ),
        for (final e in groups.entries)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                e.key,
                style: AppType.body3.copyWith(
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              for (final n in e.value)
                _NoticeRow(
                  notice: n,
                  unread: !store.isRead(n),
                  time: _time(n.at, now),
                ),
            ],
          ),
        ValueListenableBuilder(
          valueListenable: NotificationService.settings,
          builder: (context, s, _) => Material(
            color: AppColors.fillSoft,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _showSettings(context, store),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '알림 설정',
                            style: AppType.body2.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.summary,
                            style: AppType.body3.copyWith(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppIcon(
                      AppIcons.chevronRight,
                      color: const Color(0xFFA4A5A6),
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 알림 설정 시트: 저녁 질문 / 예방 일정 알림, 각각 켜고 끄기와 시각
Future<void> _showSettings(BuildContext context, DemoStore store) {
  final s = NotificationService.settings.value;
  final draft = NotifySettings(
    evening: s.evening,
    eveningTime: s.eveningTime,
    prevention: s.prevention,
    preventionTime: s.preventionTime,
  );
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.white,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) {
        Widget row(
          String title,
          String note,
          bool on,
          ValueChanged<bool> onSwitch,
          TimeOfDay time,
          ValueChanged<TimeOfDay> onTime,
        ) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.body2.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      note,
                      style: AppType.body3.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (on)
                      textLink(NotifySettings.timeText(time), () async {
                        final t = await showTimePicker(
                          context: sheet,
                          initialTime: time,
                        );
                        if (t != null) setSheet(() => onTime(t));
                      }, bold: true),
                  ],
                ),
              ),
              Switch(value: on, onChanged: (v) => setSheet(() => onSwitch(v))),
            ],
          ),
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('알림 설정', style: AppType.h4),
                const SizedBox(height: 8),
                row(
                  '저녁 질문',
                  '사료를 바꾸거나 새 간식을 먹고 3일 동안 컨디션을 물어봐요',
                  draft.evening,
                  (v) => draft.evening = v,
                  draft.eveningTime,
                  (t) => draft.eveningTime = t,
                ),
                row(
                  '예방 일정 알림',
                  '일정마다 정한 날(당일 · 하루 전 · 3일 전)에 알려 줘요',
                  draft.prevention,
                  (v) => draft.prevention = v,
                  draft.preventionTime,
                  (t) => draft.preventionTime = t,
                ),
                const SizedBox(height: 12),
                ActionButton(
                  '저장하기',
                  height: 50,
                  onPressed: () {
                    NotificationService.saveSettings(draft, store);
                    Navigator.pop(sheet);
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// '지켜보는 중' 카드: 며칠째인지 3칸 막대 + 오늘 컨디션 바로 답하기
class _WatchCard extends StatelessWidget {
  const _WatchCard({required this.food});
  final FoodLog food;

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final day = DemoStore.watchDay(food).clamp(1, FoodLog.watchDays);
    final mood = store.todayMood;
    final what = food.type == FoodLog.feed
        ? '사료를 바꾼 지'
        : food.type == FoodLog.snackType
        ? '새 간식을 먹은 지'
        : '먹은 지';
    final label = food.type == FoodLog.feed
        ? '지켜보는 중 · ${food.toFood}'
        : food.type == FoodLog.snackType
        ? '지켜보는 중 · ${food.snack}'
        : '지켜보는 중';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppType.body3.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFE0571A),
                  ),
                ),
              ),
              Semantics(
                label: '${FoodLog.watchDays}일 중 $day일째',
                child: Row(
                  children: [
                    for (var i = 0; i < FoodLog.watchDays; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Container(
                        width: 18,
                        height: 5,
                        decoration: BoxDecoration(
                          color: i < day
                              ? AppColors.primary
                              : AppColors.primary200,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$what $day일째예요. 오늘 ${store.pet.name} 어땠나요?',
            style: AppType.body1.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (mood == null)
            Row(
              children: [
                for (final m in Mood.values) ...[
                  if (m != Mood.values.first) const SizedBox(width: 8),
                  Expanded(
                    child: Material(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => store.setMood(m),
                        child: SizedBox(
                          height: 44,
                          child: Center(
                            child: Text(
                              m.label,
                              style: AppType.body2.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            )
          else
            Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                  child: AppIcon(
                    AppIcons.check,
                    color: AppColors.white,
                    size: 12,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    day < FoodLog.watchDays
                        ? "'${mood.label}'으로 남겼어요 · 내일 저녁에 한 번 더 물어볼게요"
                        : "'${mood.label}'으로 남겼어요 · 오늘로 지켜보기가 끝나요",
                    style: AppType.body3.copyWith(
                      fontSize: 14,
                      color: const Color(0xFF3A3D42),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    required this.notice,
    required this.unread,
    required this.time,
  });
  final Notice notice;
  final bool unread;
  final String time;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () {
      DemoScope.of(context).markRead([notice]);
      if (notice.route != null) {
        Navigator.pushNamed(
          context,
          notice.route!,
          arguments: notice.arguments,
        );
      }
    },
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F1F2))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: notice.tint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: AppIcon(notice.icon, color: notice.color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        notice.title,
                        style: AppType.body2.copyWith(
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      time,
                      style: AppType.body3.copyWith(
                        fontSize: 12,
                        color: const Color(0xFFA4A5A6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  notice.sub,
                  style: AppType.body3.copyWith(
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 7),
            decoration: BoxDecoration(
              color: unread ? AppColors.primary : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: unread ? Semantics(label: '안 읽음') : null,
          ),
        ],
      ),
    ),
  );
}
