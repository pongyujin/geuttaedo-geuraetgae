import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../components/screen_parts.dart';
import '../components/record_calendar.dart';
import '../components/app_bottom_bar.dart';

/// 05_HISTORY. 종류 필터와 달력은 메모리 기록을 실제로 걸러 줍니다.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String filter = '전체';
  DateTime? month;
  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    month ??= DateTime(store.selectedDate.year, store.selectedDate.month);
    final all = store.records
        .where(
          (r) =>
              r.petId == store.selectedPetId &&
              (filter == '전체' || r.kind == filter),
        )
        .toList();
    final records = all
        .where((r) => sameDay(r.date, store.selectedDate))
        .toList();
    return AppPage(
      title: '건강 기록',
      showBack: false,
      trailing: TextButton(
        onPressed: () => Navigator.pushNamed(context, '/pet'),
        child: Text('${store.pet.name} ▼'),
      ),
      bottom: const AppBottomBar(selected: '기록'),
      children: [
        Wrap(
          spacing: 8,
          children: ['전체', '구토', '변', '소변']
              .map(
                (type) => ChoiceChip(
                  label: Text(
                    type,
                    style: AppTheme.text(
                      11,
                      color: filter == type ? Colors.white : AppColors.muted,
                    ),
                  ),
                  showCheckmark: false,
                  selected: filter == type,
                  onSelected: (_) => setState(() => filter = type),
                ),
              )
              .toList(),
        ),
        gap(20),
        RecordCalendar(
          month: month!,
          selected: store.selectedDate,
          records: all,
          onMonth: (delta) => setState(
            () => month = DateTime(month!.year, month!.month + delta),
          ),
          onSelect: (date) {
            setState(() => month = DateTime(date.year, date.month));
            store.selectDate(date);
          },
        ),
        gap(26),
        sectionLabel(
          '${store.selectedDate.month}월 ${store.selectedDate.day}일 기록',
        ),
        for (final r in records) ...[
          SurfaceCard(
            onTap: () =>
                Navigator.pushNamed(context, '/detail', arguments: r.id),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: r.kind == '메모' ? 34 : 64,
                  child: PhotoPlaceholder(
                    height: r.kind == '메모' ? 34 : 62,
                    label: r.kind == '메모' ? '메모' : 'PHOTO',
                    color: r.kind == '메모' ? AppColors.mint : AppColors.yellow,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.kind == '메모'
                            ? r.memo
                            : '${r.kind} · ${recordTime(r.date)}',
                        style: AppTheme.text(13, weight: FontWeight.w500),
                      ),
                      gap(8),
                      hint(
                        r.kind == '메모'
                            ? '사진 없이 작성한 기록'
                            : '거품 ${r.foam} · 고형물 ${r.solid}',
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.muted,
                  size: 18,
                ),
              ],
            ),
          ),
          gap(14),
        ],
        if (records.isEmpty)
          SurfaceCard(
            child: Column(
              children: [
                const Icon(Icons.event_note, color: AppColors.muted),
                gap(12),
                const Text('이 날짜에 남긴 기록이 없어요.'),
                gap(12),
                TextButton(
                  onPressed: () =>
                      Navigator.popUntil(context, (r) => r.isFirst),
                  child: const Text('새 기록 작성하기'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
