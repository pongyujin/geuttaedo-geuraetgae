import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';
import 'screen_parts.dart';

/// 관찰 특징 공통 부품 — 4칸 줄, 한 줄씩 목록, 색 견본, 선택 시트.
/// 저장값(노란색 계열 등)은 그대로 두고 화면 표시만 짧게 바꾼다.

/// 색 선택지. 저장값은 photo_analysis_service.dart의 colorLabels와 같다.
const colorChoices = [
  '노란색 계열',
  '갈색 계열',
  '흰색·투명 계열',
  '붉은색·분홍색 계열',
  '초록색 계열',
  '기타',
];

/// 예전 분석 화면에 있던 별칭. 이 값으로 저장된 기록도 그대로 보여준다.
const legacyWhite = '흰색 계열';

String colorShort(String value) => value.replaceAll(' 계열', '');

bool _isWhite(String v) => v == '흰색·투명 계열' || v == legacyWhite;

Color? _swatch(String v) => switch (v) {
  '노란색 계열' => const Color(0xFFE5C565),
  '갈색 계열' => const Color(0xFF8B6446),
  '흰색·투명 계열' || legacyWhite => Colors.white,
  '붉은색·분홍색 계열' => const Color(0xFFC9726E),
  '초록색 계열' => const Color(0xFF8FA65E),
  '기타' => const Color(0xFFB8B4AA),
  _ => null, // 미확인
};

/// 실제 색 견본. 흰색·투명은 바탕과 구분되게 테두리와 사선을 넣는다.
class ColorSwatchDot extends StatelessWidget {
  const ColorSwatchDot(this.value, {super.key, this.size = 22});
  final String value;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = _swatch(value);
    if (c == null) {
      return SizedBox(width: size, height: size);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD1D2D3)),
      ),
      child: _isWhite(value) ? CustomPaint(painter: _SlashPainter()) : null,
    );
  }
}

class _SlashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.muted.withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(size.width * 0.22, size.height * 0.78),
      Offset(size.width * 0.78, size.height * 0.22),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 누르면 살짝 작아지는 반응 (약 150ms, 0.97배). 동작 줄이기 설정이면 꺼진다.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.label});
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;
  void _set(bool v) {
    if (widget.onTap != null && down != v) setState(() => down = v);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: widget.onTap != null,
    label: widget.label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: down ? 0.97 : 1,
        duration: AppMotion.of(context, AppMotion.press),
        curve: AppMotion.curve,
        child: widget.child,
      ),
    ),
  );
}

/// 관찰 특징 네 가지를 한 줄에 4칸으로 (상세 화면). 칸을 누르면 고칠 수 있다.
class FeatureStrip extends StatelessWidget {
  const FeatureStrip({super.key, required this.record, this.onEdit});
  final HealthRecord record;
  final void Function(String field)? onEdit;

  @override
  Widget build(BuildContext context) {
    Widget cell(
      String field,
      String label,
      String value, {
      bool color = false,
    }) {
      final unknown = value == '미확인';
      return Expanded(
        child: Pressable(
          onTap: onEdit == null ? null : () => onEdit!(field),
          label: '$label $value${onEdit == null ? '' : ', 눌러서 수정'}',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 14),
            child: Column(
              children: [
                Text(
                  label,
                  style: AppType.body3.copyWith(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (color && !unknown) ...[
                      ColorSwatchDot(record.color, size: 12),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        value,
                        textAlign: TextAlign.center,
                        style: AppType.h5.copyWith(
                          fontWeight: unknown
                              ? FontWeight.w500
                              : FontWeight.w700,
                          color: unknown
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget line() => Container(
      width: 1,
      margin: const EdgeInsets.symmetric(vertical: 14),
      color: AppColors.line,
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.fillSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cell('color', '색상', colorShort(record.color), color: true),
            line(),
            cell('foam', '거품', record.foam),
            line(),
            cell('solid', '고형물', record.solid),
            line(),
            cell('red', '붉은 영역', record.red),
          ],
        ),
      ),
    );
  }
}

/// 관찰 특징을 한 줄씩 (분석 결과 화면). 틀린 줄만 눌러서 고친다.
class FeatureList extends StatelessWidget {
  const FeatureList({super.key, required this.record, this.onEdit});
  final HealthRecord record;
  final void Function(String field)? onEdit;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('color', '색상', colorShort(record.color)),
      ('foam', '거품', record.foam),
      ('solid', '고형물', record.solid),
      ('red', '붉은 영역', record.red),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.fillSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        children: [
          for (final (field, label, value) in rows)
            Pressable(
              onTap: onEdit == null ? null : () => onEdit!(field),
              label: '$label $value${onEdit == null ? '' : ', 눌러서 수정'}',
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                decoration: BoxDecoration(
                  border: field == 'red'
                      ? null
                      : const Border(bottom: BorderSide(color: AppColors.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: AppType.body2.copyWith(
                          color: const Color(0xFF3A3D42),
                        ),
                      ),
                    ),
                    if (field == 'color' && value != '미확인') ...[
                      ColorSwatchDot(record.color, size: 14),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      value,
                      style: AppType.h5.copyWith(
                        color: value == '미확인'
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    AppIcon(
                      AppIcons.chevronRight,
                      color: const Color(0xFFA4A5A6),
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 시트 안의 선택 칸
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: '$label${selected ? ', 선택됨' : ''}',
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? AppColors.primary50 : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.line,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Expanded(
            child: Text(
              label,
              style: AppType.body2.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<String?> _sheet(
  BuildContext context, {
  required String title,
  required String description,
  required String current,
  required List<String> options,
  String Function(String)? display,
  Widget Function(String)? leading,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  backgroundColor: Colors.white,
  barrierColor: const Color(0x611B1D21),
  builder: (sheet) {
    // 현재값이 선택지에 있으면 미리 선택. 미확인이면 아무것도 선택하지 않는다.
    String? picked = options.contains(current) ? current : null;
    return StatefulBuilder(
      builder: (context, setSheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sheetHandle(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: AppType.h4.copyWith(fontSize: 20, height: 1.35),
                    ),
                  ),
                  IconButton(
                    tooltip: '닫기',
                    onPressed: () => Navigator.pop(sheet),
                    icon: const AppIcon(AppIcons.close, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: AppType.h6.copyWith(
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, box) {
                  final w = (box.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final o in options)
                        SizedBox(
                          width: w,
                          child: _ChoiceTile(
                            label: display?.call(o) ?? o,
                            leading: leading?.call(o),
                            selected: picked == o,
                            onTap: () => setSheet(() => picked = o),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              ActionButton(
                '이 값으로 바꾸기',
                onPressed: picked == null
                    ? null
                    : () => Navigator.pop(sheet, picked),
              ),
            ],
          ),
        ),
      ),
    );
  },
);

/// 색 선택 시트. 예전 별칭(흰색 계열)으로 저장된 기록이면 그 값도 선택지에 남긴다.
Future<String?> showColorSheet(BuildContext context, String current) => _sheet(
  context,
  title: '어떤 색에 가까운가요?',
  description: '사진에서 가장 넓게 보이는 색을 골라요',
  current: current,
  options: [...colorChoices, if (current == legacyWhite) legacyWhite],
  display: colorShort,
  leading: (o) => ColorSwatchDot(o, size: 18),
);

/// 있음/없음 시트 (거품·고형물·붉은 영역)
Future<String?> showPresenceSheet(
  BuildContext context, {
  required String title,
  required String description,
  required String current,
}) => _sheet(
  context,
  title: title,
  description: description,
  current: current,
  options: const ['있음', '없음'],
);

/// 특징 하나를 시트로 고르고 새 값을 돌려준다. 취소하면 null.
Future<String?> pickFeature(
  BuildContext context,
  HealthRecord r,
  String field,
) => switch (field) {
  'color' => showColorSheet(context, r.color),
  'foam' => showPresenceSheet(
    context,
    title: '거품이 보이나요?',
    description: '여러 개의 거품이나 거품층이 보이면 있음',
    current: r.foam,
  ),
  'solid' => showPresenceSheet(
    context,
    title: '고형물이 보이나요?',
    description: '사료 알갱이나 덩어리가 분명히 보일 때만 있음',
    current: r.solid,
  ),
  _ => showPresenceSheet(
    context,
    title: '붉은 영역이 보이나요?',
    description: '사진 속 붉은색 부분이에요. 출혈 판단이 아니에요',
    current: r.red,
  ),
};

/// 고른 값을 해당 항목에만 반영한다. 다른 특징·메모는 건드리지 않는다.
void applyFeature(HealthRecord r, String field, String value) {
  switch (field) {
    case 'color':
      r.color = value;
    case 'foam':
      r.foam = value;
    case 'solid':
      r.solid = value;
    default:
      r.red = value;
  }
}

/// 목록에 쓰는 짧은 제목: "공복 구토", "식사 후 구토", 메모는 첫 줄
String recordTitle(HealthRecord r) {
  if (r.kind == '메모') {
    final first = r.memo.split('\n').first.trim();
    return first.isEmpty ? '메모' : first;
  }
  return switch (r.meal) {
    '공복' => '공복 ${r.kind}',
    '식사 전' => '식사 전 ${r.kind}',
    '식사 후' || '식후' => '식사 후 ${r.kind}',
    _ => '${r.kind} 기록',
  };
}

/// 특징을 한 줄로: "노란색 · 거품 있음" (확인된 것만)
String featureLine(HealthRecord r) => [
  if (r.color != '미확인') colorShort(r.color),
  if (r.foam == '있음') '거품 있음',
  if (r.solid == '있음') '고형물 있음',
  if (r.red == '있음') '붉은 영역 있음',
].join(' · ');
