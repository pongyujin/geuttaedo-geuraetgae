import 'package:flutter/material.dart';
import '../models/life_record.dart';
import '../theme/app_theme.dart';
import 'screen_parts.dart';

/// 병원 기록의 '처방 약' 시트: 약 이름만 남기거나, 복용 관리를 켜서
/// 처방대로 첫 복용일 · 기간 · 시간을 정한다. 켜면 처방 기간에만 홈에 '오늘의 약'이 나온다.
/// 저장하면 [visit]을 바꾸고 true를 돌려준다.
Future<bool> showMedicineSheet(
  BuildContext context,
  HospitalVisit visit,
) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    builder: (_) => _MedicineSheet(visit: visit),
  );
  return saved == true;
}

/// "위장약 · 5일 · 하루 2번" (복용 관리를 켰을 때)
String medicineSummary(HospitalVisit v) => [
  v.medicine.isEmpty ? '약' : v.medicine,
  if (v.tracksMedicine) ...['${v.medDays}일', '하루 ${v.medTimes.length}번'],
].join(' · ');

class _MedicineSheet extends StatefulWidget {
  const _MedicineSheet({required this.visit});
  final HospitalVisit visit;
  @override
  State<_MedicineSheet> createState() => _MedicineSheetState();
}

class _MedicineSheetState extends State<_MedicineSheet> {
  late final name = TextEditingController(text: widget.visit.medicine);
  late bool track = widget.visit.medTrack;
  late DateTime start = _day(widget.visit.medStart ?? widget.visit.date);
  late int days = widget.visit.medDays ?? 5;
  late final Set<String> times = {...widget.visit.medTimes};

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
      helpText: '첫 복용일',
    );
    if (d != null && mounted) setState(() => start = d);
  }

  Future<void> _addTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: '먹일 시간',
    );
    if (t == null || !mounted) return;
    setState(
      () => times.add(
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
      ),
    );
  }

  void _save() {
    if (name.text.trim().isEmpty && !track) {
      widget.visit
        ..medicine = ''
        ..medTrack = false;
      Navigator.pop(context, true);
      return;
    }
    if (track && times.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('먹일 시간을 하나 이상 골라 주세요.')));
      return;
    }
    widget.visit
      ..medicine = name.text.trim()
      ..medTrack = track
      ..medStart = track ? start : null
      ..medDays = track ? days : null
      ..medTimes = track ? ([...times]..sort()) : [];
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final custom = times.where((t) => !medPresets.containsKey(t)).toList()
      ..sort();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sheetHandle(),
              gap(12),
              Text('처방 약', style: AppType.h4),
              gap(14),
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: '약 이름',
                  hintText: '예: 위장약',
                ),
              ),
              gap(14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('복용 관리', style: AppType.h5),
                        gap(2),
                        hint('처방 기간에만 홈에 오늘의 약이 나오고, 가족이 먹이면 함께 보여요'),
                      ],
                    ),
                  ),
                  Switch(
                    value: track,
                    onChanged: (v) => setState(() => track = v),
                  ),
                ],
              ),
              if (track) ...[
                gap(16),
                Row(
                  children: [
                    Expanded(
                      child: pickerBox(
                        '첫 복용일',
                        '${start.month}월 ${start.day}일 (${_weekdays[start.weekday - 1]})',
                        _pickStart,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _daysBox()),
                  ],
                ),
                gap(16),
                fieldLabel('먹일 시간', note: '처방대로 여러 개'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in medPresets.entries)
                      choiceChip(
                        '${e.value} ${e.key}',
                        selected: times.contains(e.key),
                        onTap: () => setState(
                          () => times.contains(e.key)
                              ? times.remove(e.key)
                              : times.add(e.key),
                        ),
                      ),
                    for (final t in custom)
                      choiceChip(
                        '${slotLabel(t)}  ×',
                        selected: true,
                        onTap: () => setState(() => times.remove(t)),
                      ),
                    choiceChip('+ 시간', selected: false, onTap: _addTime),
                  ],
                ),
              ],
              gap(20),
              ActionButton('저장하기', height: 50, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }

  /// 며칠 동안: − 5일 +
  Widget _daysBox() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('기간', style: AppType.body3.copyWith(color: AppColors.textSecondary)),
      gap(6),
      Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.fill,
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: '하루 줄이기',
              onPressed: days > 1 ? () => setState(() => days--) : null,
              icon: const Icon(Icons.remove_rounded, size: 20),
            ),
            Expanded(
              child: Text(
                '$days일',
                textAlign: TextAlign.center,
                style: AppType.h6,
              ),
            ),
            IconButton(
              tooltip: '하루 늘리기',
              onPressed: days < 365 ? () => setState(() => days++) : null,
              icon: const Icon(Icons.add_rounded, size: 20),
            ),
          ],
        ),
      ),
    ],
  );
}
