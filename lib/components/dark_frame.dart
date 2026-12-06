import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// 화면 틀: 어두운 상단(가운데 제목, 왼쪽·오른쪽 버튼) + 위 모서리 32px 둥근 시트.
/// 시트 안 내용은 스크롤되고, [footer](고정 버튼 줄)와 [bottom](하단바)은 그 아래에 붙는다.
class DarkFrame extends StatelessWidget {
  const DarkFrame({
    super.key,
    required this.title,
    required this.children,
    this.leading,
    this.trailing,
    this.footer,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(20, 30, 20, 40),
    this.gap = 24,
    this.sheetColor = AppColors.white,
    this.controller,
  });

  final Widget title;
  final Widget? leading, trailing, footer, bottom;
  final List<Widget> children;
  final EdgeInsets padding;
  final double gap;
  final Color sheetColor;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // 어두운 상단이라 시계 · 배터리는 흰색으로
    value: SystemUiOverlayStyle.light,
    child: _frame(),
  );

  Widget _frame() => Scaffold(
    backgroundColor: AppColors.dark,
    bottomNavigationBar: bottom,
    body: Column(
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: leading,
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: DefaultTextStyle(
                        style: AppType.h4.copyWith(color: AppColors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: title,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailing,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.sheet),
            ),
            child: ColoredBox(
              color: sheetColor,
              child: SingleChildScrollView(
                controller: controller,
                padding: padding,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0 && gap > 0) SizedBox(height: gap),
                      children[i],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (footer != null)
          ColoredBox(
            color: AppColors.white,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: footer,
              ),
            ),
          ),
      ],
    ),
  );
}
