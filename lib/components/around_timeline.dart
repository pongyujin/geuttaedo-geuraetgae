import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import '../screens/similar_records_screen.dart' show dayOffsetLabel;
import '../theme/app_theme.dart';
import 'feature_parts.dart';
import 'screen_parts.dart';
import 'timeline_row.dart';

/// 기록 상세의 "앞뒤로 있었던 일": 이 기록을 가운데 두고 앞뒤 [days]일의 기록을 시간 순서로 잇는다.
/// 원인을 판단하지 않고 순서만 보여준다. 많으면 이 기록에 가까운 것부터 [folded]개만 펼친다.
class AroundTimeline extends StatefulWidget {
  const AroundTimeline({
    super.key,
    required this.record,
    required this.events,
    this.days = 3,
    this.folded = 6,
  });
  final HealthRecord record;
  final List<TimelineEntry> events; // 이 기록은 빼고, 날짜순
  final int days, folded;

  @override
  State<AroundTimeline> createState() => _AroundTimelineState();
}

/// 사료를 바꾸거나 새 간식을 먹은 기록 (굵게 보여준다)
bool isFoodChange(TimelineEntry e) =>
    e.food != null && e.food!.type != FoodLog.other;

/// 이 기록에 가까운 것부터 [limit]개를 고르고, 다시 날짜순으로
List<TimelineEntry> nearestEvents(
  DateTime base,
  List<TimelineEntry> events,
  int limit,
) {
  if (events.length <= limit) return events;
  int dist(TimelineEntry e) => e.date.difference(base).inMinutes.abs();
  final picked = [...events]
    ..sort((a, b) {
      // 사료 변경은 늘 남긴다
      final fa = isFoodChange(a) ? 0 : 1, fb = isFoodChange(b) ? 0 : 1;
      return fa != fb ? fa - fb : dist(a).compareTo(dist(b));
    });
  return picked.take(limit).toList()..sort((a, b) => a.date.compareTo(b.date));
}

class _AroundTimelineState extends State<AroundTimeline> {
  bool all = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final shown = all
        ? widget.events
        : nearestEvents(r.date, widget.events, widget.folded);
    final hidden = widget.events.length - shown.length;
    // 이 기록을 날짜 자리에 끼운다 (null = 이 기록)
    final rows = <TimelineEntry?>[
      ...shown.where((e) => e.date.isBefore(r.date)),
      null,
      ...shown.where((e) => !e.date.isBefore(r.date)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sectionLabel(
          '앞뒤로 있었던 일',
          note: '${widget.days}일 전 ~ ${widget.days}일 뒤',
        ),
        if (widget.events.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: hint('이 기록 앞뒤 ${widget.days}일 동안 남긴 다른 기록이 없어요'),
          )
        else
          for (var i = 0; i < rows.length; i++)
            _row(context, rows[i], first: i == 0, last: i == rows.length - 1),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: morePill('$hidden개 더 보기', () => setState(() => all = true)),
          ),
        gap(8),
        hint('기록한 순서만 보여줘요. 원인을 뜻하지는 않아요.'),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    TimelineEntry? e, {
    required bool first,
    required bool last,
  }) {
    final r = widget.record;
    final self = e == null;
    final date = e?.date ?? r.date;
    final food = !self && isFoodChange(e);
    final color = self ? RecordKind.health.color : e.kind.color;
    final title = self ? '이 기록 · ${recordTitle(r)}' : e.title;
    final sub = self
        ? [
            if (r.isVomit && r.color != '미확인') colorShort(r.color),
            if (r.isVomit && r.foam == '있음') '거품',
          ].join(' · ')
        : [
            e.sub,
            if (e.by != null) '${e.by} 기록',
          ].where((x) => x.isNotEmpty).join(' · ');
    final body = Padding(
      padding: EdgeInsets.only(bottom: food ? 6 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppType.body2.copyWith(
              fontWeight: self || food ? FontWeight.w700 : FontWeight.w500,
              color: self ? const Color(0xFFE03A3A) : AppColors.textPrimary,
            ),
          ),
          if (sub.isNotEmpty)
            Text(
              sub,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.body3.copyWith(color: AppColors.textSecondary),
            ),
        ],
      ),
    );
    return InkWell(
      onTap: !self && entryOpens(e) ? () => openEntry(context, e) : null,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 58,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      self ? '이날' : dayOffsetLabel(r.date, date),
                      style: AppType.body3.copyWith(
                        fontWeight: FontWeight.w700,
                        color: self
                            ? const Color(0xFFE03A3A)
                            : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${date.month}.${date.day}',
                      style: AppType.body3.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  Container(
                    width: 2,
                    height: 7,
                    color: first ? Colors.transparent : AppColors.line,
                  ),
                  Container(
                    width: self ? 12 : 9,
                    height: self ? 12 : 9,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: self
                          ? Border.all(color: RecordKind.health.tint, width: 3)
                          : null,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 2,
                      color: last ? Colors.transparent : AppColors.line,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: food
                  ? Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                      decoration: BoxDecoration(
                        color: RecordKind.food.tint,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: body,
                    )
                  : body,
            ),
          ],
        ),
      ),
    );
  }
}
