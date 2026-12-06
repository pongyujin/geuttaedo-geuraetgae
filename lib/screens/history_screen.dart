import 'package:flutter/material.dart';
import '../components/app_bottom_bar.dart';
import '../components/app_icons.dart';
import '../components/notification_bell.dart';
import '../components/screen_parts.dart';
import '../components/timeline_row.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 7 기록 탭 (design/prototype/Records.dc.html)
/// 달력(종류별 점) → 종류 고르기 → 그 달 또는 그날의 기록 목록. 사진은 보여주지 않는다.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const kinds = <(String, RecordKind?)>[
    ('전체', null),
    ('건강 이상', RecordKind.health),
    ('병원·약', RecordKind.hospital),
    ('먹는 것', RecordKind.food),
    ('일상', RecordKind.daily),
    ('메모', RecordKind.memo),
  ];

  DateTime? month; // 보고 있는 달
  DateTime? day; // null이면 그 달 전체
  RecordKind? kind; // null이면 전체

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 처음에는 가장 최근 기록이 있는 달을 보여준다
    final base = DemoScope.of(context).selectedDate;
    month ??= DateTime(base.year, base.month);
  }

  void _moveMonth(int delta) => setState(() {
    month = DateTime(month!.year, month!.month + delta);
    day = null;
  });

  Widget _roundButton(String tooltip, String icon, VoidCallback onTap) =>
      Tooltip(
        message: tooltip,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: AppShadow.raised,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Center(child: AppIcon(icon, size: 18)),
            ),
          ),
        ),
      );

  Widget _calendar(List<TimelineEntry> entries) {
    final m = month!;
    final offset = DateTime(m.year, m.month).weekday % 7; // 일요일 시작
    final count = DateTime(m.year, m.month + 1, 0).day;
    final today = DateTime.now();
    final rows = ((offset + count) / 7).ceil();

    Widget cell(int index) {
      final d = index - offset + 1;
      if (d < 1 || d > count) {
        return const Expanded(child: SizedBox(height: 46));
      }
      final date = DateTime(m.year, m.month, d);
      final on = day != null && sameDay(day!, date);
      final isToday = sameDay(today, date);
      final future = date.isAfter(today);
      final dots = <RecordKind>{
        for (final e in entries)
          if (sameDay(e.date, date)) e.kind,
      }.take(3);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: '${m.month}월 $d일${dots.isEmpty ? '' : ', 기록 있음'}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => day = on ? null : date),
            child: SizedBox(
              height: 46,
              child: Column(
                children: [
                  const SizedBox(height: 2),
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on
                          ? AppColors.primary
                          : isToday
                          ? AppColors.primary50
                          : Colors.transparent,
                    ),
                    child: Text(
                      '$d',
                      textScaler: TextScaler.noScaling,
                      style: AppType.h6.copyWith(
                        fontWeight: on || isToday
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: on
                            ? Colors.white
                            : isToday
                            ? AppColors.primary
                            : future
                            ? const Color(0xFFA4A5A6)
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final k in dots)
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: k.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text('${m.month}월, ${m.year}', style: AppType.h2)),
            _roundButton('이전 달', AppIcons.back, () => _moveMonth(-1)),
            const SizedBox(width: 8),
            _roundButton('다음 달', AppIcons.forward, () => _moveMonth(1)),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final w in ['일', '월', '화', '수', '목', '금', '토'])
              Expanded(
                child: Center(
                  child: Text(
                    w,
                    textScaler: TextScaler.noScaling,
                    style: AppType.body3.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Row(children: [for (var c = 0; c < 7; c++) cell(r * 7 + c)]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final m = month!;
    final today = DateTime.now();
    final inMonth = store
        .timeline()
        .where(
          (e) =>
              e.date.year == m.year &&
              e.date.month == m.month &&
              (kind == null || e.kind == kind),
        )
        .toList();
    final list = day == null
        ? inMonth
        : inMonth.where((e) => sameDay(e.date, day!)).toList();
    // 날짜별로 묶기 (최근순)
    final groups = <DateTime, List<TimelineEntry>>{};
    for (final e in list) {
      groups
          .putIfAbsent(
            DateTime(e.date.year, e.date.month, e.date.day),
            () => [],
          )
          .add(e);
    }

    return AppPage(
      title: '전체 기록',
      showBack: false,
      trailing: const NotificationBell(),
      bottom: const AppBottomBar(selected: AppTab.records),
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 30),
      children: [
        _calendar(inMonth),
        gap(18),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final (label, k) in kinds) ...[
                if (label != '전체') const SizedBox(width: 6),
                choiceChip(
                  label,
                  selected: kind == k,
                  height: 36,
                  filled: true,
                  onTap: () => setState(() => kind = k),
                ),
              ],
            ],
          ),
        ),
        gap(22),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  day == null
                      ? '${m.month}월 기록'
                      : '${day!.month}월 ${day!.day}일',
                  style: AppType.h4,
                ),
              ),
              if (day != null)
                textLink('이번 달 전체', () => setState(() => day = null)),
            ],
          ),
        ),
        // 고른 날의 컨디션: 지난 날도 남기거나 고칠 수 있다
        if (day != null &&
            !day!.isAfter(today) &&
            (kind == null || kind == RecordKind.daily)) ...[
          gap(6),
          Row(
            children: [
              Text(
                '컨디션',
                style: AppType.h6.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(width: 12),
              for (final mood in Mood.values) ...[
                if (mood != Mood.values.first) const SizedBox(width: 6),
                Expanded(
                  child: choiceChip(
                    mood.label,
                    selected: store.moodOf(store.selectedPetId, day!) == mood,
                    expand: true,
                    height: 44,
                    onTap: () => store.setMood(mood, on: day),
                  ),
                ),
              ],
            ],
          ),
          gap(6),
        ],
        for (final g in groups.entries) ...[
          gap(8),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              sameDay(g.key, today)
                  ? '오늘 · ${g.key.month}월 ${g.key.day}일'
                  : '${g.key.month}월 ${g.key.day}일',
              style: AppType.body3.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          for (final e in g.value)
            TimelineRow(
              entry: e,
              subtitle: [
                e.kind.label,
                if (e.hasTime) recordTime(e.date),
                if (e.sub.isNotEmpty) e.sub,
              ].join(' · '),
              trailing: entryOpens(e)
                  ? AppIcon(
                      AppIcons.chevronRight,
                      color: const Color(0xFFA4A5A6),
                      size: 16,
                    )
                  : null,
            ),
        ],
        if (groups.isEmpty)
          EmptyState(
            day != null
                ? '이 날에 남긴 기록이 없어요'
                : store.timeline().isEmpty
                ? '아직 남긴 기록이 없어요.\n가운데 + 로 첫 기록을 남겨 보세요.'
                : '이 달에 남긴 기록이 없어요',
          ),
      ],
    );
  }
}
