import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../components/app_icons.dart';
import '../components/photo_reveal.dart';
import '../services/ui_error.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../components/screen_parts.dart';

/// 02_RECORD. 초안만 수정하며 저장 전까지 기존 기록은 건드리지 않습니다.
class RecordFormScreen extends StatefulWidget {
  const RecordFormScreen({
    super.key,
    required this.draft,
    this.editing = false,
  });
  final HealthRecord draft;
  final bool editing;
  @override
  State<RecordFormScreen> createState() => _RecordFormScreenState();
}

class _RecordFormScreenState extends State<RecordFormScreen> {
  late final record = widget.draft.copy();
  late final food = TextEditingController(text: record.food);
  late final memo = TextEditingController(text: record.memo);
  late final String _initial;
  String get _state => [
    record.kind,
    record.date,
    record.meal,
    record.hasPhoto,
    identityHashCode(record.photoBytes),
    food.text.trim(),
    memo.text.trim(),
  ].join('\n');

  @override
  void initState() {
    super.initState();
    _initial = _state;
  }

  @override
  void dispose() {
    food.dispose();
    memo.dispose();
    super.dispose();
  }

  bool busy = false;

  /// 새 기록에서 구토 · 설사 고르기
  void chooseKind(String kind) {
    if (kind == record.kind) return;
    setState(() {
      // 특징은 구토 사진에만 있다
      if (kind != '구토') record.clearFeatures();
      record.kind = kind;
    });
  }

  /// 카메라 / 앨범 중 고르는 시트
  Future<void> choosePhoto() async {
    if (busy) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.white,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Row(
            children: [
              for (final (label, icon, source) in [
                ('카메라로 찍기', AppIcons.camera, ImageSource.camera),
                ('앨범에서 고르기', AppIcons.image, ImageSource.gallery),
              ]) ...[
                if (source == ImageSource.gallery) const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    color: AppColors.fillSoft,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pop(context, source),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 20,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcon(icon, color: AppColors.primary, size: 26),
                            const SizedBox(height: 8),
                            Text(
                              label,
                              style: AppType.h6,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (source != null && mounted) await pickPhoto(source);
  }

  Future<void> pickPhoto(ImageSource source) async {
    setState(() => busy = true);
    try {
      final selected = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
      if (selected == null || !mounted) return;
      final bytes = await selected.readAsBytes();
      if (bytes.length > 10 * 1024 * 1024) {
        throw const FormatException('10MB 이하 사진을 선택해 주세요.');
      }
      String? mime;
      if (bytes.length >= 3 &&
          bytes[0] == 255 &&
          bytes[1] == 216 &&
          bytes[2] == 255) {
        mime = 'image/jpeg';
      }
      if (bytes.length >= 8 &&
          bytes[0] == 137 &&
          bytes[1] == 80 &&
          bytes[2] == 78 &&
          bytes[3] == 71) {
        mime = 'image/png';
      }
      if (bytes.length >= 12 &&
          String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
          String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
        mime = 'image/webp';
      }
      if (mime == null) {
        throw const FormatException('JPG, PNG, WebP 사진을 선택해 주세요.');
      }
      if (mounted) {
        setState(() {
          final hadPhoto = record.hasPhoto;
          record.photoBytes = bytes;
          record.photoMimeType = mime;
          record.hasPhoto = true;
          // 사진 없이 직접 고른 특징은 나중에 사진을 더해도 남긴다
          if (DemoScope.of(context).isCloud &&
              (hadPhoto || !record.featuresConfirmed)) {
            record.clearFeatures();
          }
        });
      }
    } on PlatformException {
      if (mounted) {
        showSaveError(
          context,
          FormatException(
            source == ImageSource.camera
                ? '카메라를 열지 못했어요. 설정에서 카메라 접근을 허용해 주세요.'
                : '사진을 가져오지 못했어요. 설정에서 사진 접근을 허용해 주세요.',
          ),
        );
      }
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// 사진을 AI 분석 화면(퍼센트 진행)으로 넘긴다
  void analyze() {
    if (busy) return;
    if (!record.hasPhoto) {
      showSaveError(context, const FormatException('사진을 먼저 추가해 주세요.'));
      return;
    }
    record.food = food.text.trim();
    record.memo = memo.text.trim();
    Navigator.pushNamed(context, '/analyzing', arguments: record.copy());
  }

  Future<void> chooseDate() async {
    final date = await pickDateTime(context, record.date);
    if (date != null && mounted) setState(() => record.date = date);
  }

  /// 분석 없이 저장 (메모 · 수정 포함)
  Future<void> save() async {
    if (busy) return;
    record.food = food.text.trim();
    record.memo = memo.text.trim();
    final isMemo = record.kind == '메모';
    if (isMemo && record.memo.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('메모를 입력해 주세요.')));
      return;
    }
    // 사진 없이 남긴 새 구토는 특징을 '미확인'으로 시작한다
    if (record.isVomit && !record.hasPhoto && !widget.editing) {
      record.clearFeatures();
    }
    final store = DemoScope.of(context);
    setState(() => busy = true);
    try {
      await store.save(record);
    } catch (error) {
      if (mounted) {
        showSaveError(context, error);
        setState(() => busy = false);
      }
      return;
    }
    if (!mounted) return;
    if (store.lastWarning != null) {
      showSaveError(context, FormatException(store.lastWarning!));
    }
    if (widget.editing) {
      Navigator.pop(context);
    } else {
      Navigator.pushNamedAndRemoveUntil(
        context,
        isMemo ? '/history' : '/detail',
        arguments: isMemo ? null : record.id,
        (route) => route.isFirst,
      );
    }
  }

  @override
  Widget build(BuildContext context) => DiscardGuard(
    listenable: Listenable.merge([food, memo]),
    dirty: () => _state != _initial,
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final isMemo = record.kind == '메모';
    // 버튼 하나만 있는 경우 (구토도 사진을 넣기 전에는 저장만)
    final plain = !record.isVomit || widget.editing || !record.hasPhoto;
    return AppPage(
      title: widget.editing
          ? '기록 수정'
          : isMemo
          ? '메모'
          : '${record.kind} 기록',
      trailing: plain ? null : headerNote('1 / 2'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      gap: 20,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (plain)
            ActionButton(
              busy
                  ? '저장 중…'
                  : widget.editing
                  ? '수정한 내용 저장'
                  : isMemo
                  ? '메모 저장하기'
                  : '${record.kind} 기록 저장하기',
              onPressed: busy ? null : save,
            )
          else ...[
            ActionButton('AI로 사진 분석하기', onPressed: busy ? null : analyze),
            const SizedBox(height: 8),
            ActionButton(
              busy ? '저장 중…' : '분석 없이 기록만 저장하기',
              secondary: true,
              height: 50,
              onPressed: busy ? null : save,
            ),
          ],
        ],
      ),
      children: [
        if (!widget.editing)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isMemo ? '어떤 일이 있었나요?' : '오늘은 어땠나요?',
                style: AppType.h2.copyWith(fontSize: 25, height: 1.3),
              ),
              const SizedBox(height: 4),
              Text(
                isMemo
                    ? '사진 없이 짧게 남겨요'
                    : record.isVomit
                    ? '그때의 상황을 남겨요. 사진은 나중에 더해도 돼요'
                    : '그때의 상황을 남겨요. 사진은 없어도 돼요',
                style: AppType.h6.copyWith(
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        if (!isMemo && !widget.editing)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              fieldLabel('어떤 이상인가요?'),
              Row(
                children: [
                  for (final kind in healthKinds) ...[
                    if (kind != healthKinds.first) const SizedBox(width: 6),
                    Expanded(
                      child: choiceChip(
                        kind,
                        selected: record.kind == kind,
                        expand: true,
                        height: 46,
                        onTap: () => chooseKind(kind),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        if (!isMemo)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              fieldLabel('사진', note: '선택'),
              if (!record.hasPhoto)
                Semantics(
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    onTap: busy ? null : choosePhoto,
                    child: CustomPaint(
                      painter: _DashedBorder(),
                      child: SizedBox(
                        height: 150,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppIcon(
                              AppIcons.camera,
                              color: AppColors.textSecondary,
                              size: 28,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '사진 추가',
                              style: AppType.body2.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            hint(
                              busy
                                  ? '사진을 불러오는 중이에요'
                                  : record.isVomit
                                  ? '넣으면 AI가 특징을 정리해요'
                                  : '카메라 또는 앨범',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else ...[
                // 방금 고른 사진은 맞는지 확인하도록 펼쳐 보여주고, 저장된 사진은 접어 둔다.
                PhotoReveal(
                  key: ObjectKey(record.photoBytes ?? record.photoPath),
                  record: record,
                  initiallyOpen: record.photoBytes != null,
                  height: 180,
                  label: '선택한 사진 보기',
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: textLink(
                    busy ? '사진을 불러오는 중이에요' : '다른 사진 고르기',
                    busy ? null : choosePhoto,
                    bold: true,
                  ),
                ),
              ],
            ],
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            fieldLabel('발생 일시'),
            SurfaceCard(
              radius: AppRadius.md,
              onTap: chooseDate,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${recordDate(record.date)} · ${recordTime(record.date)}',
                      style: AppType.body2,
                    ),
                  ),
                  Text(
                    '바꾸기',
                    style: AppType.h6.copyWith(
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (!isMemo) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              fieldLabel('식사 상태'),
              Row(
                children: [
                  for (final meal in ['공복', '식사 전', '식사 후', '모름']) ...[
                    if (meal != '공복') const SizedBox(width: 6),
                    Expanded(
                      child: choiceChip(
                        meal,
                        selected: record.meal == meal,
                        expand: true,
                        height: 46,
                        onTap: () => setState(() => record.meal = meal),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          TextField(
            controller: food,
            decoration: const InputDecoration(
              labelText: '최근 먹은 음식 또는 사료',
              hintText: '예: 사료 이름',
            ),
          ),
        ],
        TextField(
          controller: memo,
          minLines: 3,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: isMemo ? '메모' : '메모 · 선택',
            alignLabelWithHint: true,
            hintText: '평소와 달랐던 점을 적어 주세요',
          ),
        ),
      ],
    );
  }
}

/// 사진 추가 칸의 점선 테두리
class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          const Radius.circular(AppRadius.card),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFD1D2D3);
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
