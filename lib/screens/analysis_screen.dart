import 'package:flutter/material.dart';
import '../models/health_record.dart';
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
  Widget field(
    String title,
    String value,
    List<String> options,
    ValueChanged<String> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTheme.text(12))),
          DropdownButton<String>(
            value: value,
            underline: const SizedBox(),
            style: AppTheme.text(11),
            borderRadius: BorderRadius.circular(12),
            items: options
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => change(v));
            },
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => AppPage(
    title: 'AI 사진 분석 결과',
    trailing: hint('2 / 2'),
    children: [
      Stack(
        children: [
          const PhotoPlaceholder(label: '업로드한 구토 사진'),
          Positioned(
            right: 12,
            top: 8,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('사진 변경'),
            ),
          ),
        ],
      ),
      gap(24),
      Row(
        children: [
          const Icon(Icons.check_circle, color: AppColors.sage, size: 22),
          const SizedBox(width: 10),
          Text('관찰된 특징', style: AppTheme.text(18, weight: FontWeight.w700)),
        ],
      ),
      gap(8),
      hint('잘못 분석된 항목은 직접 수정할 수 있어요.'),
      gap(8),
      Text(
        '시연용 예시 결과 · 실제 AI 분석이 아닙니다.',
        style: AppTheme.text(11, color: AppColors.sage),
      ),
      gap(16),
      field('전체 색상', record.color, [
        '노란색 계열',
        '갈색 계열',
        '흰색 계열',
        '기타',
      ], (v) => record.color = v),
      field('고형물', record.solid, ['있음', '없음'], (v) => record.solid = v),
      field('거품', record.foam, ['있음', '없음'], (v) => record.foam = v),
      field('붉은 영역', record.red, ['있음', '없음'], (v) => record.red = v),
      gap(12),
      SurfaceCard(
        color: AppColors.pink,
        child: Row(
          children: [
            const Icon(Icons.info_outline, color: AppColors.muted, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI 결과는 질병 진단이 아닌 기록을 위한 참고 정보예요.',
                    style: AppTheme.text(11),
                  ),
                  gap(6),
                  hint('이상 증상이 지속되면 동물병원에 문의해 주세요.'),
                ],
              ),
            ),
          ],
        ),
      ),
      gap(24),
      Row(
        children: [
          Expanded(
            child: ActionButton(
              '다시 분석',
              secondary: true,
              onPressed: () {
                setState(() {
                  record.color = '노란색 계열';
                  record.solid = '있음';
                  record.foam = '있음';
                  record.red = '없음';
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('시연용 예시 결과로 초기화했어요.')),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ActionButton(
              '수정한 내용으로 저장',
              onPressed: () {
                DemoScope.of(context).save(record);
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/similar',
                  (r) => r.isFirst,
                  arguments: record.id,
                );
              },
            ),
          ),
        ],
      ),
      gap(12),
      Center(child: hint('저장 후 유사한 과거 기록을 찾아드려요.')),
    ],
  );
}
