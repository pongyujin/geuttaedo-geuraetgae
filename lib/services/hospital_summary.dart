import '../models/health_record.dart';

/// 병원 제출용 요약. 화면과 복사용 텍스트가 같은 계산을 쓰도록 분리했다.
/// 진단이 아니라 보호자 기록과 사진 특징을 정리하는 용도다.
class HospitalSummary {
  HospitalSummary({
    required this.pet,
    required this.records,
    required this.from,
    required this.to,
    required this.rangeLabel,
  });
  final Pet pet;
  final List<HealthRecord> records; // 최근순
  final DateTime? from;
  final DateTime to;
  final String rangeLabel;

  static const kinds = [...healthKinds, '변', '소변', '메모'];

  int count(String kind) => records.where((r) => r.kind == kind).length;

  List<HealthRecord> get vomits =>
      records.where((r) => r.kind == '구토').toList();

  List<HealthRecord> get _confirmedVomits =>
      vomits.where((r) => r.featuresConfirmed).toList();

  /// 보호자가 확인한 구토 색 분포 (많은 순)
  List<MapEntry<String, int>> get vomitColors {
    final m = <String, int>{};
    for (final r in _confirmedVomits) {
      m[r.color] = (m[r.color] ?? 0) + 1;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  int get redAreaCount => _confirmedVomits.where((r) => r.red == '있음').length;

  List<MapEntry<String, int>> get vomitMeals {
    final m = <String, int>{};
    for (final r in vomits) {
      m[r.meal] = (m[r.meal] ?? 0) + 1;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  /// 구토 사이 평균 간격(일). 2회 미만이면 null.
  double? get averageVomitGapDays {
    final v = vomits;
    if (v.length < 2) return null;
    final span = v.first.date.difference(v.last.date).inMinutes / (60 * 24);
    return span / (v.length - 1);
  }

  HealthRecord? get lastVomit => vomits.isEmpty ? null : vomits.first;

  String get periodText => from == null
      ? '전체 기록 ($rangeLabel)'
      : '${recordDate(from!)} ~ ${recordDate(to)} ($rangeLabel)';

  String featureLine(HealthRecord r) => r.featuresConfirmed
      ? '${r.color} / 고형물 ${r.solid} / 거품 ${r.foam} / 붉은 영역 ${r.red}'
      : '특징 미확인';

  String toText() {
    final b = StringBuffer()
      ..writeln('[그때도 그랬개] 병원 제출용 건강 기록 요약')
      ..writeln();
    final profile = [
      pet.breed,
      pet.sex,
    ].where((s) => s.trim().isNotEmpty).join(' · ');
    b.writeln('반려견: ${pet.name}${profile.isEmpty ? '' : ' ($profile)'}');
    final body = [
      if (pet.birthday.trim().isNotEmpty) '생일 ${pet.birthday}',
      if (pet.weight.trim().isNotEmpty) '체중 ${pet.weight}',
    ].join(' · ');
    if (body.isNotEmpty) b.writeln(body);
    if (pet.notes.trim().isNotEmpty) b.writeln('특이사항: ${pet.notes}');
    b
      ..writeln('기간: $periodText')
      ..writeln()
      ..writeln('■ 기록 횟수');
    b.writeln(
      kinds
          .where((k) => k == '구토' || count(k) > 0)
          .map((k) => '$k ${count(k)}회')
          .join(' · '),
    );
    final gap = averageVomitGapDays;
    if (gap != null) b.writeln('구토 평균 간격: 약 ${gap.toStringAsFixed(1)}일');
    final last = lastVomit;
    if (last != null) {
      b.writeln('마지막 구토: ${recordDate(last.date)} ${recordTime(last.date)}');
    }
    if (vomitMeals.isNotEmpty) {
      b.writeln(
        '구토 당시 식사 상태: ${vomitMeals.map((e) => '${e.key} ${e.value}회').join(', ')}',
      );
    }
    if (vomitColors.isNotEmpty) {
      b
        ..writeln(
          '구토 색(보호자 확인): ${vomitColors.map((e) => '${e.key} ${e.value}회').join(', ')}',
        )
        ..writeln('사진 속 붉은 영역 있음: $redAreaCount회');
    }
    b
      ..writeln()
      ..writeln('■ 기록 목록 (최근순 ${records.length}건)');
    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      final head = [
        '${recordDate(r.date)} ${recordTime(r.date)}',
        r.kind,
        if (r.kind != '메모') r.meal,
      ].join(' · ');
      b.writeln('${i + 1}) $head');
      if (r.isVomit) b.writeln('   ${featureLine(r)}');
      if (r.food.trim().isNotEmpty) b.writeln('   최근 음식: ${r.food}');
      if (r.memo.trim().isNotEmpty) b.writeln('   메모: ${r.memo}');
    }
    b
      ..writeln()
      ..writeln('※ 보호자가 남긴 기록과 사진 특징을 정리한 자료이며, 진단 결과가 아니에요.')
      ..writeln("※ '붉은 영역'은 사진 속 붉은색 부분을 뜻하며 출혈 여부를 판단한 것이 아니에요.");
    return b.toString();
  }
}

/// days가 null이면 전체 기간. 선택한 반려견 기록만 최근순으로 모은다.
HospitalSummary buildHospitalSummary(
  Pet pet,
  List<HealthRecord> all, {
  int? days,
  required String rangeLabel,
  DateTime? now,
}) {
  final end = now ?? DateTime.now();
  final from = days == null
      ? null
      : DateTime(
          end.year,
          end.month,
          end.day,
        ).subtract(Duration(days: days - 1));
  final list =
      all
          .where(
            (r) =>
                r.petId == pet.id && (from == null || !r.date.isBefore(from)),
          )
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  return HospitalSummary(
    pet: pet,
    records: list,
    from: from,
    to: end,
    rangeLabel: rangeLabel,
  );
}
