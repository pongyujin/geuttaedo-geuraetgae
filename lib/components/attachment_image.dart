import 'package:flutter/material.dart';
import '../models/life_record.dart';
import '../services/attachment_files.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 붙인 사진 한 장. 방금 고른 것 → 기기 보관본 → 서버 사진 순서로 찾고,
/// 사진이 없으면(예시 모드) 종이 모양 자리 표시를 그린다.
class AttachmentImage extends StatefulWidget {
  const AttachmentImage(
    this.attachment, {
    super.key,
    this.height,
    this.fit = BoxFit.cover,
    this.background = const Color(0xFFF1F1F2),
  });
  final Attachment attachment;
  final double? height;
  final BoxFit fit;
  final Color background;

  @override
  State<AttachmentImage> createState() => _AttachmentImageState();
}

class _AttachmentImageState extends State<AttachmentImage> {
  Future<String>? _url;
  String? _path;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(covariant AttachmentImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _load();
  }

  void _load() {
    final path = widget.attachment.path;
    if (path == _path) return;
    _path = path;
    _url = path == null
        ? null
        : DemoScope.of(context).repository?.photoUrl(path);
  }

  Widget _paper() => ColoredBox(
    color: widget.background,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (w, a) in const [(0.8, 0.15), (0.6, 0.12), (0.7, 0.12)])
            FractionallySizedBox(
              widthFactor: w,
              child: Container(
                height: 4,
                margin: const EdgeInsets.only(bottom: 5),
                decoration: BoxDecoration(
                  color: AppColors.dark.withValues(alpha: a),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _sized(Widget child) =>
      SizedBox(height: widget.height, width: double.infinity, child: child);

  @override
  Widget build(BuildContext context) {
    final a = widget.attachment;
    Widget broken(_, _, _) => _paper();
    if (a.bytes != null) {
      return _sized(
        Image.memory(a.bytes!, fit: widget.fit, errorBuilder: broken),
      );
    }
    final file = a.file == null ? null : AttachmentFiles.fileOf(a.file!);
    if (file != null) {
      return _sized(Image.file(file, fit: widget.fit, errorBuilder: broken));
    }
    if (_url == null) return _sized(_paper());
    return _sized(
      FutureBuilder<String>(
        future: _url,
        builder: (context, snap) {
          if (snap.hasError) return _paper();
          if (!snap.hasData) {
            return ColoredBox(
              color: widget.background,
              child: const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          return Image.network(
            snap.data!,
            fit: widget.fit,
            errorBuilder: broken,
          );
        },
      ),
    );
  }
}
