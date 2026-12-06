import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';
import 'record_photo.dart';
import 'screen_parts.dart';

/// 사진은 사용자가 원할 때만 펼친다.
/// 접힌 상태에서는 사진을 아예 불러오지 않는다 (흐림 처리처럼 색·형태가 비치지 않게).
class PhotoReveal extends StatefulWidget {
  const PhotoReveal({
    super.key,
    required this.record,
    this.initiallyOpen = false,
    this.height = 220,
    this.label = '사진 보기',
  });
  final HealthRecord record;
  final bool initiallyOpen;
  final double height;
  final String label;
  @override
  State<PhotoReveal> createState() => _PhotoRevealState();
}

class _PhotoRevealState extends State<PhotoReveal> {
  late bool open = widget.initiallyOpen;

  @override
  void didUpdateWidget(covariant PhotoReveal old) {
    super.didUpdateWidget(old);
    // 다른 기록이 들어오거나 새 사진을 고르면 그 상태를 따른다
    if (old.record.id != widget.record.id ||
        old.initiallyOpen != widget.initiallyOpen) {
      open = widget.initiallyOpen;
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: AppMotion.of(context, AppMotion.page),
    curve: AppMotion.curve,
    alignment: Alignment.topCenter,
    child: open ? _opened() : _closed(),
  );

  Widget _closed() => Semantics(
    button: true,
    label: '${widget.label}, 눌러서 사진 펼치기',
    excludeSemantics: true,
    child: Material(
      color: AppColors.fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: () => setState(() => open = true),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              AppIcon(AppIcons.image, color: AppColors.textSecondary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  style: AppType.body2.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              Text(
                '펼치기',
                style: AppType.body3.copyWith(color: AppColors.primary),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _opened() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      RecordPhoto(record: widget.record, height: widget.height),
      Align(
        alignment: Alignment.centerRight,
        child: textLink(
          '사진 접기',
          () => setState(() => open = false),
          bold: true,
        ),
      ),
    ],
  );
}
