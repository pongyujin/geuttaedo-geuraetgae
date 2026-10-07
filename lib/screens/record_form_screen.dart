import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../components/screen_parts.dart';

/// 02_RECORD. 초안만 수정하며 저장 전까지 기존 기록은 건드리지 않습니다.
class RecordFormScreen extends StatefulWidget {
  const RecordFormScreen({
    super.key,
    required this.draft,
    this.editing = false,
  });
  final HealthRecord draft;
  final bool editing;
  @override
  State<RecordFormScreen> createState() => _RecordFormScreenState();
}

class _RecordFormScreenState extends State<RecordFormScreen> {
  late final record = widget.draft.copy();
  late final food = TextEditingController(text: record.food);
  late final memo = TextEditingController(text: record.memo);
  @override
  void dispose() {
    food.dispose();
    memo.dispose();
    super.dispose();
  }

  Future<void> choosePhoto() async {
    final selected = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('사진 추가', style: AppTheme.text(18, weight: FontWeight.w700)),
              gap(12),
              const Text('현재는 UI 시연 단계예요. 카메라나 앨범에 접근하지 않고 예시 사진 영역을 표시해요.'),
              gap(20),
              ActionButton(
                '예시 사진 사용',
                onPressed: () => Navigator.pop(sheet, true),
              ),
              TextButton(
                onPressed: () => Navigator.pop(sheet, false),
                child: const Text('취소'),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected == true) setState(() => record.hasPhoto = true);
  }

  Future<void> chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: record.date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(record.date),
    );
    if (!mounted || time == null) return;
    setState(
      () => record.date = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  void next() {
    record.food = food.text.trim();
    record.memo = memo.text.trim();
    if (record.kind == '메모' && record.memo.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('메모를 입력해 주세요.')));
      return;
    }
    if (widget.editing || record.kind == '메모') {
      DemoScope.of(context).save(record);
      if (widget.editing) {
        Navigator.pop(context);
      } else {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/history',
          (route) => route.isFirst,
        );
      }
    } else {
      if (!record.hasPhoto) {
        showDemoInfo(context, '사진 영역을 눌러 예시 사진을 먼저 선택해 주세요.');
        return;
      }
      Navigator.pushNamed(context, '/analysis', arguments: record.copy());
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: widget.editing ? '기록 수정하기' : '${record.kind} 기록하기',
    trailing: hint(record.kind == '메모' || widget.editing ? '' : '1 / 2'),
    children: [
      if (record.kind != '메모') ...[
        sectionLabel('사진', note: '필수'),
        SurfaceCard(
          padding: const EdgeInsets.all(16),
          onTap: choosePhoto,
          child: record.hasPhoto
              ? const PhotoPlaceholder(
                  height: 156,
                  label: '예시 구토 사진\n탭하여 사진 변경',
                )
              : Container(
                  height: 156,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F2ED),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.add, size: 34, color: AppColors.sage),
                      gap(8),
                      Text('사진을 추가해 주세요', style: AppTheme.text(13)),
                      gap(8),
                      hint('촬영하기 · 앨범에서 선택'),
                    ],
                  ),
                ),
        ),
        gap(28),
      ],
      sectionLabel('발생 일시'),
      SurfaceCard(
        onTap: chooseDate,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${recordDate(record.date)}  ${recordTime(record.date)}',
                style: AppTheme.text(12),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.muted),
          ],
        ),
      ),
      gap(26),
      if (record.kind != '메모') ...[
        sectionLabel('식사 상태'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['공복', '식사 전', '식사 후', '모름']
              .map(
                (meal) => ChoiceChip(
                  label: Text(
                    meal,
                    style: AppTheme.text(
                      11,
                      color: record.meal == meal
                          ? Colors.white
                          : AppColors.muted,
                    ),
                  ),
                  selected: record.meal == meal,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => record.meal = meal),
                ),
              )
              .toList(),
        ),
        gap(24),
        sectionLabel('최근 먹은 음식 또는 사료'),
        TextField(
          controller: food,
          decoration: const InputDecoration(hintText: '예: 더텐 오븐베이크'),
        ),
        gap(24),
      ],
      sectionLabel('메모', note: record.kind == '메모' ? '필수' : '선택'),
      TextField(
        controller: memo,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(hintText: '평소와 달랐던 점을 적어 주세요.'),
      ),
      gap(24),
      ActionButton(
        widget.editing
            ? '수정한 내용 저장'
            : record.kind == '메모'
            ? '메모 저장하기'
            : 'AI로 사진 분석하기',
        onPressed: next,
      ),
      gap(12),
      hint('UI 시연용 · 입력 내용은 앱을 종료하면 초기화됩니다.'),
    ],
  );
}
