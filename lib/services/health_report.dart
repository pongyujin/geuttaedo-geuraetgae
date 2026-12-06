import '../models/health_record.dart';
import '../models/life_record.dart';

/// 한 달 건강 리포트에 들어갈 숫자. 모두 남긴 기록에서 센다 (모델을 쓰지 않는다).
class MonthReport {
  const MonthReport({
    required this.year,
    required this.month,
    required this.lastDay,
    required this.vomit,
    required this.diarrhea,
    required this.prevVomit,
    required this.prevDiarrhea,
    required this.recent,
    required this.weight,
    required this.prevWeight,
    required this.weightCount,
    required this.good,
    required this.okay,
    required this.bad,
    required this.visits,
    required this.foodChanges,
    required this.vomitGap,
  });
  final int year, month;
  final int lastDay; // 이번 달이면 오늘, 지난 달이면 그달 마지막 날
  final int vomit, diarrhea, prevVomit, prevDiarrhea;
  final List<MonthCount> recent; // 이 달을 끝으로 4개월, 오래된 달부터
  final double? weight; // 그달 마지막 체중
  final double? prevWeight; // 그달 전에 마지막으로 잰 체중
  final int weightCount;
  final int good, okay, bad; // 컨디션을 남긴 날 수
  final int visits, foodChanges;
  final double? vomitGap; // 그달 구토 사이 평균 날 수 (바로 전 구토부터 잰다)

  int get moodDays => good + okay + bad;
  bool get isEmpty =>
      vomit + diarrhea + weightCount + moodDays + visits + foodChanges == 0;
}

typedef MonthCount = ({int year, int month, int vomit, int diarrhea});

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
bool _inMonth(DateTime d, int year, int month) =>
    d.year == year && d.month == month;
(int, int) addMonths(int year, int month, int delta) {
  final m = year * 12 + (month - 1) + delta;
  return (m ~/ 12, m % 12 + 1);
}

/// 지난달과 견준 말: '지난달보다 2회 적어요' · '지난달과 같아요'
String countDiff(int now, int before, {String unit = '회'}) {
  if (now == before) return '지난달과 같아요';
  final d = (now - before).abs();
  return '지난달보다 $d$unit ${now > before ? '많아요' : '적어요'}';
}

String weightDiff(double now, double before) {
  final d = ((now - before) * 10).round() / 10;
  if (d == 0) return '지난달과 같아요';
  return '지난달보다 ${d > 0 ? '+' : '−'}${d.abs().toStringAsFixed(1)}kg';
}

MonthReport buildMonthReport({
  required String petId,
  required int year,
  required int month,
  required List<HealthRecord> records,
  required List<DailyLog> dailies,
  required Map<DateTime, Mood> moods,
  required List<HospitalVisit> visits,
  required List<FoodLog> foods,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final health = records.where((r) => r.petId == petId).toList();
  int count(String kind, int y, int m) =>
      health.where((r) => r.kind == kind && _inMonth(r.date, y, m)).length;
  final (py, pm) = addMonths(year, month, -1);
  final recent = [
    for (var i = -3; i <= 0; i++)
      if (addMonths(year, month, i) case (final y, final m))
        (
          year: y,
          month: m,
          vomit: count('구토', y, m),
          diarrhea: count('설사', y, m),
        ),
  ];

  final start = DateTime(year, month);
  final weights =
      dailies
          .where((d) => d.petId == petId && d.type == DailyLog.weight)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  final monthWeights = weights.where((w) => _inMonth(w.date, year, month));
  final before = weights.where((w) => w.date.isBefore(start));

  final monthMoods = moods.entries.where((e) => _inMonth(e.key, year, month));
  int moodCount(Mood m) => monthMoods.where((e) => e.value == m).length;

  // 구토 간격: 그달 구토마다 바로 앞 구토와의 날 수
  final vomits =
      health.where((r) => r.isVomit).map((r) => _day(r.date)).toList()..sort();
  final gaps = <int>[];
  for (var i = 1; i < vomits.length; i++) {
    if (_inMonth(vomits[i], year, month)) {
      gaps.add(vomits[i].difference(vomits[i - 1]).inDays);
    }
  }

  final lastDay = year == today.year && month == today.month
      ? today.day
      : DateTime(year, month + 1, 0).day;
  return MonthReport(
    year: year,
    month: month,
    lastDay: lastDay,
    vomit: count('구토', year, month),
    diarrhea: count('설사', year, month),
    prevVomit: count('구토', py, pm),
    prevDiarrhea: count('설사', py, pm),
    recent: recent,
    weight: monthWeights.lastOrNull?.weightKg,
    prevWeight: before.lastOrNull?.weightKg,
    weightCount: monthWeights.length,
    good: moodCount(Mood.good),
    okay: moodCount(Mood.okay),
    bad: moodCount(Mood.bad),
    visits: visits
        .where((v) => v.petId == petId && _inMonth(v.date, year, month))
        .length,
    foodChanges: foods
        .where(
          (f) =>
              f.petId == petId &&
              f.type != FoodLog.other &&
              _inMonth(f.date, year, month),
        )
        .length,
    vomitGap: gaps.isEmpty ? null : gaps.reduce((a, b) => a + b) / gaps.length,
  );
}
