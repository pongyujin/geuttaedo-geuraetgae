import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../theme/app_theme.dart';
import 'screen_parts.dart';

/// 월별 일수와 시작 요일을 계산하므로 달을 바꾸어도 날짜가 정확합니다.
class RecordCalendar extends StatelessWidget {
  const RecordCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.records,
    required this.onMonth,
    required this.onSelect,
  });
  final DateTime month, selected;
  final List<HealthRecord> records;
  final ValueChanged<int> onMonth;
  final ValueChanged<DateTime> onSelect;
  @override
  Widget build(BuildContext context) {
    final start = DateTime(month.year, month.month);
    final offset = start.weekday % 7;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final cells = ((offset + count) / 7).ceil() * 7;
    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: '이전 달',
                onPressed: () => onMonth(-1),
                icon: const Icon(Icons.chevron_left, size: 20),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${month.year}년 ${month.month}월',
                    style: AppTheme.text(16, weight: FontWeight.w600),
                  ),
                ),
              ),
              IconButton(
                tooltip: '다음 달',
                onPressed: () => onMonth(1),
                icon: const Icon(Icons.chevron_right, size: 20),
              ),
            ],
          ),
          Row(
            children: ['일', '월', '화', '수', '목', '금', '토']
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: AppTheme.text(10, color: AppColors.muted),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          gap(8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 40,
            ),
            itemBuilder: (context, i) {
              final date = DateTime(month.year, month.month, i - offset + 1);
              final active = sameDay(date, selected);
              final hasRecord = records.any((r) => sameDay(r.date, date));
              return Semantics(
                label: '${date.month}월 ${date.day}일',
                selected: active,
                button: true,
                child: InkWell(
                  onTap: () => onSelect(date),
                  borderRadius: BorderRadius.circular(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? AppColors.sage : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${date.day}',
                          style: AppTheme.text(
                            11,
                            color: active
                                ? Colors.white
                                : date.month == month.month
                                ? AppColors.ink
                                : AppColors.border,
                          ),
                        ),
                      ),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasRecord
                              ? AppColors.sage
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          gap(6),
          Text(
            '● 구토   ● 변   ● 소변',
            style: AppTheme.text(9, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
