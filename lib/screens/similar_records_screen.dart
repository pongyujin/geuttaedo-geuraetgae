import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import '../components/screen_parts.dart';
import '../theme/app_theme.dart';

/// 04_SIMILAR. 순위와 점수는 AI 계산 결과가 아닌 고정 시연값입니다.
class SimilarRecordsScreen extends StatelessWidget {
  const SimilarRecordsScreen({super.key, required this.recordId});
  final String recordId;
  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final current = store.record(recordId);
    final others = store.records
        .where(
          (r) =>
              r.petId == current?.petId && r.id != recordId && r.kind == '구토',
        )
        .take(3)
        .toList();
    return AppPage(
      title: '유사한 과거 기록',
      children: [
        sectionLabel('현재 기록'),
        if (current != null)
          SurfaceCard(
            color: AppColors.sage,
            child: Row(
              children: [
                const SizedBox(
                  width: 68,
                  child: PhotoPlaceholder(height: 68, label: 'PHOTO'),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${current.kind} · ${current.date.month}월 ${current.date.day}일',
                        style: AppTheme.text(
                          14,
                          weight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      gap(7),
                      Text(
                        '${current.color} · 고형물 ${current.solid} · 거품 ${current.foam}',
                        style: AppTheme.text(10, color: Colors.white),
                      ),
                      gap(5),
                      Text(
                        '과거 기록을 비교하는 예시 화면이에요.',
                        style: AppTheme.text(9, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        gap(30),
        Text(
          '가장 비슷한 기록 ${others.length}개',
          style: AppTheme.text(18, weight: FontWeight.w700),
        ),
        gap(7),
        hint('사진 외형과 관찰 특징을 함께 비교한 결과예요.'),
        gap(6),
        Text(
          '유사도와 순위는 시연용 예시입니다.',
          style: AppTheme.text(10, color: AppColors.sage),
        ),
        gap(20),
        for (var i = 0; i < others.length; i++) ...[
          _result(context, others[i], i),
          gap(18),
        ],
        if (others.isEmpty) const SurfaceCard(child: Text('비교할 과거 기록이 없어요.')),
        gap(12),
        ActionButton(
          '전체 건강 기록 보기',
          secondary: true,
          onPressed: () => Navigator.pushNamed(context, '/history'),
        ),
      ],
    );
  }

  Widget _result(
    BuildContext context,
    HealthRecord r,
    int index,
  ) => SurfaceCard(
    onTap: () => Navigator.pushNamed(context, '/detail', arguments: r.id),
    padding: const EdgeInsets.all(16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 82,
          child: Stack(
            children: [
              PhotoPlaceholder(
                height: 94,
                label: 'PHOTO',
                color: [
                  AppColors.yellow,
                  AppColors.mint,
                  AppColors.blue,
                ][index],
              ),
              Positioned(
                top: 6,
                left: 8,
                child: Text('${index + 1}', style: AppTheme.text(12)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    recordDate(r.date),
                    style: AppTheme.text(12, weight: FontWeight.w600),
                  ),
                  Text(
                    '종합 유사도 ${[87, 79, 72][index]}%',
                    style: AppTheme.text(10, color: AppColors.sage),
                  ),
                ],
              ),
              gap(10),
              Text(r.memo, style: AppTheme.text(11, color: AppColors.muted)),
              gap(12),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  pill('색상'),
                  if (r.solid == '있음') pill('고형물'),
                  if (r.foam == '있음') pill('거품'),
                ],
              ),
              gap(5),
              Align(alignment: Alignment.centerRight, child: hint('상세보기 ›')),
            ],
          ),
        ),
      ],
    ),
  );
}
