import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../components/feature_parts.dart';
import '../components/progress_view.dart';
import '../components/record_photo.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import '../services/similarity_service.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 예시 모드(서버 없음)에서 보여줄 비슷한 기록: 같은 반려견의 다른 구토 기록 3개
List<HealthRecord> demoSimilar(DemoStore store, HealthRecord current) => store
    .records
    .where(
      (r) =>
          r.petId == current.petId &&
          r.id != current.id &&
          r.kind == '구토' &&
          r.hasPhoto,
    )
    .take(3)
    .toList();

/// "3일 전", "다음 날"처럼 기준 날짜와의 거리를 말로
String dayOffsetLabel(DateTime base, DateTime other) {
  final d = DateTime(
    other.year,
    other.month,
    other.day,
  ).difference(DateTime(base.year, base.month, base.day)).inDays;
  return switch (d) {
    0 => '같은 날',
    -1 => '전날',
    1 => '다음 날',
    < 0 => '${-d}일 전',
    _ => '$d일 뒤',
  };
}

/// 지금과 그때를 견준 항목 하나
typedef Compared = ({String label, String now, String then});

/// 지금 기록과 그때 기록의 (같은 점, 다른 점). 어느 한쪽이라도 모르는 항목은 뺀다.
(List<String>, List<Compared>) compareRecords(
  HealthRecord now,
  HealthRecord then,
) {
  final same = <String>[], diff = <Compared>[];
  void add(String label, String a, String b, {bool named = false}) {
    if (const ['미확인', '모름'].contains(a) || const ['미확인', '모름'].contains(b)) {
      return;
    }
    a == b
        ? same.add(named ? '$label $a' : a)
        : diff.add((label: label, now: a, then: b));
  }

  String meal(String v) => v == '식후' ? '식사 후' : v; // 예전 저장값
  add('색상', colorShort(now.color), colorShort(then.color));
  add('거품', now.foam, then.foam, named: true);
  add('고형물', now.solid, then.solid, named: true);
  add('붉은 영역', now.red, then.red, named: true);
  add('식사', meal(now.meal), meal(then.meal));
  return (same, diff);
}

/// 4-1 비슷한 기록 찾는 중 → 10 유사 기록 결과
/// (design/prototype/LoadingSimilar.dc.html, Similar.dc.html)
class SimilarRecordsScreen extends StatefulWidget {
  const SimilarRecordsScreen({super.key, required this.recordId});
  final String recordId;
  @override
  State<SimilarRecordsScreen> createState() => _SimilarRecordsScreenState();
}

class _SimilarRecordsScreenState extends State<SimilarRecordsScreen>
    with SingleTickerProviderStateMixin {
  static const steps = [
    ProgressStep('사진을 비교용으로 바꾸는 중', 0, 20, '사진을 준비하고 있어요'),
    ProgressStep('예전 기록과 비교하는 중', 20, 85, '예전 기록과 비교하고 있어요'),
    ProgressStep('그 무렵 있었던 일 찾는 중', 85, 100, '그 무렵 일을 찾고 있어요'),
  ];

  late final ticker = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 30),
  )..addListener(_tick);

  bool started = false, searching = true, showResults = false;
  String? error;
  int completed = 0, total = 0;
  double percent = 0;
  HealthRecord? query;
  List<HealthRecord> results = [];
  String? openId; // 사진 비교를 펼친 카드

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      _load();
    }
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  double get _target {
    if (!searching) return 100;
    if (total == 0) return 18; // 아직 사진 준비 단계
    return 20 + 65 * completed / total;
  }

  void _tick() {
    final next = percent + (_target - percent) * 0.14;
    final done = !searching && next > 99.5;
    setState(() {
      percent = done ? 100 : next;
      if (done) showResults = true;
    });
    if (done) ticker.stop();
  }

  Future<void> _load() async {
    final store = DemoScope.of(context);
    setState(() {
      searching = true;
      showResults = false;
      error = null;
      completed = total = 0;
      percent = 0;
      results = [];
    });
    ticker
      ..reset()
      ..forward();
    try {
      if (!store.isCloud) {
        final current = store.record(widget.recordId);
        query = current?.copy();
        results = current == null ? [] : demoSimilar(store, current);
      } else {
        await store.load();
        if (!mounted) return;
        final current = store.record(widget.recordId);
        if (current == null || current.photoPath == null) {
          throw const FormatException('비교할 사진 기록이 없어요.');
        }
        query = current.copy();
        final matches = await SimilarityService(Supabase.instance.client)
            .search(
              query!,
              store.records,
              cancelled: () => !mounted,
              progress: (done, count) {
                if (mounted) {
                  setState(() {
                    completed = done;
                    total = count;
                  });
                }
              },
            );
        if (!mounted) return;
        results = matches.map((m) => m.record).toList();
        store.rememberSimilar(
          widget.recordId,
          results.map((r) => r.id).toList(),
        );
      }
      if (mounted) setState(() => searching = false);
    } catch (e) {
      if (!mounted) return;
      ticker.stop();
      setState(() => error = errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) =>
      showResults ? _resultPage(context) : _loadingPage(context);

  // ── 찾는 중 ──
  Widget _loadingPage(BuildContext context) {
    String? eta;
    if (completed > 0 && total > completed) {
      final perItem =
          (ticker.lastElapsedDuration?.inMilliseconds ?? 0) / 1000 / completed;
      eta = '약 ${(perItem * (total - completed)).ceil()}초 남음';
    }
    return AppPage(
      title: '비슷한 기록 찾는 중',
      close: true,
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 20),
      footer: error != null
          ? ActionButton('다시 시도', onPressed: _load)
          : ActionButton(
              '취소',
              secondary: true,
              onPressed: () => Navigator.maybePop(context),
            ),
      children: [
        ProgressView(
          percent: percent,
          steps: steps,
          semanticLabel: '비슷한 기록 찾기',
          doneHeadline: '비슷한 기록 ${results.length}개를 찾았어요',
          eta: eta ?? '준비하고 있어요',
          liveText: percent < 20
              ? '1장'
              : percent < 85
              ? '$completed / $total개'
              : '병원 · 컨디션',
          subtitle: total > 0
              ? '이전 기록 $total개와 사진 · 특징을 비교하고 있어요'
              : '이전 기록과 사진 · 특징을 비교하고 있어요',
          note: '순위는 비슷한 정도이고, 확률이나 진단이 아니에요',
        ),
        if (error != null) ...[
          gap(16),
          SurfaceCard(
            borderColor: AppColors.error,
            borderWidth: 1.5,
            child: Text(error!),
          ),
        ],
      ],
    );
  }

  // ── 결과 ──
  Widget _resultPage(BuildContext context) {
    final store = DemoScope.of(context);
    final q = query;
    final sameColor = q != null && colorFilterApplies(q);
    final noPhoto = q == null
        ? 0
        : store.records
              .where(
                (r) =>
                    r.petId == q.petId &&
                    r.id != q.id &&
                    r.isVomit &&
                    !r.hasPhoto &&
                    r.date.isBefore(q.date),
              )
              .length;
    return AppPage(
      title: '비슷한 과거 기록',
      sheetColor: AppColors.fillSoft,
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 28),
      gap: 14,
      children: [
        if (q != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '지금 기록 · ${q.date.month}월 ${q.date.day}일 ${recordTime(q.date)}',
                  style: AppType.body3.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text('${recordTitle(q)}와 비슷했던 날', style: AppType.h3),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (q.color != '미확인')
                      pill(
                        colorShort(q.color),
                        color: Colors.white,
                        leading: ColorSwatchDot(q.color, size: 10),
                      ),
                    if (q.foam == '있음') pill('거품 있음', color: Colors.white),
                    pill(q.meal, color: Colors.white),
                  ],
                ),
                const SizedBox(height: 10),
                hint(
                  noPhoto == 0
                      ? '사진이 있는 기록을 기준으로 비교했어요'
                      : '사진이 있는 기록을 기준으로 비교했어요. '
                            '사진 없는 구토 기록 $noPhoto개는 기록 탭에서 볼 수 있어요.',
                ),
              ],
            ),
          ),
        if (results.isEmpty)
          SurfaceCard(
            radius: 20,
            borderColor: Colors.transparent,
            child: Text(
              sameColor
                  ? '확인한 색(${colorShort(q.color)})과 같은 이전 사진 기록이 없어요.'
                  : '비교할 과거 사진 기록이 없어요. 기록이 쌓이면 여기에서 비교해 드려요.',
              style: AppType.body2,
            ),
          ),
        for (var i = 0; i < results.length; i++)
          _card(context, store, results[i], i),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            sameColor
                ? '같은 색 기록 중 사진과 특징이 가까운 순서예요. 순위는 확률이 아니에요.'
                : '사진과 특징이 가까운 순서예요. 순위는 확률이 아니에요.',
            style: AppType.body3.copyWith(
              fontSize: 12,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, DemoStore store, HealthRecord r, int i) {
    final open = openId == r.id;
    final (same, diff) = query == null
        ? (const <String>[], const <Compared>[])
        : compareRecords(query!, r);
    final after = <TimelineEntry>[], around = <TimelineEntry>[];
    for (final e in store.eventsAround(
      r.date,
      exceptRecordId: r.id,
      withOkay: true,
    )) {
      if (e.recordId != null && e.recordId == query?.id) continue;
      final later = sameDay(e.date, r.date)
          ? e.hasTime && e.date.isAfter(r.date)
          : e.date.isAfter(r.date);
      if (later) {
        after.add(e);
      } else if (e.mood != Mood.okay) {
        around.insert(0, e); // 가까운 일부터
      }
    }
    final total = same.length + diff.length;
    // 가까운 앞일 2개(먼저 있었던 일부터) → 이후 2개
    final near = [...around.take(2).toList().reversed, ...after.take(2)];
    final grey = AppType.body2.copyWith(color: AppColors.textSecondary);
    final strong = AppType.body2.copyWith(fontWeight: FontWeight.w700);
    const line = Divider(height: 1, color: Color(0xFFF1F1F2));
    Widget event(TimelineEntry e) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 8, right: 10),
            decoration: BoxDecoration(
              color: e.kind.color,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${dayOffsetLabel(r.date, e.date)}  ',
                    style: strong,
                  ),
                  TextSpan(text: e.title),
                ],
              ),
              style: AppType.body2,
            ),
          ),
        ],
      ),
    );
    void detail() => Navigator.pushNamed(context, '/detail', arguments: r.id);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D1B1D21),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: detail,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${r.date.month}월 ${r.date.day}일 · ${recordTitle(r)}',
                        style: AppType.h4,
                      ),
                    ),
                    const SizedBox(width: 8),
                    hint('${i + 1}위'),
                  ],
                ),
                hint(
                  [
                    recordTime(r.date),
                    if (r.food.isNotEmpty) r.food,
                  ].join(' · '),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (total == 0)
            Text('비교할 수 있는 특징이 아직 없어요', style: grey)
          else
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$total가지 중 '),
                  TextSpan(
                    text: '${same.length}가지가 같아요',
                    style: const TextStyle(color: Color(0xFFE0571A)),
                  ),
                ],
              ),
              style: AppType.h5,
            ),
          if (same.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final x in same) pill(x)],
            ),
          ],
          if (diff.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('다른 점', style: AppType.h6),
            for (final d in diff)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 76, child: Text(d.label, style: grey)),
                    Expanded(
                      child: Wrap(
                        spacing: 14,
                        children: [
                          Text('그때 ${d.then}', style: strong),
                          Text('지금 ${d.now}', style: grey),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 16),
          line,
          const SizedBox(height: 14),
          Text('그 무렵 있었던 일', style: AppType.h6),
          for (final e in near) event(e),
          if (after.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('이후 5일 동안 남긴 기록이 없어요', style: grey),
            ),
          const SizedBox(height: 14),
          line,
          if (open && query != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (label, record) in [
                    ('지금', query!),
                    ('그때', r),
                  ]) ...[
                    if (label == '그때') const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RecordPhoto(record: record, height: 110),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            style: AppType.body3.copyWith(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: textLink(
                  open ? '사진 접기' : '사진으로 비교',
                  () => setState(() => openId = open ? null : r.id),
                  bold: true,
                ),
              ),
              Expanded(
                child: textLink(
                  '이 기록 보기',
                  detail,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
