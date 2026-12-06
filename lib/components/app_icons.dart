import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_theme.dart';

/// 프로토타입(design/prototype)의 SVG 아이콘을 그대로 옮긴 것.
/// `currentColor` 자리에 원하는 색이 들어간다.
abstract final class AppIcons {
  static const _paw =
      '<ellipse cx="7" cy="9" rx="2" ry="2.6"/><ellipse cx="12" cy="6.5" rx="2" ry="2.6"/><ellipse cx="17" cy="9" rx="2" ry="2.6"/><path d="M12 11.5c-3 0-5.5 3.2-5.5 5.5 0 1.6 1.3 2.5 2.8 2.5 1.2 0 1.7-.6 2.7-.6s1.5.6 2.7.6c1.5 0 2.8-.9 2.8-2.5 0-2.3-2.5-5.5-5.5-5.5z"/>';

  // ── 채운 아이콘 (상단, 하단바, 빠른 기록) ──
  static const grid =
      '<g fill="currentColor"><rect x="3" y="3" width="8" height="8" rx="2.5"/><rect x="13" y="3" width="8" height="8" rx="2.5"/><rect x="3" y="13" width="8" height="8" rx="2.5"/><rect x="13" y="13" width="8" height="8" rx="2.5"/></g>';
  static const paw = '<g fill="currentColor">$_paw</g>';
  static const bell =
      '<path fill="currentColor" d="M12 3a6 6 0 0 0-6 6v3.6L4.4 15.4A1 1 0 0 0 5.3 17h13.4a1 1 0 0 0 .9-1.6L18 12.6V9a6 6 0 0 0-6-6zM9.5 18.5a2.5 2.5 0 0 0 5 0z"/>';
  static const home =
      '<path fill="currentColor" d="M3.4 10.6l8-6.5a1 1 0 0 1 1.2 0l8 6.5c.25.2.4.5.4.8V19a2 2 0 0 1-2 2h-4v-6h-6v6H5a2 2 0 0 1-2-2v-7.6c0-.3.15-.6.4-.8z"/>';
  static const records =
      '<path fill="currentColor" d="M7 2.5h7.2L19.5 8v11.5A2.5 2.5 0 0 1 17 22H7a2.5 2.5 0 0 1-2.5-2.5v-14A2.5 2.5 0 0 1 7 2.5z"/><path d="M8.5 12.5h7M8.5 16.5h5" stroke="#1B1D21" stroke-width="1.8" stroke-linecap="round"/>';
  static const search =
      '<path fill="currentColor" d="M5 4.5h14A2 2 0 0 1 21 6.5v9a2 2 0 0 1-2 2h-7.6L7 21v-3.5H5a2 2 0 0 1-2-2v-9a2 2 0 0 1 2-2z"/><path d="M8.5 11h.01M12 11h.01M15.5 11h.01" stroke="#1B1D21" stroke-width="2.4" stroke-linecap="round"/>';
  static const plus =
      '<path d="M12 5v14M5 12h14" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"/>';
  static const close =
      '<path d="M6 6l12 12M18 6L6 18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>';
  static const quickHealth =
      '<path d="M3 12h4l2-5 4 10 2-5h6" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>';
  static const quickHospital =
      '<rect x="3.5" y="3.5" width="17" height="17" rx="5" fill="currentColor"/><path d="M12 8v8M8 12h8" stroke="#fff" stroke-width="2.2" stroke-linecap="round"/>';
  static const quickFood =
      '<path d="M4 11h16a8 8 0 0 1-16 0z" fill="currentColor"/><path d="M9 7c0-1.5 1-2 1-3M14 7c0-1.5 1-2 1-3" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>';

  // ── 선 아이콘 (기록 목록, 일정) ──
  static String _line(String body, [double width = 2]) =>
      '<g fill="none" stroke="currentColor" stroke-width="$width" stroke-linecap="round" stroke-linejoin="round">$body</g>';
  static final pulse = _line('<path d="M3 12h4l2-5 4 10 2-5h6"/>');
  static final hospital = _line(
    '<rect x="3.5" y="3.5" width="17" height="17" rx="5"/><path d="M12 8v8M8 12h8"/>',
  );
  static final food = _line(
    '<path d="M4 11h16a8 8 0 0 1-16 0z"/><path d="M9 7c0-1.5 1-2 1-3M14 7c0-1.5 1-2 1-3"/>',
  );
  static final walk = _line(
    '<circle cx="13" cy="4.5" r="1.8"/><path d="M9 21l2.5-6 2.5 2.5V21M8 12l3-4.5 3.5 2L17 13M11.5 7.5L9.5 13"/>',
  );
  static final good = _line(
    '<circle cx="12" cy="12" r="9"/><path d="M8.5 14.5c1 1.3 2.2 2 3.5 2s2.5-.7 3.5-2M9 9.5h.01M15 9.5h.01"/>',
  );
  static final bad = _line(
    '<circle cx="12" cy="12" r="9"/><path d="M8.5 16.5c1-1.3 2.2-2 3.5-2s2.5.7 3.5 2M9 9.5h.01M15 9.5h.01"/>',
  );
  static final weight = _line(
    '<rect x="3.5" y="4" width="17" height="16" rx="4"/><path d="M8.5 10a3.5 3.5 0 0 1 7 0M12 10l1.6-1.6"/>',
  );
  static final groom = _line(
    '<circle cx="6" cy="7" r="2.5"/><circle cx="6" cy="17" r="2.5"/><path d="M8 8.5L20 18M8 15.5L20 6"/>',
  );
  static final memo = _line(
    '<path d="M5 5h14v10l-4 4H5z"/><path d="M9 10h6M9 13h4"/>',
  );
  // ── 화면 공용 선 아이콘 ──
  static final back = _line('<path d="M19 12H5M11 6l-6 6 6 6"/>');
  static final forward = _line('<path d="M5 12h14M13 6l6 6-6 6"/>', 2.2);
  static final chevronRight = _line('<path d="M9 6l6 6-6 6"/>');
  static final chevronLeft = _line('<path d="M15 6l-6 6 6 6"/>');
  static final chevronDown = _line('<path d="M6 9l6 6 6-6"/>');
  static final check = _line('<path d="M5 12.5l4.5 4.5L19 7.5"/>', 3);
  static final checkCircle = _line(
    '<circle cx="12" cy="12" r="9"/><path d="M8 12.5l3 3 5-6"/>',
    2.2,
  );
  static final image = _line(
    '<rect x="3.5" y="5" width="17" height="14" rx="3"/><circle cx="9" cy="10" r="1.6"/><path d="M20 16l-5-5-8 8"/>',
    1.8,
  );
  static final camera = _line(
    '<path d="M4 8h3l2-2.5h6L17 8h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>',
    1.8,
  );
  static final info = _line(
    '<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/>',
  );
  static final magnifier = _line(
    '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/>',
  );
  static final clock = _line(
    '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  );
  static final filter = _line('<path d="M4 6h16M7 12h10M10 18h4"/>', 2.2);
  static final document = _line(
    '<path d="M7 3h7l4 4v14H7z"/><path d="M10 12h5M10 16h5M14 3v4h4"/>',
    1.9,
  );
  static final calendar = _line(
    '<rect x="3.5" y="5" width="17" height="15" rx="3"/><path d="M3.5 10h17M8 3v4M16 3v4"/>',
  );
  static const more =
      '<g fill="currentColor"><circle cx="6" cy="12" r="1.6"/><circle cx="12" cy="12" r="1.6"/><circle cx="18" cy="12" r="1.6"/></g>';
  static final pill = _line(
    '<rect x="4" y="9" width="16" height="6" rx="3" transform="rotate(-45 12 12)"/><path d="M9.2 9.2l5.6 5.6"/>',
    1.8,
  );
  static final bug = _line(
    '<ellipse cx="12" cy="13" rx="4.5" ry="6"/><path d="M12 7V4M8 9L5 7M16 9l3-2M7.5 14H4M16.5 14H20M8 18l-2.5 2M16 18l2.5 2"/>',
  );
  static final syringe = _line(
    '<path d="M14 4l6 6M17 7l-9 9-3 1 1-3 9-9M11 10l3 3M4 20l2-2"/>',
  );
  static final spark = _line(
    '<path d="M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5L18 18M6 18l2.5-2.5M15.5 8.5L18 6"/>',
  );

  /// 예방 일정 · 다가오는 일정 아이콘 (pill / bug / syringe / hospital)
  static String scheduleIcon(String kind) => switch (kind) {
    'pill' => pill,
    'bug' => bug,
    'syringe' => syringe,
    _ => hospitalVisit,
  };
  static final hospitalVisit = _line(
    '<path d="M12 5v14M5 12h14"/><rect x="3" y="3" width="18" height="18" rx="5"/>',
    1.8,
  );
}

/// SVG 아이콘 한 개. [svg]는 AppIcons의 24×24 본문.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.svg, {
    super.key,
    this.color = AppColors.dark,
    this.size = 24,
  });
  final String svg;
  final Color color;
  final double size;

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '${svg.replaceAll('currentColor', _hex(color))}</svg>',
    width: size,
    height: size,
  );
}

/// 종류 아이콘 칸: 연한 바탕의 둥근 네모 + 가운데 선 아이콘 (기록 목록, 일정)
class KindIconBox extends StatelessWidget {
  const KindIconBox({
    super.key,
    required this.icon,
    required this.kind,
    this.size = 40,
    this.iconSize = 22,
  });
  final String icon;
  final RecordKind kind;
  final double size, iconSize;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: kind.tint,
      borderRadius: BorderRadius.circular(AppRadius.input),
    ),
    child: AppIcon(icon, color: kind.color, size: iconSize),
  );
}
