import 'package:flutter/material.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';
import '../models/life_record.dart';
import '../services/health_report.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 구토는 건강 이상 빨강, 설사는 그보다 옅은 빨강
const vomitColor = Color(0xFFFF4D4D);
const diarrheaColor = Color(0xFFFFA8A8);
const _badColor = Color(0xFFFF8080);

/// 16 월간 건강 리포트 (design/prototype/Report.dc.html)
/// 달 고르기 → 구토 · 설사 횟수 → 최근 4개월 막대 → 체중 → 컨디션 → 그 밖의 일.
/// 숫자는 모두 남긴 기록에서 앱이 센다.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.month});
  final DateTime? month; // 처음 보여줄 달 (없으면 이번 달)
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late int year, month;

  @override
  void initState() {
    super.initState();
    final m = widget.month ?? DateTime.now();
    year = m.year;
    month = m.month;
  }

  void _move(int delta) => setState(() {
    final (y, m) = addMonths(year, month, delta);
    year = y;
    month = m;
  });

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final now = DateTime.now();
    final r = store.monthReport(year, month);
    final first = store.firstEntryDate;
    final canNext = year * 12 + month < now.year * 12 + now.month;
    final canPrev =
        first != null && year * 12 + month > first.year * 12 + first.month;
    final thisMonth = year == now.year && month == now.month;

    return AppPage(
      title: '${store.pet.name}의 건강 리포트',
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
      gap: 26,
      children: [
        Column(
          children: [
            Row(
              children: [
                _arrow(
                  AppIcons.chevronLeft,
                  canPrev ? () => _move(-1) : null,
                  '지난달',
                ),
                Expanded(
                  child: Text(
                    '$year년 $month월',
                    textAlign: TextAlign.center,
                    style: AppType.h4,
                  ),
                ),
                _arrow(
                  AppIcons.chevronRight,
                  canNext ? () => _move(1) : null,
                  '다음 달',
                ),
              ],
            ),
            hint(
              '$month월 1일 ~ ${thisMonth ? '오늘' : '${r.lastDay}일'}',
              align: TextAlign.center,
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: _countTile('구토', r.vomit, r.prevVomit, vomitColor)),
            const SizedBox(width: 10),
            Expanded(
              child: _countTile(
                '설사',
                r.diarrhea,
                r.prevDiarrhea,
                diarrheaColor,
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionLabel('최근 4개월'),
            _Bars(recent: r.recent),
            gap(10),
            Row(
              children: [
                _legend('구토', vomitColor),
                const SizedBox(width: 14),
                _legend('설사', diarrheaColor),
              ],
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionLabel('체중'),
            if (r.weight == null)
              hint('이달 남긴 체중이 없어요')
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${r.weight!.toStringAsFixed(1)}kg',
                    style: AppType.h2.copyWith(letterSpacing: 0),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: hint(
                      [
                        if (r.prevWeight != null)
                          weightDiff(r.weight!, r.prevWeight!),
                        '이달 ${r.weightCount}번 잼',
                      ].join(' · '),
                    ),
                  ),
                ],
              ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionLabel(
              '컨디션',
              note: r.moodDays == 0
                  ? null
                  : '${r.lastDay}일 중 ${r.moodDays}일 남김',
            ),
            if (r.moodDays == 0)
              hint('이달 남긴 컨디션이 없어요')
            else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: SizedBox(
                  height: 12,
                  child: Row(
                    children: [
                      for (final (n, c) in [
                        (r.good, AppColors.primary),
                        (r.okay, AppColors.disabled),
                        (r.bad, _badColor),
                      ])
                        if (n > 0)
                          Expanded(
                            flex: n,
                            child: Container(color: c),
                          ),
                    ],
                  ),
                ),
              ),
              gap(10),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  _legend('${Mood.good.label} ${r.good}일', AppColors.primary),
                  _legend('${Mood.okay.label} ${r.okay}일', AppColors.disabled),
                  _legend('${Mood.bad.label} ${r.bad}일', _badColor),
                ],
              ),
            ],
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionLabel('그 밖에'),
            _line('병원 방문', r.visits == 0 ? '없음' : '${r.visits}번'),
            _line('사료 · 새 간식', r.foodChanges == 0 ? '없음' : '${r.foodChanges}번'),
            _line(
              '구토 사이 간격',
              r.vomitGap == null ? '-' : '평균 ${_days(r.vomitGap!)}',
              last: true,
            ),
          ],
        ),
        hint(
          r.isEmpty
              ? '이달 남긴 기록이 아직 없어요. 기록이 쌓이면 여기에 모여요.'
              : '남긴 기록만 세었어요. 진단이 아닌 기록을 돌아보는 참고 정보예요.',
          align: TextAlign.center,
        ),
      ],
    );
  }

  static String _days(double d) =>
      d == d.roundToDouble() ? '${d.round()}일' : '${d.toStringAsFixed(1)}일';

  Widget _arrow(String icon, VoidCallback? onTap, String label) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: AppIcon(
            icon,
            size: 22,
            color: onTap == null ? AppColors.disabled : AppColors.textPrimary,
          ),
        ),
      ),
    ),
  );

  Widget _countTile(String label, int n, int before, Color color) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: AppColors.fillSoft,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppType.h6.copyWith(fontWeight: FontWeight.w500),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            text: '$n',
            children: [TextSpan(text: '회', style: AppType.h5)],
          ),
          style: AppType.h1.copyWith(letterSpacing: 0),
        ),
        Text(
          countDiff(n, before),
          style: AppType.body3.copyWith(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );

  Widget _legend(String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        label,
        style: AppType.body3.copyWith(color: AppColors.textSecondary),
      ),
    ],
  );

  Widget _line(String label, String value, {bool last = false}) => Container(
    padding: const EdgeInsets.symmetric(vertical: 11),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: Color(0xFFF1F1F2))),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppType.body2.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Text(value, style: AppType.body2.copyWith(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}

/// 최근 4개월 구토 · 설사 막대 (달마다 두 개씩)
class _Bars extends StatelessWidget {
  const _Bars({required this.recent});
  final List<MonthCount> recent;
  static const height = 110.0;

  @override
  Widget build(BuildContext context) {
    final top = recent
        .expand((m) => [m.vomit, m.diarrhea])
        .fold(0, (a, b) => a > b ? a : b);
    final scale = top == 0 ? 0.0 : height / top;
    Widget bar(int n, Color c) => Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '$n',
          style: AppType.body3.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: n == 0 ? AppColors.disabled : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 18,
          height: n == 0 ? 2 : n * scale,
          decoration: BoxDecoration(
            color: n == 0 ? AppColors.line : c,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
      ],
    );
    return Column(
      children: [
        SizedBox(
          // 막대 위 숫자 칸: 글자를 키워도 넘치지 않게
          height: height + MediaQuery.textScalerOf(context).scale(12) * 1.7 + 4,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final m in recent)
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      bar(m.vomit, vomitColor),
                      const SizedBox(width: 4),
                      bar(m.diarrhea, diarrheaColor),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Container(height: 1, color: AppColors.line),
        gap(6),
        Row(
          children: [
            for (final (i, m) in recent.indexed)
              Expanded(
                child: Text(
                  '${m.month}월',
                  textAlign: TextAlign.center,
                  style: AppType.body3.copyWith(
                    fontWeight: i == recent.length - 1
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: i == recent.length - 1
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
