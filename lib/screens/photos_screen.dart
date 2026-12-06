import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../components/app_icons.dart';
import '../components/attachment_image.dart';
import '../components/screen_parts.dart';
import '../models/life_record.dart';
import '../services/attachment_files.dart';
import '../theme/app_theme.dart';

/// 사진 붙이기 화면에 넘기는 것
class PhotosArgs {
  const PhotosArgs({
    required this.photos,
    this.title = '결과지 · 영수증',
    this.kinds = const ['결과지', '영수증', '기타'],
    this.accent = RecordKind.hospital,
    this.note =
        "사진은 기록 안에 접힌 채로 저장돼요. 병원 제출용 요약에서 '사진 크게 넣기'를 켜면 결과지가 같이 들어가요.",
  });
  final List<Attachment> photos;
  final String title;
  final List<String> kinds; // 첫 번째가 기본 종류이자 색을 입히는 종류
  final RecordKind accent;
  final String note;
}

/// 3-1 결과지 · 영수증 (design/prototype/Photos.dc.html)
/// 카메라 / 앨범 → 붙인 사진 3열 격자 → 누르면 종류 바꾸기 · 빼기 → 'N장 붙이기'.
/// 먹는 것 기록의 '사진 · 금액'도 이 화면을 쓴다. 고친 목록을 돌려준다.
class PhotosScreen extends StatefulWidget {
  const PhotosScreen({super.key, required this.args});
  final PhotosArgs args;
  @override
  State<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends State<PhotosScreen> {
  late final List<Attachment> list = [
    for (final p in widget.args.photos) p.copy(),
  ];
  late int? sel = list.isEmpty ? null : 0;
  bool busy = false;
  late final String _initial;
  String get _state => jsonEncode([for (final a in list) a.toJson()]);

  @override
  void initState() {
    super.initState();
    _initial = _state;
  }

  Future<void> _add(ImageSource source) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final picker = ImagePicker();
      final picked = source == ImageSource.camera
          ? [
              ?await picker.pickImage(
                source: source,
                maxWidth: 2048,
                maxHeight: 2048,
                imageQuality: 85,
              ),
            ]
          : await picker.pickMultiImage(
              maxWidth: 2048,
              maxHeight: 2048,
              imageQuality: 85,
              limit: 10,
            );
      for (final x in picked) {
        final bytes = await x.readAsBytes();
        final id = const Uuid().v4();
        list.add(
          Attachment(
            id: id,
            kind: widget.args.kinds.first,
            bytes: bytes,
            file: await AttachmentFiles.save(id, bytes),
          ),
        );
      }
      if (picked.isNotEmpty && mounted) setState(() => sel = list.length - 1);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? '카메라를 열지 못했어요. 설정에서 카메라 접근을 허용해 주세요.'
                  : '사진을 가져오지 못했어요. 설정에서 사진 접근을 허용해 주세요.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _remove() {
    final i = sel;
    if (i == null) return;
    setState(() {
      list.removeAt(i);
      sel = list.isEmpty ? null : (i >= list.length ? list.length - 1 : i);
    });
  }

  Widget _source(String label, String icon, ImageSource source) => Expanded(
    child: Semantics(
      button: true,
      child: Material(
        color: AppColors.fillSoft,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: busy ? null : () => _add(source),
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(icon, color: AppColors.primary, size: 24),
                const SizedBox(height: 6),
                Text(label, style: AppType.h6, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _tile(int i) {
    final a = list[i];
    final main = a.kind == widget.args.kinds.first;
    final on = sel == i;
    return Semantics(
      button: true,
      selected: on,
      label: '${a.kind} 사진 ${i + 1}',
      child: GestureDetector(
        onTap: () => setState(() => sel = i),
        child: Container(
          height: 104,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: on ? AppColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AttachmentImage(
                  a,
                  background: main
                      ? widget.args.accent.tint
                      : const Color(0xFFF1F1F2),
                ),
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      a.kind,
                      style: AppType.body3.copyWith(
                        fontSize: 11,
                        height: 16 / 11,
                        fontWeight: FontWeight.w700,
                        color: main
                            ? widget.args.accent.color
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DiscardGuard(
    listenable: const AlwaysStoppedAnimation(0),
    dirty: () => _state != _initial,
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final i = sel;
    final kinds = widget.args.kinds;
    return AppPage(
      title: widget.args.title,
      gap: 22,
      footer: ActionButton(
        list.isEmpty ? '사진 없이 돌아가기' : '사진 ${list.length}장 붙이기',
        onPressed: () => Navigator.pop(context, list),
      ),
      children: [
        Row(
          children: [
            _source('카메라로 찍기', AppIcons.camera, ImageSource.camera),
            const SizedBox(width: 10),
            _source('앨범에서 고르기', AppIcons.image, ImageSource.gallery),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: '붙인 사진 ',
                      children: [
                        TextSpan(
                          text: '${list.length}장',
                          style: const TextStyle(color: AppColors.primary),
                        ),
                      ],
                    ),
                    style: AppType.h5,
                  ),
                ),
                if (list.isNotEmpty)
                  Text(
                    '눌러서 종류 바꾸기',
                    style: AppType.body3.copyWith(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (list.isEmpty)
              Container(
                height: 104,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.fillSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: hint('아직 붙인 사진이 없어요'),
              )
            else
              GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                mainAxisExtent: 104,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                children: [for (var n = 0; n < list.length; n++) _tile(n)],
              ),
          ],
        ),
        if (i != null && i < list.length)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.fillSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '사진 ${i + 1} · 어떤 사진인가요?',
                  style: AppType.body3.copyWith(
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedBar(
                  label: '사진 종류',
                  background: const Color(0xFFEDEDED),
                  options: kinds,
                  selected: kinds.indexOf(list[i].kind),
                  onChanged: (k) => setState(() => list[i].kind = kinds[k]),
                ),
                const SizedBox(height: 4),
                textLink('이 사진 빼기', _remove, color: AppColors.error, size: 13),
              ],
            ),
          ),
        Text(
          widget.args.note,
          style: AppType.body3.copyWith(
            fontSize: 12,
            height: 1.6,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
