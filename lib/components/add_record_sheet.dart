import 'package:flutter/material.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';

/// 2 + 기록하기 (design/prototype/Add.dc.html)
/// 지금 화면 위로 올라오는 시트. 종류 카드 4개(2×2) + 메모 한 줄.
Future<void> showAddRecordSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      barrierColor: const Color(0x611B1D21),
      backgroundColor: AppColors.white,
      builder: (_) => const _AddRecordSheet(),
    );

class _AddRecordSheet extends StatelessWidget {
  const _AddRecordSheet();

  /// 시트를 닫고 입력 화면으로 간다
  void _open(BuildContext context, {String kind = '구토'}) {
    final nav = Navigator.of(context);
    final draft = DemoScope.of(context).draft(kind: kind);
    nav.pop();
    nav.pushNamed('/record', arguments: draft);
  }

  /// 시트를 닫고 다른 입력 화면으로 간다
  void _go(BuildContext context, String route) {
    final nav = Navigator.of(context);
    nav.pop();
    nav.pushNamed(route);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppColors.disabled,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '무엇을 기록할까요?',
                  style: AppType.h3.copyWith(
                    fontSize: 21,
                    height: 28 / 21,
                    letterSpacing: 0,
                  ),
                ),
              ),
              IconButton(
                tooltip: '닫기',
                onPressed: () => Navigator.pop(context),
                icon: const AppIcon(AppIcons.close, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '날짜와 시간은 지금으로 채워져요',
            style: AppType.h6.copyWith(
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _KindCard(
                    icon: AppIcons.pulse,
                    iconColor: const Color(0xFFE03A3A),
                    tint: RecordKind.health.tint,
                    title: '건강 이상',
                    detail: '구토 · 설사',
                    tag: '구토는 AI 사진 분석',
                    tagColor: AppColors.primary,
                    onTap: () => _open(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KindCard(
                    icon: AppIcons.hospital,
                    iconColor: RecordKind.hospital.color,
                    tint: RecordKind.hospital.tint,
                    title: '병원 · 약',
                    detail: '진료 · 검사 · 접종 · 약',
                    tag: '지출 자동 합계',
                    tagColor: RecordKind.hospital.color,
                    onTap: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      nav.pushNamed('/hospital');
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _KindCard(
                    icon: AppIcons.food,
                    iconColor: const Color(0xFF9A3BE0),
                    tint: RecordKind.food.tint,
                    title: '먹는 것',
                    detail: '사료 변경 · 새 간식',
                    onTap: () => _go(context, '/food'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KindCard(
                    icon: AppIcons.walk,
                    iconColor: RecordKind.daily.color,
                    tint: RecordKind.daily.tint,
                    title: '일상',
                    detail: '산책 · 체중 · 미용',
                    onTap: () => _go(context, '/daily'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _card(
            onTap: () => _open(context, kind: '메모'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                _iconBox(
                  AppIcons.memo,
                  AppColors.textSecondary,
                  AppColors.fill,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('메모', style: AppType.h5),
                      Text(
                        '무엇이든 짧게',
                        style: AppType.body3.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _iconBox(String icon, Color color, Color tint) => Container(
  width: 40,
  height: 40,
  alignment: Alignment.center,
  decoration: BoxDecoration(
    color: tint,
    borderRadius: BorderRadius.circular(AppRadius.input),
  ),
  child: AppIcon(icon, color: color, size: 22),
);

Widget _card({
  required VoidCallback onTap,
  required EdgeInsets padding,
  required Widget child,
}) {
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.lg),
    side: const BorderSide(color: AppColors.line),
  );
  return Material(
    color: AppColors.white,
    shape: shape,
    child: InkWell(
      customBorder: shape,
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class _KindCard extends StatelessWidget {
  const _KindCard({
    required this.icon,
    required this.iconColor,
    required this.tint,
    required this.title,
    required this.detail,
    required this.onTap,
    this.tag,
    this.tagColor,
  });
  final String icon, title, detail;
  final Color iconColor, tint;
  final String? tag;
  final Color? tagColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: _card(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 88),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _iconBox(icon, iconColor, tint),
            const SizedBox(height: 10),
            Text(title, style: AppType.h5),
            const SizedBox(height: 2),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.body3.copyWith(color: AppColors.textSecondary),
            ),
            if (tag != null) ...[
              const SizedBox(height: 10),
              Text(
                tag!,
                style: AppType.body3.copyWith(
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w700,
                  color: tagColor,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
