import 'package:flutter/material.dart';
import '../models/life_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 홈 '오늘의 약' (처방 기간에만 나타난다). 시간마다 '먹였어요' 한 번 탭.
/// 먹인 사람 · 시각을 보여주고, 서버에 못 올린 기록은 가족에게 아직 안 보인다고 알린다.
class TodayMedsCard extends StatelessWidget {
  const TodayMedsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final meds = store.todayMeds;
    if (meds.isEmpty) return const SizedBox.shrink();
    final now = DateTime.now();
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      decoration: BoxDecoration(
        border: const Border.fromBorderSide(BorderSide(color: AppColors.line)),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('오늘의 약', style: AppType.h5),
          if (!store.dosesLive)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '인터넷에 연결되지 않아 다른 가족이 먹였는지 보이지 않을 수 있어요',
                style: AppType.body3.copyWith(color: AppColors.warning),
              ),
            ),
          for (final v in meds) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    v.medicine.isEmpty ? '처방 약' : v.medicine,
                    style: AppType.body2.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${v.medDayOf(now)}/${v.medDays}일째',
                  style: AppType.body3.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            for (final t in v.sortedTimes) _SlotRow(visit: v, slot: t),
          ],
        ],
      ),
    );
  }
}

String _clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '${t.hour >= 12 ? '오후' : '오전'} $h:${t.minute.toString().padLeft(2, '0')}';
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({required this.visit, required this.slot});
  final HospitalVisit visit;
  final String slot;

  String? _who(DemoStore store, String? by) =>
      store.authorOf(by) ?? (store.family.length >= 2 ? '나' : null);

  Future<void> _give(BuildContext context) async {
    final store = DemoScope.of(context);
    if (!store.dosesLive) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('가족에게 먼저 확인해 주세요'),
          content: const Text(
            '인터넷에 연결되지 않아 다른 가족이 이미 먹였는지 알 수 없어요. '
            '두 번 먹이지 않도록 가족에게 확인한 뒤 기록해 주세요.\n\n'
            '이 기록은 이 휴대폰에 두었다가 연결되면 가족에게 보여요.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('먹였어요'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    await store.giveDose(visit, slot);
    if (store.lastWarning != null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('서버에 올리지 못해 이 휴대폰에 두었어요. 연결되면 가족에게 보여요.')),
      );
    }
  }

  Future<void> _undo(BuildContext context, MedDose dose) async {
    final store = DemoScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('이 복용 기록을 지울까요?'),
        content: Text(
          '${slotLabel(slot)} · ${_clock(dose.givenAt)}에 남긴 기록이에요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('지우기', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await store.undoDose(dose.id);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e is FormatException ? e.message : '지우지 못했어요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final given = store.dosesAt(visit.id, DateTime.now(), slot);
    final label = slotLabel(slot);
    // 기록이 둘 이상이어도 실제로 두 번 먹였는지는 모른다: 건수와 남긴 사람만 보여주고
    // 보호자가 가족과 확인한다. 잘못 누른 기록은 그 줄의 '지우기'로 지운다.
    final twice = given.length > 1;
    final String status;
    Color statusColor = AppColors.textSecondary;
    if (given.isEmpty) {
      status = '복용 기록 없음';
    } else if (twice) {
      status = '복용 기록이 ${given.length}건 있어요';
      statusColor = AppColors.warning;
    } else {
      final d = given.first;
      status = [?_who(store, d.by), _clock(d.givenAt)].join(' · ');
    }
    final pending = given.where((d) => store.isDosePending(d.id)).isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFF1F1F2))),
      ),
      child: Row(
        children: [
          // '아침'은 64칸에 맞추고, 직접 고른 '오전 12:02'처럼 긴 이름은 늘어나며 옆 글자와 띄운다
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64),
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                label,
                key: ValueKey('slot-label-$slot'),
                softWrap: false,
                style: AppType.body2.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(status, style: AppType.body3.copyWith(color: statusColor)),
                if (twice) ...[
                  for (final d in given)
                    Row(
                      children: [
                        Text(
                          [?_who(store, d.by), _clock(d.givenAt)].join(' · '),
                          style: AppType.body3,
                        ),
                        TextButton(
                          key: ValueKey('dose-undo-${d.id}'),
                          onPressed: () => _undo(context, d),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            foregroundColor: AppColors.textSecondary,
                            textStyle: AppType.body3,
                          ),
                          child: const Text('지우기'),
                        ),
                      ],
                    ),
                  Text(
                    '실제로 두 번 먹였는지 가족과 확인해 주세요',
                    style: AppType.body3.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (pending)
                  Text(
                    '아직 가족에게 안 보여요 · 연결되면 올려요',
                    style: AppType.body3.copyWith(color: AppColors.warning),
                  ),
              ],
            ),
          ),
          if (given.isEmpty)
            FilledButton(
              onPressed: () => _give(context),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
              ),
              child: const Text('먹였어요'),
            )
          else if (!twice)
            Semantics(
              button: true,
              label: '${slotLabel(slot)} 복용 기록 지우기',
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _undo(context, given.last),
                child: Container(
                  width: 44,
                  height: 40,
                  alignment: Alignment.center,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
