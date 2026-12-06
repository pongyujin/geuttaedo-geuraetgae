import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../components/feature_parts.dart';
import '../components/attachment_image.dart';
import '../components/record_photo.dart';
import '../models/life_record.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../services/hospital_summary.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 11 병원 제출용 요약 (design/prototype/Summary.dc.html): 기간 선택 → 보고서 한 장 미리보기 → PNG로 저장·공유
/// 화면에 보이는 보고서 영역이 그대로 이미지가 된다.
class HospitalSummaryScreen extends StatefulWidget {
  const HospitalSummaryScreen({super.key});
  @override
  State<HospitalSummaryScreen> createState() => _HospitalSummaryScreenState();
}

class _HospitalSummaryScreenState extends State<HospitalSummaryScreen> {
  static const ranges = <(String, int?)>[
    ('최근 7일', 7),
    ('최근 30일', 30),
    ('최근 90일', 90),
    ('전체', null),
  ];

  /// 이미지가 너무 길어지지 않도록 목록은 최근 기록부터 이만큼만 넣는다.
  static const maxListed = 15;

  int range = 1;
  bool saving = false;
  bool photos = true; // 병원에서 바로 볼 수 있게 사진은 기본으로 크게 넣는다
  final reportKey = GlobalKey();

  Future<void> _savePng(HospitalSummary s) async {
    setState(() => saving = true);
    try {
      // 사진 썸네일이 다 그려질 시간을 조금 준다
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final boundary =
          reportKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('이미지를 만들지 못했어요.');
      final bytes = data.buffer.asUint8List();
      final d = s.to;
      final name =
          '${s.pet.name}_건강기록요약_${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}.png';
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png', name: name)],
          fileNameOverrides: [name],
          subject: '${s.pet.name} 건강 기록 요약',
          // 아이패드는 공유 창 위치가 필요하다
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('이미지 저장에 실패했어요. ($e)')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _copyText(HospitalSummary s, List<HospitalVisit> visits) async {
    final b = StringBuffer(s.toText());
    if (visits.isNotEmpty) {
      b
        ..writeln()
        ..writeln('■ 병원 방문 (${visits.length}건)');
      for (final v in visits) {
        b.writeln('${recordDate(v.date)} · ${v.title}');
        final detail = [
          if (v.reason.isNotEmpty) v.reason,
          if (v.memo.isNotEmpty) v.memo,
          if (v.medicine.isNotEmpty) '처방 ${v.medicine}',
        ].join(' / ');
        if (detail.isNotEmpty) b.writeln('   $detail');
      }
    }
    await Clipboard.setData(ClipboardData(text: b.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('요약을 글로 복사했어요.')));
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final s = buildHospitalSummary(
      store.pet,
      store.records,
      days: ranges[range].$2,
      rangeLabel: ranges[range].$1,
    );
    bool inRange(DateTime d) => s.from == null || !d.isBefore(s.from!);
    final visits =
        store.visits
            .where((v) => v.petId == store.pet.id && inRange(v.date))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final moods = store.moods.entries.where((e) => inRange(e.key)).toList();
    final foods = store.foods
        .where((f) => f.petId == store.pet.id && inRange(f.date))
        .toList();
    final dailies = store.dailies
        .where((d) => d.petId == store.pet.id && inRange(d.date))
        .toList();
    final empty = s.records.isEmpty && visits.isEmpty && foods.isEmpty;
    return AppPage(
      title: '병원 제출용 요약',
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      gap: 16,
      footer: Row(
        children: [
          Expanded(
            child: ActionButton(
              '글로 복사',
              secondary: true,
              onPressed: empty ? null : () => _copyText(s, visits),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: ActionButton(
              saving ? '이미지 만드는 중…' : '이미지로 저장 · 공유',
              onPressed: empty || saving ? null : () => _savePng(s),
            ),
          ),
        ],
      ),
      children: [
        SegmentedBar(
          label: '기간',
          options: const ['7일', '30일', '90일', '전체'],
          selected: range,
          onChanged: (i) => setState(() => range = i),
        ),
        MergeSemantics(
          child: InkWell(
            onTap: () => setState(() => photos = !photos),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('사진 크게 넣기', style: AppType.body2),
                        Text(
                          '기록 사진과 병원 결과지를 기록 바로 아래에 크게',
                          style: AppType.body3.copyWith(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: photos,
                    onChanged: (v) => setState(() => photos = v),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.fill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text(
                  '미리보기 · 이대로 이미지가 돼요',
                  style: AppType.body3.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              RepaintBoundary(
                key: reportKey,
                child: _Report(
                  summary: s,
                  visits: visits,
                  moods: moods,
                  foods: foods,
                  dailies: dailies,
                  maxListed: maxListed,
                  photos: photos,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 보고서 목록의 한 줄
class _ReportRow {
  _ReportRow(
    this.date,
    this.color,
    this.title,
    this.sub, [
    this.photo,
    this.sheets = const [],
  ]);
  final DateTime date;
  final Color color;
  final String title, sub;
  final HealthRecord? photo; // 사진을 크게 넣을 기록
  final List<Attachment> sheets; // 크게 넣을 병원 결과지
}

/// 이미지로 저장되는 보고서 한 장.
/// 순서: 반려견 → 기록 목록 → 평소 생활. 금액은 넣지 않는다.
class _Report extends StatelessWidget {
  const _Report({
    required this.summary,
    required this.visits,
    required this.moods,
    required this.foods,
    required this.dailies,
    required this.maxListed,
    required this.photos,
  });
  final HospitalSummary summary;
  final List<HospitalVisit> visits;
  final List<MapEntry<DateTime, Mood>> moods;
  final List<FoodLog> foods;
  final List<DailyLog> dailies;
  final int maxListed;
  final bool photos;

  static String _md(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}. ${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final pet = s.pet;
    final rows = <_ReportRow>[
      for (final r in s.records)
        r.kind == '메모'
            ? _ReportRow(r.date, RecordKind.memo.color, recordTitle(r), '메모')
            : _ReportRow(
                r.date,
                RecordKind.health.color,
                recordTitle(r),
                [
                  if (r.isVomit)
                    r.featuresConfirmed ? featureLine(r) : '특징 미확인',
                  if (r.food.isNotEmpty) r.food,
                  if (r.memo.trim().isNotEmpty) r.memo.trim(),
                ].where((x) => x.isNotEmpty).join(' · '),
                r.hasPhoto ? r : null,
              ),
      for (final f in foods)
        _ReportRow(
          f.date,
          RecordKind.food.color,
          f.title,
          [
            if (f.detail.isNotEmpty) f.detail,
            if (f.memo.isNotEmpty) f.memo,
          ].join(' · '),
        ),
      for (final v in visits)
        _ReportRow(
          v.date,
          RecordKind.hospital.color,
          v.title,
          [
            if (v.reason.isNotEmpty) v.reason,
            if (v.memo.isNotEmpty) v.memo,
            if (v.medicine.isNotEmpty) v.medicine,
          ].join(' · '),
          null,
          v.photos.where((a) => a.kind == '결과지').toList(),
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    final listed = rows.take(maxListed).toList();
    final health = s.records.where((r) => r.kind != '메모').length;
    final good = moods.where((e) => e.value == Mood.good).length;
    final bad = moods.where((e) => e.value == Mood.bad).length;
    final walks = dailies.where((d) => d.type == DailyLog.walk).toList();
    final weights = dailies.where((d) => d.type == DailyLog.weight).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final feeds = foods.where((f) => f.type == FoodLog.feed).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    // 주당 횟수: 기간이 정해져 있으면 그 기간, 전체면 첫 산책부터 오늘까지
    String walkLine() {
      final start =
          s.from ??
          walks.map((w) => w.date).reduce((a, b) => a.isBefore(b) ? a : b);
      final weeks = (s.to.difference(start).inDays + 1) / 7;
      final perWeek = (walks.length / (weeks < 1 ? 1 : weeks)).round();
      final avg = (walks.fold(0, (sum, w) => sum + w.minutes) / walks.length)
          .round();
      return '주 ${perWeek < 1 ? 1 : perWeek}회 · 평균 $avg분';
    }

    final recordFoods = s.records
        .where((r) => r.food.trim().isNotEmpty)
        .map((r) => r.food.trim())
        .toList();
    final life = <(String, String)>[
      if (walks.isNotEmpty) ('산책', walkLine()),
      if (moods.isNotEmpty)
        (
          '컨디션',
          [
            if (good > 0) '좋음 $good일',
            if (moods.length - good - bad > 0)
              '보통 ${moods.length - good - bad}일',
            if (bad > 0) '별로 $bad일',
          ].join(' · '),
        ),
      if (weights.length > 1 && weights.first.weightKg != weights.last.weightKg)
        (
          '체중',
          '${weights.first.weightKg.toStringAsFixed(1)} → ${weights.last.weightText}',
        )
      else if (weights.isNotEmpty)
        ('체중', weights.last.weightText)
      else if (pet.weight.trim().isNotEmpty)
        ('체중', pet.weight),
      if (feeds.isNotEmpty)
        (
          '사료',
          '${feeds.first.fromFood.isEmpty ? '' : '${feeds.first.fromFood} → '}'
              '${feeds.first.toFood} (${feeds.first.date.month}월 ${feeds.first.date.day}일 변경)',
        )
      else if (recordFoods.isNotEmpty)
        ('사료', recordFoods.first),
    ];
    final profile = [
      petLine(pet),
      pet.weight,
      pet.notes,
    ].where((x) => x.trim().isNotEmpty).join(' · ');
    const divider = Divider(color: Color(0xFFF1F1F2));
    TextStyle small(double size, [Color color = AppColors.textSecondary]) =>
        AppType.body3.copyWith(fontSize: size, height: 1.5, color: color);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text('${pet.name} 건강 기록', style: AppType.h4)),
              Text(recordDate(s.to), style: small(11)),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            s.from == null
                ? '전체 기록'
                : '${s.rangeLabel} · ${_md(s.from!)} ~ ${_md(s.to)}',
            style: small(12),
          ),
          if (profile.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(profile, style: small(13, AppColors.textPrimary)),
          ],
          const SizedBox(height: 14),
          divider,
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text('기록', style: AppType.h6)),
              Text(
                [
                  '건강 이상 $health',
                  '병원 ${visits.length}',
                  if (rows.length > listed.length) '최근 ${listed.length}건만',
                ].join(' · '),
                style: small(11),
              ),
            ],
          ),
          if (listed.isEmpty)
            const EmptyState('이 기간에 남긴 기록이 없어요.')
          else
            for (final w in listed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 46,
                          child: Text(_md(w.date), style: small(12)),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 6, right: 6),
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: w.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                w.title,
                                style: small(
                                  13,
                                  AppColors.textPrimary,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                              if (w.sub.isNotEmpty)
                                Text(w.sub, style: small(12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // 병원에서 바로 볼 수 있게 사진은 크게
                    if (photos && w.photo != null) ...[
                      const SizedBox(height: 10),
                      RecordPhoto(record: w.photo!, height: 190),
                      const SizedBox(height: 4),
                      Text(
                        '${_md(w.date)} · ${w.photo!.kind} 사진',
                        style: small(11),
                      ),
                    ],
                    if (photos)
                      for (final (i, a) in w.sheets.indexed) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          child: AttachmentImage(
                            a,
                            height: 240,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_md(w.date)} · 결과지'
                          '${w.sheets.length > 1 ? ' ${i + 1}' : ''}',
                          style: small(11),
                        ),
                      ],
                  ],
                ),
              ),
          if (life.isNotEmpty) ...[
            const SizedBox(height: 8),
            divider,
            const SizedBox(height: 10),
            Text('평소 생활', style: AppType.h6),
            const SizedBox(height: 4),
            for (final (label, value) in life)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: small(12)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        style: small(
                          12,
                          AppColors.textPrimary,
                        ).copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          Text(
            "보호자 기록을 정리한 자료이며 진단이 아니에요 · '붉은 영역'은 사진 속 붉은색 부분이에요 · 그때도 그랬개",
            style: small(10),
          ),
        ],
      ),
    );
  }
}
