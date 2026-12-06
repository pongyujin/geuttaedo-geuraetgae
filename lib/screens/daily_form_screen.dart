import 'dart:convert';
import 'package:flutter/material.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 2-2 일상 기록 (design/prototype/DailyForm.dc.html)
/// 위 종류 칸 4개(산책 / 체중 / 미용 / 기타)에 따라 아래 입력이 바뀐다.
class DailyFormScreen extends StatefulWidget {
  const DailyFormScreen({super.key, this.log});
  final DailyLog? log; // 있으면 수정
  @override
  State<DailyFormScreen> createState() => _DailyFormScreenState();
}

class _DailyFormScreenState extends State<DailyFormScreen> {
  DailyLog? _draft;
  DailyLog get draft => _draft!;
  final title = TextEditingController();
  final memo = TextEditingController();
  final cost = TextEditingController();
  bool busy = false, confirmDelete = false;
  bool get editing => widget.log != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_draft != null) return;
    _draft = widget.log?.copy() ?? DemoScope.of(context).dailyDraft();
    title.text = draft.title;
    memo.text = draft.memo;
    cost.text = draft.cost > 0 ? won(draft.cost) : '';
    _initial = _state;
  }

  late final String _initial;
  String get _state => jsonEncode([
    draft.toJson(),
    for (final c in [title, memo, cost]) c.text.trim(),
  ]);

  @override
  void dispose() {
    for (final c in [title, memo, cost]) {
      c.dispose();
    }
    super.dispose();
  }

  String _iconOf(String type) => switch (type) {
    DailyLog.walk => AppIcons.walk,
    DailyLog.weight => AppIcons.weight,
    DailyLog.groom => AppIcons.groom,
    _ => AppIcons.more,
  };

  Future<void> _pickDate() async {
    final d = await pickDateTime(context, draft.date);
    if (d != null && mounted) setState(() => draft.date = d);
  }

  /// 배변: '없음'은 다른 것과 같이 고를 수 없다
  void _togglePotty(String v) => setState(() {
    if (draft.potty.contains(v)) {
      draft.potty.remove(v);
    } else if (v == '없음') {
      draft.potty = ['없음'];
    } else {
      draft.potty
        ..remove('없음')
        ..add(v);
    }
  });

  Future<void> _save() async {
    if (busy) return;
    draft
      ..title = title.text.trim()
      ..memo = memo.text.trim()
      ..cost = draft.type == DailyLog.groom ? CostField.read(cost) : 0;
    final messenger = ScaffoldMessenger.of(context);
    if (draft.type == DailyLog.other && draft.title.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('무엇을 했는지 적어 주세요.')));
      return;
    }
    setState(() => busy = true);
    final nav = Navigator.of(context);
    final store = DemoScope.of(context);
    await store.saveDaily(draft);
    if (!mounted) return;
    if (store.lastWarning != null) {
      messenger.showSnackBar(SnackBar(content: Text(store.lastWarning!)));
    }
    editing ? nav.pop() : nav.popUntil((r) => r.isFirst);
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    try {
      await DemoScope.of(context).deleteDaily(draft.id);
      if (mounted) nav.pop();
    } catch (e) {
      if (mounted) showSaveError(context, e);
    }
  }

  /// 둥근 − / + 버튼
  Widget _step(
    String label,
    String sign,
    VoidCallback onTap, {
    bool raised = false,
    double size = 40,
  }) => Tooltip(
    message: label,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: raised ? Colors.white : AppColors.fill,
        shape: BoxShape.circle,
        boxShadow: raised ? AppShadow.raised : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Text(
              sign,
              textScaler: TextScaler.noScaling,
              style: AppType.h3.copyWith(
                fontWeight: FontWeight.w400,
                height: 1,
                letterSpacing: 0,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _kindTiles() => Semantics(
    label: '무엇을 했나요',
    container: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < DailyLog.types.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Builder(
              builder: (context) {
                final type = DailyLog.types[i];
                final on = draft.type == type;
                return Semantics(
                  button: true,
                  selected: on,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => draft.type = type),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
                      decoration: BoxDecoration(
                        // 고른 칸만 흰 카드 + 그림자
                        color: on ? Colors.white : AppColors.fillSoft,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(
                          color: on ? AppColors.line : Colors.transparent,
                        ),
                        boxShadow: on
                            ? const [
                                BoxShadow(
                                  color: Color(0x141B1D21),
                                  blurRadius: 16,
                                  offset: Offset(0, 6),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: on ? AppColors.success : Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: AppIcon(
                              _iconOf(type),
                              color: on
                                  ? Colors.white
                                  : AppColors.textSecondary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            DailyLog.typeLabels[i],
                            style: AppType.body3.copyWith(
                              fontWeight: on
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    ),
  );

  List<Widget> _walk() => [
    Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('걸은 시간', style: AppType.h5),
              Text(
                '5분씩 바뀌어요',
                style: AppType.body3.copyWith(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        _step(
          '5분 줄이기',
          '−',
          () =>
              setState(() => draft.minutes = (draft.minutes - 5).clamp(5, 600)),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 92),
          child: Text.rich(
            TextSpan(
              text: '${draft.minutes}',
              children: [
                TextSpan(
                  text: '분',
                  style: AppType.h6.copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: AppType.h3.copyWith(letterSpacing: 0),
          ),
        ),
        _step(
          '5분 늘리기',
          '+',
          () =>
              setState(() => draft.minutes = (draft.minutes + 5).clamp(5, 600)),
        ),
      ],
    ),
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        questionLabel('산책할 때 어땠나요?'),
        chipWrap(DailyLog.walkMoods, {
          draft.walkMood,
        }, (v) => setState(() => draft.walkMood = v)),
      ],
    ),
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        questionLabel('배변', note: '여러 개 가능'),
        chipWrap(DailyLog.pottyKinds, draft.potty.toSet(), _togglePotty),
      ],
    ),
  ];

  List<Widget> _weight(DemoStore store) {
    // 이 기록보다 앞선 가장 최근 체중과 비교한다
    final previous = store.weights
        .where((w) => w.id != draft.id && !w.date.isAfter(draft.date))
        .firstOrNull;
    final diff = previous == null
        ? 0.0
        : ((draft.weightKg - previous.weightKg) * 10).round() / 10;
    void change(double delta) => setState(
      () => draft.weightKg =
          ((draft.weightKg + delta) * 10).round().clamp(1, 999) / 10,
    );
    return [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
        decoration: BoxDecoration(
          color: AppColors.fillSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _step(
                  '0.1kg 줄이기',
                  '−',
                  () => change(-0.1),
                  raised: true,
                  size: 44,
                ),
                const SizedBox(width: 18),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        text: draft.weightKg.toStringAsFixed(1),
                        children: [
                          TextSpan(
                            text: ' kg',
                            style: AppType.h4.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      textScaler: TextScaler.noScaling,
                      style: AppType.h1.copyWith(
                        fontSize: 44,
                        height: 1.15,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 18),
                _step(
                  '0.1kg 늘리기',
                  '+',
                  () => change(0.1),
                  raised: true,
                  size: 44,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text.rich(
              previous == null
                  ? const TextSpan(text: '첫 체중 기록이에요')
                  : TextSpan(
                      text:
                          '지난번 ${previous.weightText} (${previous.date.month}월 ${previous.date.day}일) · ',
                      children: [
                        TextSpan(
                          text: diff == 0
                              ? '변화 없음'
                              : '${diff > 0 ? '+' : ''}${diff.toStringAsFixed(1)}kg',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: diff == 0
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
              textAlign: TextAlign.center,
              style: AppType.body3.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          questionLabel('어디서 쟀나요?'),
          chipWrap(DailyLog.places, {
            draft.place,
          }, (v) => setState(() => draft.place = v)),
        ],
      ),
    ];
  }

  List<Widget> _groom() => [
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        questionLabel('무엇을 했나요?', note: '여러 개 가능'),
        chipWrap(
          DailyLog.groomKinds,
          draft.groomItems.toSet(),
          (v) => setState(
            () => draft.groomItems.contains(v)
                ? draft.groomItems.remove(v)
                : draft.groomItems.add(v),
          ),
        ),
      ],
    ),
    SegmentedBar(
      label: '어디서',
      options: DailyLog.groomPlaces,
      selected: DailyLog.groomPlaces
          .indexOf(draft.groomWhere)
          .clamp(0, DailyLog.groomPlaces.length - 1),
      onChanged: (i) =>
          setState(() => draft.groomWhere = DailyLog.groomPlaces[i]),
    ),
    CostField(controller: cost),
  ];

  @override
  Widget build(BuildContext context) => DiscardGuard(
    listenable: Listenable.merge([title, memo, cost]),
    dirty: () => _state != _initial,
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final store = DemoScope.of(context);
    return AppPage(
      title: '일상 기록',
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
        _kindTiles(),
        pickerBox(
          '날짜',
          '${dayLabel(draft.date)} · ${recordTime(draft.date)}',
          _pickDate,
        ),
        ...switch (draft.type) {
          DailyLog.walk => _walk(),
          DailyLog.weight => _weight(store),
          DailyLog.groom => _groom(),
          _ => [
            TextField(
              controller: title,
              decoration: const InputDecoration(
                labelText: '무엇을 했나요?',
                hintText: '예: 애견카페, 목욕, 새 장난감',
              ),
            ),
          ],
        },
        TextField(
          controller: memo,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: '메모 · 선택',
            alignLabelWithHint: true,
            hintText: '평소와 달랐던 점이 있었나요?',
          ),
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
                DeleteConfirm(
                  title: '이 일상 기록을 삭제할까요?',
                  note: '지출과 요약에서도 함께 빠져요',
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
