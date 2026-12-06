import 'package:flutter/material.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';
import '../models/life_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// "3월 2일", 올해가 아니면 "2027년 3월 2일"
String preventionDate(DateTime d) => d.year == DateTime.now().year
    ? '${d.month}월 ${d.day}일'
    : '${d.year}년 ${d.month}월 ${d.day}일';

/// 오늘부터 며칠 남았는지 (지났으면 음수)
int daysUntil(DateTime d) {
  final now = DateTime.now();
  return DateTime(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
}

/// 17 예방 일정 (design/prototype/Prevention.dc.html)
/// 일정 카드(이름 · D-day · 다음 날짜 · 주기 · 지난번) → '했어요'를 누르면 다음 날짜를 주기대로.
/// '+ 일정 추가'는 이름 · 주기 · 다음 날짜 · 미리 알림. 카드를 누르면 같은 칸에서 고치거나 지운다.
class PreventionScreen extends StatefulWidget {
  const PreventionScreen({super.key});
  @override
  State<PreventionScreen> createState() => _PreventionScreenState();
}

class _PreventionScreenState extends State<PreventionScreen> {
  final Set<String> justDone = {};
  Prevention? editing; // 열린 입력 칸 (새 일정이거나 고치는 일정)
  bool isNew = false, confirmDelete = false;
  final name = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _open(Prevention? p) {
    final store = DemoScope.of(context);
    setState(() {
      isNew = p == null;
      editing = p?.copy() ?? store.preventionDraft();
      name.text = editing!.name;
      confirmDelete = false;
    });
  }

  void _close() => setState(() => editing = null);

  Future<void> _done(Prevention p) async {
    final store = DemoScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => justDone.add(p.id));
    await store.completePrevention(p);
    if (store.lastWarning != null) {
      messenger.showSnackBar(SnackBar(content: Text(store.lastWarning!)));
    }
  }

  Future<void> _save() async {
    final p = editing!;
    p.name = name.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    if (p.name.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('일정 이름을 적어 주세요.')));
      return;
    }
    final store = DemoScope.of(context);
    _close();
    justDone.remove(p.id);
    await store.savePrevention(p);
    if (store.lastWarning != null) {
      messenger.showSnackBar(SnackBar(content: Text(store.lastWarning!)));
    }
  }

  Future<void> _delete() async {
    final id = editing!.id;
    _close();
    await DemoScope.of(context).deletePrevention(id);
  }

  Future<void> _pickNext() async {
    final p = editing!;
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: p.next,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: '다음 날짜',
    );
    if (d != null && mounted) setState(() => p.next = d);
  }

  Widget _card(Prevention p) {
    final left = daysUntil(p.next);
    final finished = justDone.contains(p.id) || p.done;
    final soon = !finished && left <= 7;
    final badge = finished
        ? '완료'
        : left > 0
        ? 'D-$left'
        : left == 0
        ? '오늘'
        : '${-left}일 지남';
    // 두 줄: "다음 11월 14일 · 매달" / "지난번 10월 14일" (날짜가 중간에서 끊기지 않게)
    final line = finished
        ? (p.done
              ? '${preventionDate(p.last ?? p.next)}에 했어요 · ${p.cycle}'
              : '다음 ${preventionDate(p.next)} · ${p.cycle}')
        : '다음 ${preventionDate(p.next)} · ${p.cycle}';
    final by = DemoScope.of(context).authorOf(p.by);
    final lastParts = [
      if (!finished && p.last != null) '지난번 ${preventionDate(p.last!)}',
      if (by != null) '$by 기록',
    ];
    final lastLine = lastParts.isEmpty ? null : lastParts.join(' · ');
    return Material(
      color: soon ? const Color(0xFFFFF7F2) : AppColors.fillSoft,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _open(p),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: AppIcon(
                  AppIcons.scheduleIcon(p.iconKind),
                  color: RecordKind.hospital.color,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          p.name,
                          style: AppType.body2.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: finished
                                ? const Color(0xFFE9F7EC)
                                : soon
                                ? AppColors.primary
                                : AppColors.fill,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Text(
                            badge,
                            style: AppType.body3.copyWith(
                              fontSize: 11,
                              height: 16 / 11,
                              fontWeight: FontWeight.w700,
                              color: finished
                                  ? const Color(0xFF2E8A45)
                                  : soon
                                  ? AppColors.white
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      line,
                      style: AppType.body3.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (lastLine != null)
                      Text(
                        lastLine,
                        style: AppType.body3.copyWith(
                          color: const Color(0xFFA4A5A6),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (finished)
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                  child: Semantics(
                    label: '완료',
                    child: AppIcon(
                      AppIcons.check,
                      color: AppColors.white,
                      size: 14,
                    ),
                  ),
                )
              else
                Material(
                  color: AppColors.primary50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: AppColors.primary200),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _done(p),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Text(
                        '했어요',
                        style: AppType.body3.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFE0571A),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final p = editing!;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(isNew ? '새 일정' : '일정 고치기', style: AppType.h5),
              ),
              textLink('닫기', _close, color: AppColors.textSecondary),
            ],
          ),
          gap(10),
          TextField(
            controller: name,
            decoration: const InputDecoration(
              labelText: '이름',
              hintText: '예: 진드기 약',
            ),
          ),
          gap(18),
          smallLabel('얼마나 자주'),
          gap(2),
          chipWrap(Prevention.cycles, {
            p.cycle,
          }, (v) => setState(() => p.cycle = v)),
          gap(18),
          pickerBox('다음 날짜', dayLabel(p.next), _pickNext),
          gap(18),
          smallLabel('미리 알림'),
          SegmentedBar(
            label: '미리 알림',
            options: Prevention.reminds,
            selected: Prevention.reminds.indexOf(p.remind),
            onChanged: (i) => setState(() => p.remind = Prevention.reminds[i]),
          ),
          gap(18),
          ActionButton(isNew ? '추가하기' : '저장하기', height: 50, onPressed: _save),
          if (!isNew) ...[
            gap(4),
            if (!confirmDelete)
              textLink(
                '이 일정 지우기',
                () => setState(() => confirmDelete = true),
                color: AppColors.error,
                size: 13,
              )
            else
              DeleteConfirm(
                title: '${p.name.isEmpty ? '이 일정' : p.name}을 지울까요?',
                note: '홈의 다가오는 일정과 알림에서도 빠져요',
                onCancel: () => setState(() => confirmDelete = false),
                onDelete: _delete,
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final list = store.preventions;
    final open = editing;
    return AppPage(
      title: '예방 일정',
      gap: 12,
      children: [
        if (list.isEmpty && open == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: hint('심장사상충 약, 구충제, 접종처럼 때마다 챙기는 일을 넣어 두면 미리 알려 줘요.'),
          ),
        for (final p in list)
          if (open != null && !isNew && open.id == p.id) _form() else _card(p),
        gap(10),
        if (open != null && isNew)
          _form()
        else if (open == null || !isNew)
          Align(
            alignment: Alignment.centerLeft,
            child: Material(
              color: AppColors.primary50,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => _open(null),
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
                        '일정 추가',
                        style: AppType.h6.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        gap(10),
        Text(
          "'했어요'를 누르면 다음 날짜가 주기에 맞춰 자동으로 잡혀요. 병원 기록에서 '접종 · 예방'을 고르면 여기에도 함께 체크돼요.",
          style: AppType.body3.copyWith(
            fontSize: 12,
            height: 1.6,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
