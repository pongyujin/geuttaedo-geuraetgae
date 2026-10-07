import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 기록 종류별 배경색과 문구만 바꾸어 재사용하는 카드입니다.
/// 부모 화면이 onTap으로 이동 경로를 전달하여 카드는 경로를 알 필요가 없습니다.
class RecordTypeCard extends StatelessWidget {
  const RecordTypeCard({
    super.key,
    this.onTap,
    required this.symbol,
    required this.title,
    required this.description,
    required this.badgeColor,
  });

  final VoidCallback? onTap;
  final String symbol;
  final String title;
  final String description;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 118),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  symbol,
                  style: AppTheme.text(
                    symbol == '↗' ? 23 : 20,
                    color: AppColors.sage,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: AppTheme.text(18, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    description,
                    style: AppTheme.text(12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ExcludeSemantics(
              child: Text(
                '›',
                style: AppTheme.text(23, color: AppColors.muted),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
