import 'package:flutter/material.dart';
import '../components/feature_parts.dart';
import '../components/app_icons.dart';
import '../components/record_photo.dart';
import '../models/health_record.dart';
import '../services/photo_analysis_service.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';
import '../components/screen_parts.dart';
import '../theme/app_theme.dart';

/// 03_AI. 선택 상자는 동작하지만 분석값은 미리 정한 시연 데이터입니다.
class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key, required this.draft});
  final HealthRecord draft;
  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  late final record = widget.draft.copy();
  bool busy = false;
  Future<void> reanalyze() async {
    if (busy) return;
    if (!DemoScope.of(context).isCloud) {
      setState(() {
        record.color = '노란색 계열';
        record.solid = record.foam = '있음';
        record.red = '없음';
      });
      return;
    }
    setState(() => busy = true);
    try {
      final result = record.copy();
      await PhotoAnalysisService().analyze(result);
      if (mounted) {
        setState(() {
          record.color = result.color;
          record.solid = result.solid;
          record.foam = result.foam;
          record.red = result.red;
          record.analysis = result.analysis;
        });
      }
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (busy) return;
    final store = DemoScope.of(context);
    setState(() => busy = true);
    try {
      await store.save(record.copy()..featuresConfirmed = store.isCloud);
      if (!mounted) return;
      if (store.lastWarning != null) {
        showSaveError(context, FormatException(store.lastWarning!));
      }
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/detail',
        (route) => route.isFirst,
        arguments: record.id,
      );
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool photoOpen = false;

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'AI 분석 결과',
    trailing: headerNote('2 / 2'),
    gap: 22,
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
    footer: Row(
      children: [
        Expanded(
          child: ActionButton(
            busy ? '분석 중…' : '다시 분석',
            secondary: true,
            onPressed: busy ? null : reanalyze,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: ActionButton('이대로 저장', onPressed: busy ? null : save),
        ),
      ],
    ),
    children: [
      // 분석한 사진은 접어 두고, 눌렀을 때만 크게 보여준다
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
            decoration: BoxDecoration(
              color: AppColors.fillSoft,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      onTap: () => setState(() => photoOpen = !photoOpen),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                photoOpen ? '사진 접기' : '분석한 사진 확인하기',
                                style: AppType.body2.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            RotatedBox(
                              quarterTurns: photoOpen ? 2 : 0,
                              child: AppIcon(
                                AppIcons.chevronDown,
                                color: AppColors.textSecondary,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                textLink('변경', busy ? null : () => Navigator.pop(context)),
              ],
            ),
          ),
          if (photoOpen) ...[
            const SizedBox(height: 14),
            RecordPhoto(record: record, height: 200),
          ],
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('관찰된 특징', style: AppType.h3),
          const SizedBox(height: 2),
          Text(
            DemoScope.of(context).isCloud
                ? 'AI가 제안한 값이에요 · 틀린 줄만 눌러서 고쳐요'
                : '예시 값이에요 · 틀린 줄만 눌러서 고쳐요',
            style: AppType.h6.copyWith(
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          // 저장 전까지는 이 화면 초안에만 반영
          FeatureList(
            record: record,
            onEdit: busy
                ? null
                : (f) async {
                    final v = await pickFeature(context, record, f);
                    if (v != null && mounted) {
                      setState(() => applyFeature(record, f, v));
                    }
                  },
          ),
        ],
      ),
      const InfoNote('AI 결과는 진단이 아닌 기록을 돕는 참고 정보예요. 증상이 계속되면 동물병원에 문의해 주세요.'),
    ],
  );
}
