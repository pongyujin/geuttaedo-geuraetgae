import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 2~7번 화면의 공통 좌우 여백, 헤더와 스크롤 영역입니다.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.bottom,
    this.showBack = true,
  });
  final String title;
  final List<Widget> children;
  final Widget? trailing, bottom;
  final bool showBack;
  @override
  Widget build(BuildContext context) => Scaffold(
    // 하단 메뉴가 홈 인디케이터 여백까지 직접 처리하도록 본문과 분리합니다.
    bottomNavigationBar: bottom,
    body: SafeArea(
      bottom: bottom == null,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 24, 12),
            child: Row(
              children: [
                if (showBack)
                  IconButton(
                    tooltip: '뒤로',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => Navigator.maybePop(context),
                  )
                else
                  const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: AppTheme.text(20, weight: FontWeight.w700),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: color == Colors.white ? AppColors.border : color),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class ActionButton extends StatelessWidget {
  const ActionButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.secondary = false,
    this.danger = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool secondary, danger;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? Colors.white : AppColors.sage,
        foregroundColor: danger
            ? const Color(0xFFAD665E)
            : secondary
            ? AppColors.ink
            : Colors.white,
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: secondary
              ? const BorderSide(color: AppColors.border)
              : BorderSide.none,
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

Widget sectionLabel(String text, {String? note}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Row(
    children: [
      Text(text, style: AppTheme.text(14, weight: FontWeight.w600)),
      if (note != null) ...[
        const SizedBox(width: 8),
        Text(note, style: AppTheme.text(10, color: AppColors.muted)),
      ],
    ],
  ),
);
Widget gap(double height) => SizedBox(height: height);
Widget hint(String text) =>
    Text(text, style: AppTheme.text(11, color: AppColors.muted));
Widget pill(String text, {Color color = AppColors.mint}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(text, style: AppTheme.text(10)),
);

/// 실제 사진이 아닌 Figma의 사진 자리 표시자를 그대로 표현합니다.
class PhotoPlaceholder extends StatelessWidget {
  const PhotoPlaceholder({
    super.key,
    this.height = 184,
    this.label = '구토 사진',
    this.color = AppColors.yellow,
  });
  final double height;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: AppTheme.text(12, color: AppColors.muted),
    ),
  );
}

Future<void> showDemoInfo(BuildContext context, String text) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('UI 미리보기'),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('확인'),
          ),
        ],
      ),
    );
