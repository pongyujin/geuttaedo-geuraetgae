import 'package:flutter/material.dart';
import '../components/app_bottom_bar.dart';
import '../components/app_icons.dart';
import '../components/dark_frame.dart';
import '../components/feature_parts.dart';
import '../components/notification_bell.dart';
import '../components/today_meds_card.dart';
import '../components/screen_parts.dart';
import '../components/timeline_row.dart';
import 'profile_screen.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../services/korean.dart';

/// 1 홈 (design/prototype/Main.dc.html)
/// 인사 → 빠른 기록 4칸 → 오늘 컨디션 → 전에 비슷했던 날 찾기 → 다가오는 일정 → 최근 기록 → 이번 달 지출
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final pet = store.pet;
    final upcoming = store.upcoming;
    return DarkFrame(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppIcon(AppIcons.paw, color: AppColors.white, size: 22),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '그때도 그랬개',
              style: AppType.h4.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
      // 안 읽은 알림이 있으면 종에 주황 점
      trailing: const NotificationBell(),
      bottom: const AppBottomBar(selected: AppTab.home),
      children: [
        if (store.offline) const _OfflineNote(),
        _Greeting(name: pet.name),
        const _QuickRecords(),
        if (store.todayMeds.isNotEmpty) const TodayMedsCard(),
        _MoodCard(
          name: pet.name,
          mood: store.todayMood,
          by: store.moodAuthorOf(store.selectedPetId, DateTime.now()),
          onPick: store.setMood,
          watching: store.watching,
          symptoms: store.todaySymptomNote,
        ),
        _FindPast(questions: findQuestions(store)),
        if (upcoming.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('다가오는 일정', style: AppType.h4),
              const SizedBox(height: 10),
              // 지난 예방 일정은 '했어요'를 누를 때까지 남기고, 앞으로의 일정은 3개까지
              for (final s in [
                ...upcoming.where((s) => _daysLeft(s.date) < 0),
                ...upcoming.where((s) => _daysLeft(s.date) >= 0).take(3),
              ]) ...[
                if (s != upcoming.first) const SizedBox(height: 8),
                _ScheduleRow(schedule: s),
              ],
            ],
          ),
        _RecentRecords(
          entries: store.timeline(withMoods: false).take(4).toList(),
        ),
        _SpendingCard(expenses: store.monthExpenses),
      ],
    );
  }
}

/// 인터넷 없이 시작했을 때
class _OfflineNote extends StatefulWidget {
  const _OfflineNote();
  @override
  State<_OfflineNote> createState() => _OfflineNoteState();
}

class _OfflineNoteState extends State<_OfflineNote> {
  bool busy = false;

  Future<void> _retry() async {
    setState(() => busy = true);
    try {
      await DemoScope.of(context).load();
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    decoration: BoxDecoration(
      color: AppColors.fill,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '인터넷에 연결되지 않아 마지막에 받은 기록을 보여드려요. '
          '건강 이상 · 메모 저장과 삭제는 연결된 뒤에 할 수 있어요.',
          style: AppType.body3,
        ),
        textLink(busy ? '연결하는 중…' : '다시 연결', busy ? null : _retry, size: 13),
      ],
    ),
  );
}

int _daysLeft(DateTime date) {
  final now = DateTime.now();
  return DateTime(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
}

const _cardBorder = Border.fromBorderSide(BorderSide(color: AppColors.line));

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('안녕, $name 👋', style: AppType.h2.copyWith(letterSpacing: -0.6)),
      const SizedBox(height: 4),
      Text(
        '오늘은 어떤 하루였나요?',
        style: AppType.body2.copyWith(color: AppColors.textSecondary),
      ),
    ],
  );
}

class _QuickRecords extends StatelessWidget {
  const _QuickRecords();

  @override
  Widget build(BuildContext context) {
    Widget tile(
      RecordKind kind,
      String svg,
      String label,
      VoidCallback onTap,
    ) => Expanded(
      child: Semantics(
        button: true,
        label: '$label 기록하기',
        excludeSemantics: true,
        child: Material(
          color: kind.tint,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                      boxShadow: AppShadow.card,
                    ),
                    child: AppIcon(svg, color: kind.color),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppType.body3.copyWith(
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tile(
          RecordKind.health,
          AppIcons.quickHealth,
          '건강 이상',
          () => Navigator.pushNamed(
            context,
            '/record',
            arguments: DemoScope.of(context).draft(),
          ),
        ),
        const SizedBox(width: 8),
        tile(
          RecordKind.hospital,
          AppIcons.quickHospital,
          '병원 · 약',
          () => Navigator.pushNamed(context, '/hospital'),
        ),
        const SizedBox(width: 8),
        tile(
          RecordKind.food,
          AppIcons.quickFood,
          '먹는 것',
          () => Navigator.pushNamed(context, '/food'),
        ),
        const SizedBox(width: 8),
        tile(
          RecordKind.daily,
          AppIcons.paw,
          '산책 · 일상',
          () => Navigator.pushNamed(context, '/daily'),
        ),
      ],
    );
  }
}

/// 오늘 컨디션. 고르면 한 줄로 접히고, 누르면 다시 펼쳐 바꾼다.
class _MoodCard extends StatefulWidget {
  const _MoodCard({
    required this.name,
    required this.mood,
    required this.onPick,
    this.watching,
    this.by,
    this.symptoms,
  });
  final String name;
  final Mood? mood;
  final String? by; // 오늘 컨디션을 남긴 가족 (내가 남겼으면 null)
  final ValueChanged<Mood> onPick;
  final FoodLog? watching; // '3일 동안 지켜보기' 중인 먹는 것 기록
  final String? symptoms; // 오늘 남긴 건강 이상 ("구토 1번"). 컨디션을 대신 정하지 않는다

  /// "오늘 구토 1번 기록돼 있어요" 한 줄
  Widget get symptomLine => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      '오늘 $symptoms 기록돼 있어요',
      style: AppType.body3.copyWith(
        color: RecordKind.health.color,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  @override
  State<_MoodCard> createState() => _MoodCardState();
}

class _MoodCardState extends State<_MoodCard> {
  bool _editing = false; // 이미 고른 컨디션을 바꾸려고 펼친 상태

  /// "사료 B로 바꾼 지 2일째예요"
  String get _watchNote {
    final f = widget.watching!;
    final now = DateTime.now();
    final day =
        DateTime(
          now.year,
          now.month,
          now.day,
        ).difference(DateTime(f.date.year, f.date.month, f.date.day)).inDays +
        1;
    final what = switch (f.type) {
      FoodLog.feed => '${ro(f.toFood)} 바꾼 지',
      FoodLog.snackType => '${josa(f.snack, '을', '를')} 처음 먹은 지',
      _ => '${f.what} 뒤',
    };
    return '$what $day일째예요 · 지켜보는 중';
  }

  TextStyle get _noteStyle => AppType.body3.copyWith(
    color: widget.watching == null
        ? AppColors.textSecondary
        : const Color(0xFF8A3FC4),
    fontWeight: widget.watching == null ? FontWeight.w400 : FontWeight.w500,
  );

  void _pick(Mood m) {
    widget.onPick(m);
    setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final mood = widget.mood;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: mood != null && !_editing ? _done(mood) : _choose(mood),
    );
  }

  /// 기록한 뒤: 체크 + "오늘 컨디션 보통" 한 줄
  Widget _done(Mood mood) => Semantics(
    button: true,
    label: '오늘 컨디션 ${mood.label} 기록됨. 눌러서 바꾸기',
    excludeSemantics: true,
    child: Material(
      color: AppColors.fillSoft,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: () => setState(() => _editing = true),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: AppColors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: '오늘 컨디션 '),
                          TextSpan(
                            text: mood.label,
                            style: const TextStyle(color: Color(0xFFE0571A)),
                          ),
                        ],
                      ),
                      style: AppType.body2.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (widget.watching != null || widget.by != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          widget.watching != null
                              ? _watchNote
                              : '${widget.by} 기록',
                          style: _noteStyle,
                        ),
                      ),
                    if (widget.symptoms != null) widget.symptomLine,
                  ],
                ),
              ),
              Text(
                '바꾸기',
                style: AppType.body3.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// 아직 안 골랐거나 바꾸는 중: 세 칸
  Widget _choose(Mood? mood) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      border: _cardBorder,
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('오늘 ${widget.name} 컨디션은?', style: AppType.h5),
        const SizedBox(height: 2),
        Text(
          widget.watching != null ? _watchNote : '한 번 누르면 기록돼요',
          style: _noteStyle,
        ),
        if (widget.symptoms != null) widget.symptomLine,
        const SizedBox(height: 14),
        Row(
          children: [
            for (final m in Mood.values) ...[
              if (m != Mood.values.first) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: m == mood,
                  child: Material(
                    color: m == mood ? m.tint : AppColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      side: m == mood
                          ? const BorderSide(color: AppColors.primary, width: 2)
                          : const BorderSide(color: AppColors.line),
                    ),
                    child: InkWell(
                      customBorder: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      onTap: () => _pick(m),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Center(
                          child: Text(
                            m.label,
                            style: AppType.body2.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// 홈에서 바로 물어볼 질문 2개. 남긴 기록에 맞는 것만 고른다.
List<String> findQuestions(DemoStore store) {
  final entries = store.timeline();
  if (entries.isEmpty) return const [];
  final vomits = store.records
      .where((r) => r.petId == store.selectedPetId && r.isVomit)
      .toList();
  vomits.sort((a, b) => b.date.compareTo(a.date));
  final color = vomits.firstOrNull?.color;
  return [
    if (vomits.isNotEmpty)
      color == '미확인' || color == '기타'
          ? '지난번 구토는 언제였지?'
          : '지난번 ${colorShort(color!)} 구토는 언제였지?',
    if (store.foods.any(
      (f) => f.petId == store.selectedPetId && f.type == FoodLog.feed,
    ))
      '사료 바꾼 게 언제였지?',
    if (entries.any((e) => e.mood == Mood.bad)) '컨디션 안 좋았던 날 언제였지?',
    if (entries.any((e) => e.visit != null)) '마지막으로 병원 간 게 언제야?',
  ].take(2).toList();
}

/// 전에 비슷했던 날 찾기: 질문을 누르면 찾기 탭에서 바로 답한다
class _FindPast extends StatelessWidget {
  const _FindPast({required this.questions});
  final List<String> questions;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.primary50,
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
              ),
              child: const AppIcon(
                AppIcons.search,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('전에 비슷했던 날 찾기', style: AppType.h5),
                  Text(
                    questions.isEmpty
                        ? '기록이 쌓이면 예전 일을 물어볼 수 있어요'
                        : '눌러 보면 기록에서 찾아 드려요',
                    style: AppType.body3.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        for (final q in questions) ...[
          const SizedBox(height: 8),
          Semantics(
            button: true,
            child: Material(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () =>
                    Navigator.pushNamed(context, '/search', arguments: q),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Text(
                          'Q',
                          style: AppType.body2.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            q,
                            style: AppType.body2.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 22,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({required this.schedule});
  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    final left = _daysLeft(schedule.date);
    final late = left < 0; // 지났는데 아직 안 한 예방 일정
    final soon = left <= 7; // 일주일 안이면 파란 강조
    final d = schedule.date;
    final open = schedule.prevention != null
        ? () => Navigator.pushNamed(context, '/prevention')
        : schedule.visit != null
        ? () => Navigator.pushNamed(
            context,
            '/hospital',
            arguments: schedule.visit,
          )
        : null;
    return InkWell(
      onTap: open,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: _cardBorder,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          children: [
            KindIconBox(
              kind: RecordKind.hospital,
              icon: AppIcons.scheduleIcon(schedule.iconKind),
              iconSize: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    schedule.title,
                    style: AppType.body2.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    [
                      '${d.month}월 ${d.day}일',
                      if (schedule.detail.isNotEmpty) schedule.detail,
                    ].join(' · '),
                    style: AppType.body3.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: late
                    ? RecordKind.health.tint
                    : soon
                    ? RecordKind.hospital.tint
                    : AppColors.fill,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                late
                    ? '${-left}일 지남'
                    : left == 0
                    ? '오늘'
                    : 'D-$left',
                style: AppType.h6.copyWith(
                  color: late
                      ? const Color(0xFFE03A3A)
                      : soon
                      ? RecordKind.hospital.color
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentRecords extends StatelessWidget {
  const _RecentRecords({required this.entries});
  final List<TimelineEntry> entries;

  static String _when(DateTime d) => sameDay(d, DateTime.now())
      ? '오늘 ${recordTime(d)}'
      : '${d.month}월 ${d.day}일';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: Text('최근 기록', style: AppType.h4)),
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              textStyle: AppType.h6.copyWith(fontWeight: FontWeight.w500),
            ),
            onPressed: () => Navigator.pushNamed(context, '/history'),
            child: const Text('전체 보기'),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          border: _cardBorder,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: entries.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  '아직 남긴 기록이 없어요. 가운데 + 로 첫 기록을 남겨 보세요.',
                  style: AppType.body2.copyWith(color: AppColors.textSecondary),
                ),
              )
            : Column(
                children: [
                  for (final e in entries)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: e == entries.last
                            ? null
                            : const Border(
                                bottom: BorderSide(color: Color(0xFFF1F1F2)),
                              ),
                      ),
                      child: TimelineRow(
                        entry: e,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        subtitle: '${_when(e.date)} · ${e.kind.label}',
                        trailing: e.sub.isEmpty
                            ? null
                            : ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 110,
                                ),
                                child: Text(
                                  e.sub,
                                  maxLines: 2,
                                  textAlign: TextAlign.right,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.body3.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                      ),
                    ),
                ],
              ),
      ),
    ],
  );
}

class _SpendingCard extends StatelessWidget {
  const _SpendingCard({required this.expenses});
  final List<Expense> expenses;

  @override
  Widget build(BuildContext context) {
    final parts = expenseParts(expenses);
    final total = parts.fold(0, (sum, e) => sum + e.value);
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        onTap: () => Navigator.pushNamed(context, '/pet'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${DateTime.now().month}월 지출',
                      style: AppType.h6.copyWith(
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '자세히 ›',
                    style: AppType.body3.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${won(total)}원',
                style: AppType.h3.copyWith(fontSize: 24, letterSpacing: 0),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: SizedBox(
                  height: 8,
                  width: double.infinity,
                  child: total == 0
                      ? const ColoredBox(color: AppColors.fill)
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final p in parts) ...[
                              if (p != parts.first) const SizedBox(width: 2),
                              Expanded(
                                flex: p.value,
                                child: ColoredBox(
                                  color: expenseColors[p.key] ?? expenseOther,
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 8),
              if (total == 0)
                Text(
                  '아직 기록된 지출이 없어요',
                  style: AppType.body3.copyWith(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                )
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    for (final p in parts)
                      Text(
                        '${p.key} ${won(p.value)}',
                        style: AppType.body3.copyWith(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
