import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';
import 'dark_frame.dart';

/// 상단 왼쪽·오른쪽의 흰 아이콘 버튼 (44×44)
class HeaderIcon extends StatelessWidget {
  const HeaderIcon(this.icon, {super.key, this.tooltip, this.onTap});
  final String icon;
  final String? tooltip;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final box = SizedBox(
      width: 44,
      height: 44,
      child: Center(child: AppIcon(icon, color: AppColors.white, size: 22)),
    );
    if (onTap == null) return ExcludeSemantics(child: box);
    return Tooltip(
      message: tooltip ?? '',
      child: InkResponse(onTap: onTap, radius: 24, child: box),
    );
  }
}

/// 상단 오른쪽의 작은 글자 ("1 / 2" 등)
Widget headerNote(String text) => Padding(
  padding: const EdgeInsets.only(right: 8),
  child: Text(
    text,
    style: AppType.body3.copyWith(color: const Color(0xFFB9BCC2)),
  ),
);

/// 상단 오른쪽의 글자 버튼 ("수정", "+ 추가")
Widget headerAction(
  String text,
  VoidCallback onTap, {
  Color? color,
  double? size,
}) => TextButton(
  onPressed: onTap,
  style: TextButton.styleFrom(
    foregroundColor: color ?? AppColors.white,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    minimumSize: const Size(44, 44),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: AppType.body2.copyWith(
      fontWeight: FontWeight.w500,
      fontSize: size,
    ),
  ),
  child: Text(text, maxLines: 1, softWrap: false),
);

/// 안쪽 화면 공통 틀: 어두운 상단(뒤로 · 제목 · 오른쪽) + 흰 시트 + 아래 고정 버튼.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.footer,
    this.bottom,
    this.showBack = true,
    this.close = false,
    this.onBack,
    this.leading,
    this.gap = 0,
    this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 28),
    this.sheetColor = AppColors.white,
    this.controller,
  });
  final String title;
  final List<Widget> children;
  final Widget? trailing, footer, bottom, leading;
  final bool showBack, close;
  final VoidCallback? onBack;
  final double gap;
  final EdgeInsets padding;
  final Color sheetColor;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => DarkFrame(
    title: Text(title),
    leading:
        leading ??
        (showBack
            ? HeaderIcon(
                close ? AppIcons.close : AppIcons.back,
                tooltip: close ? '닫기' : '뒤로',
                onTap: onBack ?? () => Navigator.maybePop(context),
              )
            : null),
    trailing: trailing,
    footer: footer,
    bottom: bottom,
    gap: gap,
    padding: padding,
    sheetColor: sheetColor,
    controller: controller,
    children: children,
  );
}

/// 테두리 카드 (흰 바탕 + 1px 테두리, 반경 18). 색을 주면 테두리 없는 색 칸.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius = AppRadius.lg,
    this.borderColor,
    this.borderWidth = 1,
  });
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius, borderWidth;
  final Color? borderColor;
  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderColor != null
          ? BorderSide(color: borderColor!, width: borderWidth)
          : color == Colors.white
          ? const BorderSide(color: AppColors.line)
          : BorderSide.none,
    );
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// 주요 버튼(주황) / 보조 버튼(흰 바탕 + 테두리) / 삭제(빨간 글씨)
class ActionButton extends StatelessWidget {
  const ActionButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.secondary = false,
    this.danger = false,
    this.height = 54,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool secondary, danger;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: secondary
            ? Colors.white
            : danger
            ? AppColors.error
            : AppColors.primary,
        foregroundColor: secondary
            ? (danger ? AppColors.error : AppColors.textPrimary)
            : Colors.white,
        disabledBackgroundColor: secondary ? Colors.white : AppColors.disabled,
        disabledForegroundColor: secondary ? AppColors.disabled : Colors.white,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: secondary
              ? const BorderSide(color: AppColors.line)
              : BorderSide.none,
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: secondary
            ? AppType.body2.copyWith(
                fontWeight: FontWeight.w500,
                color: onPressed == null
                    ? AppColors.disabled
                    : danger
                    ? AppColors.error
                    : AppColors.textPrimary,
              )
            : AppType.h5.copyWith(color: Colors.white),
      ),
    ),
  );
}

/// 구역 제목 (18 Bold) + 옆 작은 설명 + 오른쪽 끝 링크
Widget sectionLabel(String text, {String? note, Widget? action}) => Padding(
  padding: EdgeInsets.only(bottom: action == null ? 10 : 2),
  child: Row(
    children: [
      Expanded(
        child: Text.rich(
          TextSpan(
            text: text,
            children: [
              if (note != null)
                TextSpan(
                  text: '  $note',
                  style: AppType.body3.copyWith(color: AppColors.textSecondary),
                ),
            ],
          ),
          style: AppType.h4,
        ),
      ),
      ?action,
    ],
  ),
);

/// 입력칸 위 작은 제목 (15 Bold) + 옆 설명
Widget fieldLabel(String text, {String? note}) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Text(text, style: AppType.body2.copyWith(fontWeight: FontWeight.w700)),
      if (note != null) ...[
        const SizedBox(width: 8),
        Text(
          note,
          style: AppType.body3.copyWith(color: AppColors.textSecondary),
        ),
      ],
    ],
  ),
);

/// 회색 칸 위의 작은 이름표 (12, 회색)
Widget smallLabel(String text) => Padding(
  padding: const EdgeInsets.only(left: 4, bottom: 6),
  child: Text(
    text,
    style: AppType.body3.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: AppColors.textSecondary,
    ),
  ),
);

/// 고르는 칩 (칩 규칙).
/// 입력 화면: 고른 칩 = 연한 살구 바탕 + 주황 글씨 + 얇은 테두리, 안 고른 칩 = 회색.
/// 진한 주황은 화면당 주요 버튼 하나에만 쓰므로 칩을 꽉 채우지 않는다.
/// [filled]는 입력이 아닌 목록 거르기(기록 탭)용: 고른 칩만 진한 주황.
/// [check]가 true면 고른 칩 앞에 체크 표시 (여러 개 고르기용).
Widget choiceChip(
  String label, {
  required bool selected,
  required VoidCallback onTap,
  bool check = false,
  double height = 40,
  bool expand = false,
  bool filled = false,
}) {
  const ink = Color(0xFFE0571A);
  final background = filled
      ? (selected ? AppColors.primary : Colors.white)
      : (selected ? AppColors.primary50 : AppColors.fill);
  final border = filled
      ? (selected ? AppColors.primary : const Color(0xFFD1D2D3))
      : (selected ? AppColors.primary200 : Colors.transparent);
  final foreground = filled
      ? (selected ? Colors.white : AppColors.textPrimary)
      : (selected ? ink : const Color(0xFF3A3D42));
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(
      expand ? AppRadius.input : AppRadius.sm,
    ),
    side: BorderSide(color: border),
  );
  return Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: background,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: expand ? 4 : 16,
              vertical: 6,
            ),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (check && selected) ...[
                  AppIcon(AppIcons.check, color: foreground, size: 15),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppType.h6.copyWith(
                      fontWeight: selected
                          ? FontWeight.w700
                          : (filled ? FontWeight.w400 : FontWeight.w500),
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// 구역 안의 작은 제목 (16 Bold) + 옆 회색 설명 ("· 여러 개 가능")
Widget questionLabel(String text, {String? note}) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Text.rich(
    TextSpan(
      text: text,
      children: [
        if (note != null)
          TextSpan(
            text: ' · $note',
            style: AppType.body3.copyWith(color: AppColors.textSecondary),
          ),
      ],
    ),
    style: AppType.h5,
  ),
);

/// 칩 여러 개를 줄바꿈하며 늘어놓는다. [selected]에 든 것이 고른 칩.
Widget chipWrap(
  List<String> options,
  Set<String> selected,
  ValueChanged<String> onTap, {
  bool check = false,
}) => Wrap(
  spacing: 8,
  runSpacing: 8,
  children: [
    for (final o in options)
      choiceChip(
        o,
        selected: selected.contains(o),
        check: check,
        onTap: () => onTap(o),
      ),
  ],
);

/// 회색 칸 고르기 상자 (날짜 · 시간): 누르면 고르는 창이 뜬다
Widget pickerBox(String label, String value, VoidCallback onTap) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    smallLabel(label),
    Semantics(
      button: true,
      child: Material(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.input),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: AppType.body2.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                AppIcon(
                  AppIcons.chevronDown,
                  color: AppColors.textSecondary,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ],
);

/// 아직 오지 않은 시간이면 지금으로 맞추고 알려준다
DateTime notFuture(BuildContext context, DateTime date) {
  final now = DateTime.now();
  if (!date.isAfter(now)) return date;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('아직 오지 않은 시간이라 지금으로 맞췄어요.')));
  return DateTime(now.year, now.month, now.day, now.hour, now.minute);
}

/// 오늘까지만 고르는 달력. 취소하면 null.
Future<DateTime?> pickPastDate(BuildContext context, DateTime initial) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial.isAfter(now) ? now : initial,
    firstDate: DateTime(2000),
    lastDate: now,
  );
}

/// 입력하던 화면에서 뒤로 갈 때, 바뀐 것이 있으면 정말 나갈지 묻는다.
/// [listenable]은 글자 입력처럼 setState 없이 바뀌는 것.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({
    super.key,
    required this.listenable,
    required this.dirty,
    required this.child,
  });
  final Listenable listenable;
  final bool Function() dirty;
  final Widget child;

  Future<void> _ask(BuildContext context) async {
    final nav = Navigator.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('저장하지 않고 나갈까요?'),
        content: const Text('지금 바꾼 내용은 사라져요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('계속 쓰기'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('나가기', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (leave == true) nav.pop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: listenable,
    child: child,
    builder: (context, child) => PopScope(
      canPop: !dirty(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _ask(context);
      },
      child: child!,
    ),
  );
}

/// 날짜와 시간을 차례로 고른다. 취소하면 null.
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final date = await pickPastDate(context, initial);
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null || !context.mounted) return null;
  return notFuture(
    context,
    DateTime(date.year, date.month, date.day, time.hour, time.minute),
  );
}

/// 금액 입력칸: 숫자만 받아 "45,000" 모양으로 보여준다
class CostField extends StatelessWidget {
  const CostField({
    super.key,
    required this.controller,
    this.label = '금액 · 지출에 자동 합산',
  });
  final TextEditingController controller;
  final String label;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [WonFormatter()],
    style: AppType.h5,
    decoration: InputDecoration(
      labelText: label,
      hintText: '0',
      suffixText: '원',
      suffixStyle: AppType.body2.copyWith(color: AppColors.textSecondary),
    ),
  );

  /// 입력칸 글자에서 금액(원)을 읽는다
  static int read(TextEditingController c) =>
      int.tryParse(c.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
}

class WonFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = int.parse(
      digits.length > 9 ? digits.substring(0, 9) : digits,
    ).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// 접어 둔 선택 칸을 여는 알약 버튼 ("+ 다음 방문일 · 약")
Widget morePill(String label, VoidCallback onTap) => Align(
  alignment: Alignment.centerLeft,
  child: Semantics(
    button: true,
    child: Material(
      color: AppColors.primary50,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppIcon(AppIcons.plus, color: AppColors.primary, size: 16),
              const SizedBox(width: 6),
              Text(label, style: AppType.h6.copyWith(color: AppColors.primary)),
            ],
          ),
        ),
      ),
    ),
  ),
);

/// 화면 안에서 한 번 더 묻는 삭제 칸 (빨간 테두리)
class DeleteConfirm extends StatelessWidget {
  const DeleteConfirm({
    super.key,
    required this.title,
    required this.note,
    required this.onCancel,
    required this.onDelete,
  });
  final String title, note;
  final VoidCallback onCancel, onDelete;
  @override
  Widget build(BuildContext context) => SurfaceCard(
    radius: AppRadius.card,
    borderColor: AppColors.error,
    borderWidth: 1.5,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppType.body2.copyWith(fontWeight: FontWeight.w700)),
        hint(note),
        gap(12),
        Row(
          children: [
            Expanded(
              child: ActionButton(
                '취소',
                secondary: true,
                height: 46,
                onPressed: onCancel,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ActionButton(
                '삭제',
                danger: true,
                height: 46,
                onPressed: onDelete,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// 둘 중 하나 고르기: 회색 바 안에서 고른 칸만 흰 바탕 + 주황 글씨
class SegmentedBar extends StatelessWidget {
  const SegmentedBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.label,
    this.background = AppColors.fill,
  });
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;
  final String? label;
  final Color background;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    container: true,
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: i == selected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: i == selected
                            ? AppColors.primary200
                            : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      options[i],
                      textAlign: TextAlign.center,
                      style: AppType.h6.copyWith(
                        fontWeight: i == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: i == selected
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// 회색 안내 칸 (ⓘ + 글)
class InfoNote extends StatelessWidget {
  const InfoNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.fill,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: AppIcon(
            AppIcons.info,
            color: AppColors.textSecondary,
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppType.body3.copyWith(
              height: 1.6,
              color: const Color(0xFF3A3D42),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 주황 글자 링크
Widget textLink(
  String text,
  VoidCallback? onTap, {
  bool bold = false,
  Color color = AppColors.primary,
  double size = 14,
}) => TextButton(
  onPressed: onTap,
  style: TextButton.styleFrom(
    foregroundColor: color,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    minimumSize: const Size(44, 44),
    textStyle: AppType.h6.copyWith(
      fontSize: size,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
    ),
  ),
  child: Text(text),
);

Widget gap(double height) => SizedBox(height: height);
Widget hint(String text, {TextAlign? align}) => Text(
  text,
  textAlign: align,
  style: AppType.body3.copyWith(color: AppColors.textSecondary),
);

/// 알약 모양 작은 태그
Widget pill(
  String text, {
  Color color = AppColors.fill,
  Color textColor = AppColors.textPrimary,
  Widget? leading,
  bool bold = false,
}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(AppRadius.full),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (leading != null) ...[leading, const SizedBox(width: 6)],
      Flexible(
        child: Text(
          text,
          style: AppType.body3.copyWith(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: textColor,
          ),
        ),
      ),
    ],
  ),
);

/// 사진이 없을 때의 회색 자리
class PhotoPlaceholder extends StatelessWidget {
  const PhotoPlaceholder({
    super.key,
    this.height = 184,
    this.label = '사진',
    this.color = const Color(0xFFEFEFF1),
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
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    // 작은 썸네일에서는 글자를 빼서 넘치지 않게 한다
    child: height >= 90
        ? Text(
            label,
            textAlign: TextAlign.center,
            style: AppType.h6.copyWith(
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
            ),
          )
        : AppIcon(AppIcons.image, color: AppColors.textSecondary, size: 20),
  );
}

/// 빈 화면 문구
class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: AppType.body2.copyWith(color: AppColors.textSecondary),
    ),
  );
}

/// 시트 맨 위 손잡이
Widget sheetHandle() => Center(
  child: Container(
    width: 40,
    height: 5,
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: AppColors.disabled,
      borderRadius: BorderRadius.circular(AppRadius.full),
    ),
  ),
);

Future<void> showDemoInfo(BuildContext context, String text) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('준비 중이에요'),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('확인'),
          ),
        ],
      ),
    );
