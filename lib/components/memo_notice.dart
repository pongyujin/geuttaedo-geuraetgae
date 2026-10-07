import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 사진 없이 메모를 남길 수 있음을 알리는 안내 영역입니다.
class MemoNotice extends StatelessWidget {
  const MemoNotice({super.key});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 64),
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
    decoration: BoxDecoration(
      color: AppColors.mint,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      '사진 없이 메모만 기록할 수도 있어요.',
      style: AppTheme.text(13, weight: FontWeight.w500, color: AppColors.sage),
    ),
  );
}
