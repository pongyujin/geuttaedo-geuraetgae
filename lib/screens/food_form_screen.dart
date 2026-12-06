import 'dart:convert';
import 'package:flutter/material.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import 'photos_screen.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 2-1 먹는 것 기록 (design/prototype/FoodForm.dc.html)
/// 사료 바꿈 / 새 간식 / 기타. '3일 동안 지켜보기'를 켜면 홈에서 컨디션을 묻고,
/// 그 뒤 탈이 나면 이 기록을 '그 무렵 있었던 일'로 이어서 보여준다.
class FoodFormScreen extends StatefulWidget {
  const FoodFormScreen({super.key, this.log});
  final FoodLog? log; // 있으면 수정
  @override
  State<FoodFormScreen> createState() => _FoodFormScreenState();
}

class _FoodFormScreenState extends State<FoodFormScreen> {
  FoodLog? _draft;
  FoodLog get draft => _draft!;
  final from = TextEditingController();
  final to = TextEditingController();
  final snack = TextEditingController();
  final what = TextEditingController();
  final memo = TextEditingController();
  final cost = TextEditingController();
  bool more = false, busy = false, confirmDelete = false;
  bool get editing => widget.log != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_draft != null) return;
    _draft = widget.log?.copy() ?? DemoScope.of(context).foodDraft();
    from.text = draft.fromFood;
    to.text = draft.toFood;
    snack.text = draft.snack;
    what.text = draft.what;
    memo.text = draft.memo;
    cost.text = draft.cost > 0 ? won(draft.cost) : '';
    more = draft.cost > 0 || draft.photos.isNotEmpty;
    _initial = _state;
  }

  late final String _initial;
  String get _state => jsonEncode([
    draft.toJson(),
    for (final c in [from, to, snack, what, memo, cost]) c.text.trim(),
  ]);

  Future<void> _editPhotos() async {
    final result = await Navigator.pushNamed(
      context,
      '/photos',
      arguments: PhotosArgs(
        photos: draft.photos,
        title: '사진',
        kinds: const ['사진', '영수증', '기타'],
        accent: RecordKind.food,
        note: '사료 봉지, 성분표, 간식 사진을 남겨 두면 나중에 비교하기 좋아요. 사진은 기록 안에 접힌 채로 저장돼요.',
      ),
    );
    if (result is List<Attachment> && mounted) {
      setState(() => draft.photos = result);
    }
  }

  @override
  void dispose() {
    for (final c in [from, to, snack, what, memo, cost]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await pickDateTime(context, draft.date);
    if (d != null && mounted) setState(() => draft.date = d);
  }

  Future<void> _save() async {
    if (busy) return;
    draft
      ..fromFood = from.text.trim()
      ..toFood = to.text.trim()
      ..snack = snack.text.trim()
      ..what = what.text.trim()
      ..memo = memo.text.trim()
      ..cost = CostField.read(cost);
    final missing = switch (draft.type) {
      FoodLog.feed => draft.toFood.isEmpty ? '새 사료 이름을 적어 주세요.' : null,
      FoodLog.snackType => draft.snack.isEmpty ? '간식 이름을 적어 주세요.' : null,
      _ => draft.what.isEmpty ? '무엇을 먹었는지 적어 주세요.' : null,
    };
    final messenger = ScaffoldMessenger.of(context);
    if (missing != null) {
      messenger.showSnackBar(SnackBar(content: Text(missing)));
      return;
    }
    setState(() => busy = true);
    final nav = Navigator.of(context);
    final store = DemoScope.of(context);
    await store.saveFood(draft);
    if (!mounted) return;
    if (store.lastWarning != null) {
      messenger.showSnackBar(SnackBar(content: Text(store.lastWarning!)));
    }
    editing ? nav.pop() : nav.popUntil((r) => r.isFirst);
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    try {
      await DemoScope.of(context).deleteFood(draft.id);
      if (mounted) nav.pop();
    } catch (e) {
      if (mounted) showSaveError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => DiscardGuard(
    listenable: Listenable.merge([from, to, snack, what, memo, cost]),
    dirty: () => _state != _initial,
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final today = sameDay(draft.date, DateTime.now());
    return AppPage(
      title: '먹는 것 기록',
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
      gap: 24,
      footer: ActionButton(
        busy
            ? '저장 중…'
            : editing
            ? '수정한 내용 저장'
            : '저장하기',
        onPressed: busy ? null : _save,
      ),
      children: [
        SegmentedBar(
          label: '무엇을 기록할까요',
          options: FoodLog.typeLabels,
          selected: FoodLog.types.indexOf(draft.type),
          onChanged: (i) => setState(() => draft.type = FoodLog.types[i]),
        ),
        pickerBox(
          '날짜',
          '${dayLabel(draft.date)} · ${today ? '오늘' : recordTime(draft.date)}',
          _pickDate,
        ),
        if (draft.type == FoodLog.feed) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: from,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: '원래 사료',
                    hintText: '예: 사료 A',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: AppIcon(
                  AppIcons.forward,
                  color: const Color(0xFFA4A5A6),
                  size: 20,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: to,
                  style: AppType.body2.copyWith(fontWeight: FontWeight.w700),
                  decoration: InputDecoration(
                    labelText: '새 사료',
                    hintText: '예: 사료 B',
                    hintStyle: AppType.body2.copyWith(color: AppColors.hint),
                    // 새 사료 칸은 늘 주황으로 눈에 띄게
                    floatingLabelStyle: AppType.h5.copyWith(
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              questionLabel('어떻게 바꿨나요?'),
              chipWrap(FoodLog.ways, {
                draft.way,
              }, (v) => setState(() => draft.way = v)),
            ],
          ),
        ] else if (draft.type == FoodLog.snackType) ...[
          TextField(
            controller: snack,
            decoration: const InputDecoration(
              labelText: '간식 이름',
              hintText: '예: 오리 육포',
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              questionLabel('얼마나 먹었나요?'),
              chipWrap(FoodLog.amounts, {
                draft.amount,
              }, (v) => setState(() => draft.amount = v)),
            ],
          ),
        ] else
          TextField(
            controller: what,
            decoration: const InputDecoration(
              labelText: '무엇을 먹었나요?',
              hintText: '예: 산책 중 풀을 먹음',
            ),
          ),
        MergeSemantics(
          child: Material(
            color: AppColors.fillSoft,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: () => setState(() => draft.watch = !draft.watch),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${FoodLog.watchDays}일 동안 지켜보기',
                            style: AppType.body2.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '홈에서 컨디션을 물어보고, 탈이 나면 이 기록과 이어서 보여줘요',
                            style: AppType.body3.copyWith(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      value: draft.watch,
                      onChanged: (v) => setState(() => draft.watch = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        TextField(
          controller: memo,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: '메모 · 선택',
            alignLabelWithHint: true,
            hintText: '잘 먹었는지, 변 상태는 어땠는지',
          ),
        ),
        if (more)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: _editPhotos,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFF1F1F2)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: Text('사진', style: AppType.body2)),
                      Text(
                        draft.photos.isEmpty
                            ? '+ 추가'
                            : '${draft.photos.length}장',
                        style: AppType.h6.copyWith(
                          fontWeight: draft.photos.isEmpty
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: draft.photos.isEmpty
                              ? AppColors.primary
                              : AppColors.textPrimary,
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
              ),
              gap(18),
              CostField(controller: cost),
            ],
          )
        else
          morePill('사진 · 금액', () => setState(() => more = true)),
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
                DeleteConfirm(
                  title: '이 먹는 것 기록을 삭제할까요?',
                  note: '지출에서도 함께 빠져요',
                  onCancel: () => setState(() => confirmDelete = false),
                  onDelete: _delete,
                ),
              ],
            ],
          ),
      ],
    );
  }
}
