import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import 'add_record_sheet.dart';
import 'app_icons.dart';

enum AppTab { home, records, search, pet }

/// 하단바: 어두운 바 5칸 (홈 · 기록 · 주황 + · 찾기 · 반려견 이름).
/// 이름은 모든 칸에 늘 보이고, 지금 탭 자리만 부드러운 곡선으로 솟아 흰 원 + 주황 아이콘이 올라간다.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, this.selected});
  final AppTab? selected;

  static const _barTop = 34.0; // 곡선 꼭대기에서 바 윗변까지
  static const _rowTop = 40.0; // 아이콘 줄 시작
  static const _sidePad = 6.0;

  void _go(BuildContext context, AppTab tab) {
    if (tab == selected) return;
    final nav = Navigator.of(context);
    switch (tab) {
      case AppTab.home:
        nav.popUntil((r) => r.isFirst);
      case AppTab.records:
        nav.pushNamedAndRemoveUntil('/history', (r) => r.isFirst);
      case AppTab.pet:
        nav.pushNamedAndRemoveUntil('/pet', (r) => r.isFirst);
      case AppTab.search:
        nav.pushNamedAndRemoveUntil('/search', (r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final petName = DemoScope.of(context).pet.name;
    final inset = MediaQuery.paddingOf(context).bottom;
    final height = 78.0 + math.max(inset, 14.0);
    // 글자를 크게 키워도 바 높이는 고정이라 이름표만 조금 덜 커진다
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);

    Widget name(String label, {bool on = false}) => Positioned(
      top: 34,
      left: 2,
      right: 2,
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: scaler,
        style: AppType.body3.copyWith(
          fontSize: 12,
          height: 16 / 12,
          fontWeight: FontWeight.w500,
          color: on ? AppColors.white : AppColors.white.withValues(alpha: 0.72),
        ),
      ),
    );

    Widget slot(AppTab tab, String svg, String label) {
      final on = tab == selected;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _go(context, tab),
            child: SizedBox(
              height: 52,
              child: on
                  ? Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        Positioned(
                          top: -28,
                          child: Container(
                            width: 58,
                            height: 58,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: AppColors.white,
                              shape: BoxShape.circle,
                              boxShadow: AppShadow.button,
                            ),
                            child: AppIcon(
                              svg,
                              color: AppColors.primary,
                              size: 26,
                            ),
                          ),
                        ),
                        name(label, on: true),
                      ],
                    )
                  : Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        Positioned(
                          top: 6,
                          child: AppIcon(svg, color: AppColors.white),
                        ),
                        name(label),
                      ],
                    ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _BarPainter(
                index: selected == null ? null : _slotIndex(selected!),
                sidePad: _sidePad,
                barTop: _barTop,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_sidePad, _rowTop, _sidePad, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                slot(AppTab.home, AppIcons.home, '홈'),
                slot(AppTab.records, AppIcons.records, '기록'),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '기록하기',
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const ValueKey('bottom-add'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showAddRecordSheet(context),
                      child: SizedBox(
                        height: 52,
                        child: Stack(
                          alignment: Alignment.topCenter,
                          children: [
                            Positioned(
                              top: 0,
                              child: Container(
                                width: 44,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.input,
                                  ),
                                ),
                                child: const AppIcon(
                                  AppIcons.plus,
                                  color: AppColors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                            name('추가'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                slot(AppTab.search, AppIcons.search, '찾기'),
                slot(AppTab.pet, AppIcons.paw, petName),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static int _slotIndex(AppTab tab) => switch (tab) {
    AppTab.home => 0,
    AppTab.records => 1,
    AppTab.search => 3,
    AppTab.pet => 4,
  };
}

/// 흰 바탕 위에 어두운 바를 그린다. 지금 탭 중심 ±64px 구간만 34px 솟는다.
class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.index,
    required this.sidePad,
    required this.barTop,
  });
  final int? index;
  final double sidePad, barTop;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, t = barTop;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.white);

    final path = Path()..moveTo(0, h);
    final cx = index == null
        ? null
        : sidePad + (w - sidePad * 2) / 5 * (index! + 0.5);
    final left = cx == null ? w : cx - 64;
    final right = cx == null ? 0.0 : cx + 64;

    if (left > 22) {
      path
        ..lineTo(0, t + 22)
        ..quadraticBezierTo(0, t, 22, t);
    } else {
      path.lineTo(0, t);
    }
    if (cx != null) {
      path
        ..lineTo(left, t)
        ..cubicTo(cx - 38, t, cx - 44, 0, cx, 0)
        ..cubicTo(cx + 44, 0, cx + 38, t, right, t);
    }
    if (right < w - 22) {
      path
        ..lineTo(w - 22, t)
        ..quadraticBezierTo(w, t, w, t + 22);
    } else {
      path.lineTo(w, t);
    }
    path
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.dark);
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.index != index;
}
