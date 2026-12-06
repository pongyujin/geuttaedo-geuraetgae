import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import '../models/life_record.dart';

/// 아직 서버에 못 올린 사진을 이 기기에 보관하는 곳.
/// 앱을 다시 깔면 폴더 경로가 바뀌므로 기록에는 파일 이름만 적고, 경로는 여기서 붙인다.
abstract final class AttachmentFiles {
  static Directory? _dir;

  /// 앱 시작 때 한 번. 테스트에서는 부르지 않아 사진은 메모리에만 있다.
  static Future<void> init() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/attachments');
      if (!await dir.exists()) await dir.create(recursive: true);
      _dir = dir;
    } catch (_) {
      _dir = null;
    }
  }

  static File? fileOf(String name) =>
      _dir == null ? null : File('${_dir!.path}/$name');

  /// 사진을 기기에 적고 파일 이름을 돌려준다 (못 적으면 null)
  static Future<String?> save(String id, Uint8List bytes) async {
    final file = fileOf('$id.jpg');
    if (file == null) return null;
    try {
      await file.writeAsBytes(bytes, flush: true);
      return '$id.jpg';
    } catch (_) {
      return null;
    }
  }

  /// 올릴 사진의 내용: 방금 고른 것 → 기기 파일 순서
  static Future<Uint8List?> read(Attachment a) async {
    if (a.bytes != null) return a.bytes;
    final file = a.file == null ? null : fileOf(a.file!);
    if (file == null || !await file.exists()) return null;
    return file.readAsBytes();
  }

  static Future<void> remove(String? name) async {
    if (name == null) return;
    try {
      await fileOf(name)?.delete();
    } catch (_) {}
  }
}
