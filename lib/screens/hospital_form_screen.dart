import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../components/app_icons.dart';
import '../components/medicine_sheet.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import 'photos_screen.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 3 병원 · 약 기록 (design/prototype/Hospital.dc.html)
/// 날짜 · 병원 이름 · 방문 이유 · 받은 검사(여러 개) · 진단 메모 · 금액.
/// 다음 방문일과 처방 약은 접어 둔다. 다음 방문일은 홈의 일정에, 금액은 지출에 자동으로 들어간다.
class HospitalFormScreen extends StatefulWidget {
  const HospitalFormScreen({super.key, this.visit});
  final HospitalVisit? visit; // 있으면 수정
  @override
  State<HospitalFormScreen> createState() => _HospitalFormScreenState();
}

class _HospitalFormScreenState extends State<HospitalFormScreen> {
  HospitalVisit? _draft;
  HospitalVisit get draft => _draft!;
  late final clinic = TextEditingController();
  late final memo = TextEditingController();
  late final cost = TextEditingController();
  bool more = false, busy = false, confirmDelete = false;
  bool get editing => widget.visit != null;
  final Set<String> prevented = {}; // 이번 방문에서 한 예방 일정 (접종 · 예방)
  bool _preselected = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_draft != null) return;
    _draft = widget.visit?.copy() ?? DemoScope.of(context).visitDraft();
    clinic.text = draft.clinic;
    memo.text = draft.memo;
    cost.text = draft.cost > 0 ? won(draft.cost) : '';
    more =
        draft.nextVisit != null ||
        draft.medicine.isNotEmpty ||
        draft.photos.isNotEmpty;
    _initial = _state;
  }

  late final String _initial;
  String get _state => jsonEncode([
    draft.toJson(),
    prevented.toList(),
    clinic.text.trim(),
    memo.text.trim(),
    cost.text,
  ]);

  /// '접종 · 예방'을 처음 고르면, 방문일 앞뒤 2주 안의 예방 일정을 미리 체크해 둔다
  void _pickReason(String r) {
    setState(() {
      draft.reason = draft.reason == r ? '' : r;
      if (draft.reason == '접종 · 예방' && !_preselected && !editing) {
        _preselected = true;
        for (final p in DemoScope.of(context).preventions) {
          if (!p.done && p.next.difference(draft.date).inDays.abs() <= 14) {
            prevented.add(p.id);
          }
        }
      }
    });
  }

  Future<void> _editPhotos() async {
    final result = await Navigator.pushNamed(
      context,
      '/photos',
      arguments: PhotosArgs(photos: draft.photos),
    );
    if (result is List<Attachment> && mounted) {
      setState(() => draft.photos = result);
    }
  }

  @override
  void dispose() {
    clinic.dispose();
    memo.dispose();
    cost.dispose();
    super.dispose();
  }

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
  static String _day(DateTime d) =>
      '${d.month}월 ${d.day}일 (${_weekdays[d.weekday - 1]})';

  Future<void> _pickDate() async {
    final d = await pickPastDate(context, draft.date);
    if (d == null || !mounted) return;
    setState(
      () => draft.date = notFuture(
        context,
        DateTime(d.year, d.month, d.day, draft.date.hour, draft.date.minute),
      ),
    );
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(draft.date),
    );
    if (t == null || !mounted) return;
    setState(
      () => draft.date = notFuture(
        context,
        DateTime(
          draft.date.year,
          draft.date.month,
          draft.date.day,
          t.hour,
          t.minute,
        ),
      ),
    );
  }

  Future<void> _pickNext() async {
    final base = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: draft.nextVisit ?? base.add(const Duration(days: 14)),
      firstDate: DateTime(base.year, base.month, base.day),
      lastDate: DateTime(base.year + 3),
      helpText: '다음 방문일',
    );
    if (d != null && mounted) setState(() => draft.nextVisit = d);
  }

  Future<void> _editMedicine() async {
    if (await showMedicineSheet(context, draft) && mounted) setState(() {});
  }

  Future<void> _save() async {
    if (busy) return;
    draft
      ..clinic = clinic.text.trim()
      ..memo = memo.text.trim()
      ..cost = int.tryParse(cost.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (draft.isBlank) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('병원 이름이나 방문 이유 중 하나는 남겨 주세요.')),
      );
      return;
    }
    setState(() => busy = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final store = DemoScope.of(context);
    await store.saveVisit(
      draft,
      prevented: draft.reason == '접종 · 예방'
          ? store.preventions.where((p) => prevented.contains(p.id)).toList()
          : const [],
    );
    if (!mounted) return;
    if (store.lastWarning != null) {
      messenger.showSnackBar(SnackBar(content: Text(store.lastWarning!)));
    }
    editing ? nav.pop() : nav.popUntil((r) => r.isFirst);
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    try {
      await DemoScope.of(context).deleteVisit(draft.id);
      if (mounted) nav.pop();
    } catch (e) {
      if (mounted) showSaveError(context, e);
    }
  }

  Widget _pickerBox(String label, String value, VoidCallback onTap) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        smallLabel(label),
        Semantics(
          button: true,
          child: Material(
            color: AppColors.fill,
            borderRadius: BorderRadius.circular(AppRadius.input),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.input),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value,
                        style: AppType.body2.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    AppIcon(
                      AppIcons.chevronDown,
                      color: AppColors.textSecondary,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// "복용 기록 10회 중 9회" — 기록하지 않은 것을 안 먹인 것으로 보지 않는다
  Widget _doseNote() {
    final c = DemoScope.of(context).doseCount(draft);
    final end = draft.medEnd!;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: hint(
        c.due == 0
            ? '아직 먹일 시간이 지나지 않았어요'
            : '${draft.medStart!.month}월 ${draft.medStart!.day}일 ~ ${end.month}월 ${end.day}일 · '
                  '${c.due}회 중 ${c.recorded}회 복용 기록'
                  '${c.extra > 0 ? ' · 중복 기록 ${c.extra}건' : ''}',
      ),
    );
  }

  Widget _extraRow(String label, String? value, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F1F2))),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppType.body2)),
          Text(
            value ?? '+ 추가',
            style: AppType.h6.copyWith(
              fontWeight: value == null ? FontWeight.w700 : FontWeight.w500,
              color: value == null ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          AppIcon(
            AppIcons.chevronRight,
            color: const Color(0xFFA4A5A6),
            size: 16,
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => DiscardGuard(
    listenable: Listenable.merge([clinic, memo, cost]),
    dirty: () => _state != _initial,
    child: _page(context),
  );

  Widget _page(BuildContext context) => AppPage(
    title: '병원 · 약 기록',
    padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
    gap: 26,
    footer: ActionButton(
      busy
          ? '저장 중…'
          : editing
          ? '수정한 내용 저장'
          : '저장하기',
      onPressed: busy ? null : _save,
    ),
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _pickerBox('방문 날짜', _day(draft.date), _pickDate),
          const SizedBox(width: 10),
          _pickerBox('시간', recordTime(draft.date), _pickTime),
        ],
      ),
      TextField(
        controller: clinic,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(
          labelText: '병원 이름',
          hintText: '예: OO동물병원',
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('왜 갔나요?', style: AppType.h5),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in HospitalVisit.reasons)
                choiceChip(
                  r,
                  selected: draft.reason == r,
                  onTap: () => _pickReason(r),
                ),
            ],
          ),
          if (draft.reason == '접종 · 예방' &&
              DemoScope.of(context).preventions.any((p) => !p.done)) ...[
            const SizedBox(height: 16),
            questionLabel('어떤 예방이었나요?', note: '예방 일정에 함께 체크돼요'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in DemoScope.of(
                  context,
                ).preventions.where((p) => !p.done))
                  choiceChip(
                    p.name,
                    check: true,
                    selected: prevented.contains(p.id),
                    onTap: () => setState(
                      () => prevented.contains(p.id)
                          ? prevented.remove(p.id)
                          : prevented.add(p.id),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: '받은 검사 ',
              children: [
                TextSpan(
                  text: '· 여러 개 가능',
                  style: AppType.body3.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            style: AppType.h5,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in HospitalVisit.testKinds)
                choiceChip(
                  t,
                  check: true,
                  selected: draft.tests.contains(t),
                  onTap: () => setState(
                    () => draft.tests.contains(t)
                        ? draft.tests.remove(t)
                        : draft.tests.add(t),
                  ),
                ),
            ],
          ),
        ],
      ),
      Column(
        children: [
          TextField(
            controller: memo,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: '진단 · 처방 메모',
              alignLabelWithHint: true,
              hintText: '들은 내용을 짧게 적어요',
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: cost,
            keyboardType: TextInputType.number,
            inputFormatters: [_WonFormatter()],
            style: AppType.h5,
            decoration: InputDecoration(
              labelText: '금액 · 지출에 자동 합산',
              hintText: '0',
              suffixText: '원',
              suffixStyle: AppType.body2.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
      if (!more)
        Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            button: true,
            child: Material(
              color: AppColors.primary50,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => setState(() => more = true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppIcon(
                        AppIcons.plus,
                        color: AppColors.primary,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '결과지 · 다음 방문일 · 약',
                        style: AppType.h6.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        )
      else
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('더 남기기', style: AppType.h5)),
                textLink(
                  '접기',
                  () => setState(() => more = false),
                  color: AppColors.textSecondary,
                ),
              ],
            ),
            _extraRow(
              '결과지 · 영수증 사진',
              draft.photos.isEmpty ? null : '${draft.photos.length}장',
              _editPhotos,
            ),
            _extraRow(
              '다음 방문일',
              draft.nextVisit == null ? null : _day(draft.nextVisit!),
              _pickNext,
            ),
            _extraRow(
              '처방 약',
              draft.medicine.isEmpty && !draft.tracksMedicine
                  ? null
                  : medicineSummary(draft),
              _editMedicine,
            ),
            if (editing && draft.tracksMedicine) _doseNote(),
            if (draft.nextVisit != null)
              Align(
                alignment: Alignment.centerLeft,
                child: textLink(
                  '다음 방문일 지우기',
                  () => setState(() => draft.nextVisit = null),
                  color: AppColors.textSecondary,
                  size: 13,
                ),
              ),
          ],
        ),
      if (editing)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ActionButton(
              '이 기록 삭제',
              secondary: true,
              danger: true,
              height: 52,
              onPressed: () => setState(() => confirmDelete = !confirmDelete),
            ),
            if (confirmDelete) ...[
              gap(12),
              SurfaceCard(
                radius: AppRadius.card,
                borderColor: AppColors.error,
                borderWidth: 1.5,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '이 병원 기록을 삭제할까요?',
                      style: AppType.body2.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    hint('일정과 지출에서도 함께 빠져요'),
                    gap(12),
                    Row(
                      children: [
                        Expanded(
                          child: ActionButton(
                            '취소',
                            secondary: true,
                            height: 46,
                            onPressed: () =>
                                setState(() => confirmDelete = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ActionButton(
                            '삭제',
                            danger: true,
                            height: 46,
                            onPressed: _delete,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
    ],
  );
}

/// 숫자만 받아 "45,000" 모양으로 바꾼다
class _WonFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = won(
      int.parse(digits.length > 9 ? digits.substring(0, 9) : digits),
    );
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
