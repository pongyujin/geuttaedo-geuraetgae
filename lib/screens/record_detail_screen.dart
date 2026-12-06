import 'package:flutter/material.dart';
import '../components/app_icons.dart';
import '../components/around_timeline.dart';
import '../components/feature_parts.dart';
import '../models/life_record.dart';
import '../services/similarity_service.dart';
import 'similar_records_screen.dart';
import '../components/photo_reveal.dart';
import '../services/ui_error.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../components/screen_parts.dart';
import '../services/korean.dart';

/// 4 기록 상세 (design/prototype/Detail.dc.html)
/// 날짜 → (접힌) 사진 → 특징 4칸 → 비슷했던 과거 기록 → 당시 상황 → 메모.
/// 특징 칸을 누르면 시트에서 고르고, 실제 저장이 끝난 뒤에만 화면 값이 바뀐다.
class RecordDetailScreen extends StatefulWidget {
  const RecordDetailScreen({super.key, required this.recordId});
  final String recordId;
  @override
  State<RecordDetailScreen> createState() => _RecordDetailScreenState();
}

class _RecordDetailScreenState extends State<RecordDetailScreen> {
  bool saving = false;

  static const _names = {
    'color': '색상',
    'foam': '거품',
    'solid': '고형물',
    'red': '붉은 영역',
  };

  String _value(HealthRecord r, String f) => switch (f) {
    'color' => r.color,
    'foam' => r.foam,
    'solid' => r.solid,
    _ => r.red,
  };

  Future<void> _editFeature(HealthRecord record, String field) async {
    if (saving) return;
    final value = await pickFeature(context, record, field);
    if (value == null || !mounted || value == _value(record, field)) return;
    final store = DemoScope.of(context);
    // 해당 항목만 바꾼 사본을 저장. 다른 특징·메모·AI 원본은 그대로.
    final next = record.copy();
    applyFeature(next, field, value);
    if (store.isCloud) next.featuresConfirmed = true;
    setState(() => saving = true);
    try {
      await store.save(next);
      if (!mounted) return;
      if (store.lastWarning != null) {
        showSaveError(context, FormatException(store.lastWarning!));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_names[field]}을 ${ro(field == 'color' ? colorShort(value) : value)} 저장했어요.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool confirmDelete = false;

  Future<void> remove() async {
    final store = DemoScope.of(context);
    try {
      await store.delete(widget.recordId);
    } catch (error) {
      if (mounted) showSaveError(context, error);
      return;
    }
    if (!mounted) return;
    if (store.lastWarning != null) {
      showSaveError(context, FormatException(store.lastWarning!));
    }
    Navigator.pushNamedAndRemoveUntil(context, '/history', (r) => r.isFirst);
  }

  Widget _row(String label, String value, {bool last = false}) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: Color(0xFFF1F1F2))),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppType.body2.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppType.body2.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  /// 비슷했던 과거 기록 카드: 찾아 둔 결과가 있으면 1위와 그 무렵 일을 바로 보여준다.
  Widget _similarCard(DemoStore store, HealthRecord record, String petName) {
    final matches = store.isCloud
        ? (store.similarCache[record.id] ?? const <String>[])
              .map(store.record)
              .whereType<HealthRecord>()
              .toList()
        : demoSimilar(store, record);
    final top = matches.firstOrNull;
    final events = top == null
        ? const <TimelineEntry>[]
        : store.eventsAround(top.date, exceptRecordId: top.id);
    void search() =>
        Navigator.pushNamed(context, '/similar', arguments: record.id);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon(AppIcons.magnifier, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text('비슷했던 과거 기록', style: AppType.h5.copyWith(fontSize: 17)),
            ],
          ),
          if (top == null) ...[
            const SizedBox(height: 6),
            hint('이 사진과 비슷한 $petName의 이전 기록을 찾아요'),
          ] else ...[
            const SizedBox(height: 12),
            Row(
              children: [
                pill(
                  '1위',
                  color: AppColors.fill,
                  textColor: AppColors.textSecondary,
                  bold: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${top.date.month}월 ${top.date.day}일 ${recordTitle(top)}',
                    style: AppType.h5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            hint(
              [
                featureLine(top),
                colorFilterApplies(record) ? '같은 색 기록 중 가장 비슷해요' : '가장 비슷해요',
              ].where((x) => x.isNotEmpty).join(' · '),
            ),
            if (events.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.fillSoft,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('그 무렵 있었던 일', style: AppType.h6),
                    for (final e in events.take(4))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              margin: const EdgeInsets.only(top: 6),
                              decoration: BoxDecoration(
                                color: e.kind.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: dayOffsetLabel(top.date, e.date),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    TextSpan(text: ' · ${e.title}'),
                                  ],
                                ),
                                style: AppType.h6.copyWith(
                                  fontWeight: FontWeight.w400,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 14),
          ActionButton(
            top == null ? '비슷한 과거 기록 찾기' : '비슷한 기록 ${matches.length}개 모두 보기',
            height: 52,
            onPressed: search,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final record = store.record(widget.recordId);
    if (record == null) {
      return const AppPage(
        title: '기록 상세',
        children: [Text('삭제되었거나 존재하지 않는 기록이에요.')],
      );
    }
    final petName = store.pets
        .where((p) => p.id == record.petId)
        .map((p) => p.name)
        .firstOrNull;
    void edit() =>
        Navigator.pushNamed(context, '/edit', arguments: record.copy());
    final isMemo = record.kind == '메모';
    // 분석 없이 저장했거나 사진을 나중에 더한 기록
    final needsAnalysis =
        store.isCloud &&
        record.hasPhoto &&
        record.analysis == null &&
        !record.featuresConfirmed;

    final name = petName ?? '반려견';
    return AppPage(
      title: '기록 상세',
      trailing: headerAction('수정', edit),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      gap: 22,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            isMemo
                ? pill(
                    '메모',
                    color: AppColors.fill,
                    textColor: AppColors.textSecondary,
                    bold: true,
                  )
                : pill(
                    '건강 이상 · ${record.kind}',
                    color: RecordKind.health.tint,
                    textColor: const Color(0xFFE03A3A),
                    bold: true,
                  ),
            const SizedBox(height: 8),
            Text(
              '${record.date.month}월 ${record.date.day}일, ${isMemo ? '메모' : recordTitle(record)}',
              style: AppType.h2,
            ),
            const SizedBox(height: 2),
            Text(
              [
                recordTime(record.date),
                ?petName,
                if (store.authorOf(record.by) case final by?) '$by 기록',
              ].join(' · '),
              style: AppType.h6.copyWith(
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        if (record.hasPhoto) PhotoReveal(record: record, height: 190),
        if (record.isVomit && !record.hasPhoto)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            decoration: BoxDecoration(
              color: AppColors.fillSoft,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Row(
              children: [
                Expanded(child: hint('사진을 더하면 비슷한 기록을 찾을 수 있어요')),
                textLink('사진 추가', edit, bold: true),
              ],
            ),
          ),
        if (!isMemo) ...[
          if (record.isVomit)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                sectionLabel(
                  '관찰 특징',
                  action: saving
                      ? hint('저장 중…')
                      : !record.hasPhoto
                      ? null
                      : textLink(
                          needsAnalysis
                              ? 'AI로 사진 분석하기'
                              : record.analysis != null &&
                                    !record.featuresConfirmed
                              ? 'AI 제안 · 고치기'
                              : '한 번에 고치기',
                          () => Navigator.pushNamed(
                            context,
                            needsAnalysis ? '/analyzing' : '/analysis',
                            arguments: record.copy(),
                          ),
                          size: 13,
                        ),
                ),
                FeatureStrip(
                  record: record,
                  onEdit: saving ? null : (f) => _editFeature(record, f),
                ),
                if (store.isCloud && !record.featuresConfirmed) ...[
                  gap(8),
                  hint('아직 확인하지 않은 특징이에요. 칸을 눌러 직접 고를 수 있어요.'),
                ],
              ],
            ),
          if (record.isVomit && record.hasPhoto)
            _similarCard(store, record, name),
          AroundTimeline(
            record: record,
            events: store.eventsAround(
              record.date,
              exceptRecordId: record.id,
              days: 3,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sectionLabel('당시 상황'),
              SurfaceCard(
                radius: AppRadius.card,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    _row('식사 상태', record.meal),
                    _row(
                      '최근 음식',
                      record.food.isEmpty ? '입력하지 않음' : record.food,
                      last: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionLabel(isMemo ? '메모' : '보호자 메모'),
            SurfaceCard(
              radius: AppRadius.card,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Text(
                record.memo.isEmpty ? '입력하지 않음' : record.memo,
                style: AppType.body2.copyWith(
                  height: 1.75,
                  color: record.memo.isEmpty
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ActionButton(
                    '기록 수정하기',
                    secondary: true,
                    height: 52,
                    onPressed: edit,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ActionButton(
                    '삭제',
                    secondary: true,
                    danger: true,
                    height: 52,
                    onPressed: () =>
                        setState(() => confirmDelete = !confirmDelete),
                  ),
                ),
              ],
            ),
            if (confirmDelete) ...[
              gap(12),
              SurfaceCard(
                radius: AppRadius.card,
                borderColor: AppColors.error,
                borderWidth: 1.5,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '이 기록을 삭제할까요?',
                      style: AppType.body2.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    hint('기록과 사진이 함께 삭제돼요'),
                    gap(12),
                    Row(
                      children: [
                        Expanded(
                          child: ActionButton(
                            '취소',
                            secondary: true,
                            height: 46,
                            onPressed: () =>
                                setState(() => confirmDelete = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ActionButton(
                            '삭제',
                            danger: true,
                            height: 46,
                            onPressed: remove,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            gap(6),
            Center(
              child: textLink(
                '← 기록 목록으로',
                () => Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/history',
                  (route) => route.isFirst,
                ),
              ),
            ),
            hint('AI 결과와 비교는 진단이 아닌 기록을 돕는 참고 정보예요', align: TextAlign.center),
          ],
        ),
      ],
    );
  }
}
