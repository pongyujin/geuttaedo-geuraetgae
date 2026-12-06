import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';

/// 진행 단계 하나. [start]~[end]는 이 단계가 차지하는 퍼센트 구간.
class ProgressStep {
  const ProgressStep(
    this.label,
    this.start,
    this.end,
    this.headline, [
    this.live = '',
  ]);
  final String label, headline, live;
  final double start, end;
}

/// 퍼센트 진행 화면의 본문: 그라데이션 원(안에 강아지 그림 + 퍼센트) + 지금 하는 일 + 단계 3개.
/// (design/prototype/LoadingAI.dc.html, LoadingSimilar.dc.html)
class ProgressView extends StatefulWidget {
  const ProgressView({
    super.key,
    required this.percent,
    required this.steps,
    required this.subtitle,
    required this.note,
    this.eta,
    this.doneHeadline = '끝났어요',
    this.semanticLabel = '진행률',
    this.liveText,
  });

  final double percent; // 0~100
  final List<ProgressStep> steps;
  final String subtitle, note, doneHeadline, semanticLabel;
  final String? eta; // "약 9초 남음"
  final String? liveText; // 지금 단계 오른쪽 글 (없으면 단계의 기본 글)

  @override
  State<ProgressView> createState() => _ProgressViewState();
}

class _ProgressViewState extends State<ProgressView>
    with SingleTickerProviderStateMixin {
  // 그림을 살짝 움직이는 시계. '동작 줄이기'를 켜면 멈춘다.
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 48),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (still) {
      clock.stop();
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  double get percent => widget.percent;
  List<ProgressStep> get steps => widget.steps;
  String get subtitle => widget.subtitle;
  String get note => widget.note;
  String get doneHeadline => widget.doneHeadline;
  String? get eta => widget.eta;
  String? get liveText => widget.liveText;

  @override
  Widget build(BuildContext context) {
    final pct = percent.clamp(0, 100).toDouble();
    final finished = pct >= 100;
    final current = steps.firstWhere(
      (s) => pct < s.end,
      orElse: () => steps.last,
    );
    return Column(
      children: [
        Semantics(
          label: widget.semanticLabel,
          value: '${pct.round()}%',
          child: ExcludeSemantics(
            child: Container(
              width: 196,
              height: 196,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x2EFD6B22),
                    blurRadius: 36,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              child: CustomPaint(
                painter: _RingPainter(pct / 100),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: clock,
                      builder: (_, _) =>
                          SniffingDogs(seconds: clock.value * 48, width: 116),
                    ),
                    const SizedBox(height: 4),
                    ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (rect) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFF8A45), Color(0xFFE9560F)],
                      ).createShader(rect),
                      child: Text.rich(
                        TextSpan(
                          text: '${pct.round()}',
                          children: const [
                            TextSpan(text: '%', style: TextStyle(fontSize: 14)),
                          ],
                        ),
                        textScaler: TextScaler.noScaling,
                        style: AppType.h2.copyWith(height: 1),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      finished ? '끝났어요' : (eta ?? ''),
                      textScaler: TextScaler.noScaling,
                      style: AppType.body3.copyWith(
                        fontSize: 11,
                        height: 1.3,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        Text(
          finished ? doneHeadline : current.headline,
          textAlign: TextAlign.center,
          style: AppType.h3,
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: AppType.h6.copyWith(
            fontWeight: FontWeight.w400,
            height: 1.6,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 26),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.fillSoft,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            children: [for (final s in steps) _row(s, pct, s == steps.last)],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          note,
          textAlign: TextAlign.center,
          style: AppType.body3.copyWith(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _row(ProgressStep s, double pct, bool last) {
    final done = pct >= s.end;
    final active = !done && pct >= s.start;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? AppColors.success
                  : active
                  ? AppColors.primary
                  : AppColors.disabled,
            ),
            child: done
                ? AppIcon(AppIcons.check, color: Colors.white, size: 14)
                : active
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                      backgroundColor: Color(0x73FFFFFF),
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              s.label,
              style: AppType.body2.copyWith(
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: done || active
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            done ? '완료' : (active ? (liveText ?? s.live) : ''),
            style: AppType.body3.copyWith(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);
  final double value; // 0~1

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - stroke / 2;
    final arc = Rect.fromCircle(center: center, radius: radius);
    final sweep = math.pi * 2 * value;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFF6F2EF);
    canvas.drawCircle(center, radius, track);

    // 12시 방향에서 시작하도록 돌려서 그린다
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-math.pi / 2);
    canvas.translate(-center.dx, -center.dy);
    if (value > 0) {
      final end = math.max(sweep, 0.001);
      canvas.drawArc(
        arc,
        0,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..shader = SweepGradient(
            endAngle: end,
            colors: const [
              Color(0xFFFFD3B5),
              Color(0xFFFF9A5C),
              Color(0xFFFD6B22),
            ],
          ).createShader(arc),
      );
    }
    // 둥근 끝: 시작은 연한 살구, 끝은 진한 주황 + 은은한 빛
    Offset at(double angle) =>
        center + Offset(math.cos(angle), math.sin(angle)) * radius;
    canvas.drawCircle(
      at(0),
      stroke / 2,
      Paint()..color = const Color(0xFFFFD3B5),
    );
    canvas.drawCircle(
      at(sweep),
      stroke / 2 + 1,
      Paint()
        ..color = const Color(0x8CFD6B22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(
      at(sweep),
      stroke / 2,
      Paint()..color = AppColors.primary,
    );
    canvas.restore();

    // 안쪽 원: 위는 흰색, 아래로 갈수록 아주 연한 살구
    final inner = Rect.fromCircle(center: center, radius: radius - stroke / 2);
    canvas.drawCircle(
      center,
      inner.width / 2,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.44),
          radius: 0.75,
          colors: [Colors.white, Colors.white, Color(0xFFFFF3EA)],
          stops: [0, 0.45, 1],
        ).createShader(inner),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

/// 강아지 두 마리가 돋보기로 사진 액자를 들여다보는 그림.
/// 프로토타입(LoadingSimilar.dc.html)의 SVG를 그대로 옮겼고, 네 덩어리가 따로 살짝 움직인다.
class SniffingDogs extends StatelessWidget {
  const SniffingDogs({super.key, required this.seconds, this.width = 116});
  final double seconds; // 흐른 시간. 움직임 계산에 쓴다.
  final double width;

  static const _frame =
      '<rect x="40" y="6" width="60" height="48" rx="9" fill="#fff" stroke="#FEC4A7" stroke-width="2.5"/>'
      '<circle cx="56" cy="20" r="5" fill="#FFD3B5"/>'
      '<path d="M44 50 L60 33 L71 43 L80 36 L96 50 Z" fill="#FFE1D3"/>';
  static const _dogLeft =
      '<ellipse cx="19" cy="57" rx="7.5" ry="13" transform="rotate(22 19 57)" fill="#C98A5E"/>'
      '<ellipse cx="49" cy="57" rx="7.5" ry="13" transform="rotate(-22 49 57)" fill="#C98A5E"/>'
      '<ellipse cx="34" cy="64" rx="17" ry="15" fill="#F5D6B8"/>'
      '<circle cx="29" cy="60" r="2.4" fill="#1B1D21"/><circle cx="40" cy="60" r="2.4" fill="#1B1D21"/>'
      '<circle cx="29.8" cy="59.2" r="0.8" fill="#fff"/><circle cx="40.8" cy="59.2" r="0.8" fill="#fff"/>'
      '<ellipse cx="34.5" cy="66.5" rx="3.2" ry="2.3" fill="#1B1D21"/>'
      '<circle cx="23.5" cy="67" r="2.6" fill="#FFB4A0" opacity="0.75"/><circle cx="45.5" cy="67" r="2.6" fill="#FFB4A0" opacity="0.75"/>';
  static const _dogRight =
      '<ellipse cx="91" cy="57" rx="7" ry="12" transform="rotate(20 91 57)" fill="#8C6A55"/>'
      '<ellipse cx="121" cy="57" rx="7" ry="12" transform="rotate(-20 121 57)" fill="#8C6A55"/>'
      '<ellipse cx="106" cy="64" rx="17" ry="15" fill="#fff" stroke="#EDE3DA" stroke-width="1.5"/>'
      '<ellipse cx="111" cy="60" rx="6" ry="5" fill="#F1E4D8"/>'
      '<circle cx="100" cy="60" r="2.4" fill="#1B1D21"/><circle cx="111" cy="60" r="2.4" fill="#1B1D21"/>'
      '<circle cx="100.8" cy="59.2" r="0.8" fill="#fff"/><circle cx="111.8" cy="59.2" r="0.8" fill="#fff"/>'
      '<ellipse cx="105.5" cy="66.5" rx="3.2" ry="2.3" fill="#1B1D21"/>'
      '<circle cx="95" cy="67" r="2.6" fill="#FFB4A0" opacity="0.75"/><circle cx="117" cy="67" r="2.6" fill="#FFB4A0" opacity="0.75"/>';
  static const _glass =
      '<line x1="93" y1="45" x2="100" y2="54" stroke="#1B1D21" stroke-width="3.5" stroke-linecap="round"/>'
      '<circle cx="87" cy="38" r="9" fill="#ffffff" fill-opacity="0.55" stroke="#1B1D21" stroke-width="3"/>'
      '<path d="M83 35 q2 -3 5 -3" stroke="#fff" stroke-width="2" fill="none" stroke-linecap="round"/>';

  /// 0 → 1 → 0 을 [period]초마다 부드럽게 오간다
  double _wave(double period, [double delay = 0]) =>
      (1 - math.cos(2 * math.pi * (seconds - delay) / period)) / 2;

  @override
  Widget build(BuildContext context) {
    final scale = width / 140; // 그림 좌표(140×92) → 화면
    Widget layer(String body) => SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 140 92">$body</svg>',
      width: width,
      height: 92 * scale,
    );
    return SizedBox(
      width: width,
      height: 92 * scale,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 액자: 좌우로 2도씩 기울어진다 (3초)
          Transform.rotate(
            angle: (_wave(3) * 4 - 2) * math.pi / 180,
            origin: Offset((70 - 70) * scale, (30 - 46) * scale),
            child: layer(_frame),
          ),
          // 강아지: 위아래로 2.5만큼 까딱 (1.6초, 오른쪽은 0.4초 늦게)
          Transform.translate(
            offset: Offset(0, -2.5 * scale * _wave(1.6)),
            child: layer(_dogLeft),
          ),
          Transform.translate(
            offset: Offset(0, -2.5 * scale * _wave(1.6, 0.4)),
            child: layer(_dogRight),
          ),
          // 돋보기: 왼쪽 위로 살짝 들여다본다 (2.4초)
          Transform.translate(
            offset: Offset(-6 * scale * _wave(2.4), 2 * scale * _wave(2.4)),
            child: layer(_glass),
          ),
        ],
      ),
    );
  }
}
