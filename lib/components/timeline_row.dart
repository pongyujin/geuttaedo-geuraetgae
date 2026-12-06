import 'package:flutter/material.dart';
import '../models/life_record.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';

/// 기록 한 줄을 눌렀을 때: 건강 이상 · 메모는 상세, 병원 기록은 병원 기록 화면
void openEntry(BuildContext context, TimelineEntry e) {
  if (e.recordId != null) {
    Navigator.pushNamed(context, '/detail', arguments: e.recordId);
  } else if (e.visit != null) {
    Navigator.pushNamed(context, '/hospital', arguments: e.visit);
  } else if (e.food != null) {
    Navigator.pushNamed(context, '/food', arguments: e.food);
  } else if (e.daily != null) {
    Navigator.pushNamed(context, '/daily', arguments: e.daily);
  }
}

bool entryOpens(TimelineEntry e) =>
    e.recordId != null || e.visit != null || e.food != null || e.daily != null;

/// 기록 목록의 한 줄: 종류 아이콘 칸 + 제목 + 작은 설명 + 오른쪽 끝
class TimelineRow extends StatelessWidget {
  const TimelineRow({
    super.key,
    required this.entry,
    required this.subtitle,
    this.trailing,
    this.iconSize = 40,
    this.padding = const EdgeInsets.symmetric(vertical: 10),
  });
  final TimelineEntry entry;
  final String subtitle;
  final Widget? trailing;
  final double iconSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: entryOpens(entry) ? () => openEntry(context, entry) : null,
    child: Padding(
      padding: padding,
      child: Row(
        children: [
          KindIconBox(
            kind: entry.kind,
            icon: entry.icon,
            size: iconSize,
            iconSize: iconSize * 0.55,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body2.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  [
                    subtitle,
                    if (entry.by != null) '${entry.by} 기록',
                  ].where((x) => x.isNotEmpty).join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body3.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    ),
  );
}
