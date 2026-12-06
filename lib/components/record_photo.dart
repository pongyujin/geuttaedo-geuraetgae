import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import 'screen_parts.dart';
import '../theme/app_theme.dart';

class RecordPhoto extends StatefulWidget {
  const RecordPhoto({super.key, required this.record, this.height = 184});
  final HealthRecord record;
  final double height;
  @override
  State<RecordPhoto> createState() => _RecordPhotoState();
}

class _RecordPhotoState extends State<RecordPhoto> {
  Future<String>? _url;
  String? _path;
  Object? _repository;
  void _load() {
    final repository = DemoScope.of(context).repository;
    if (_path != widget.record.photoPath || _repository != repository) {
      _path = widget.record.photoPath;
      _repository = repository;
      _url = _path == null ? null : repository?.photoUrl(_path!);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(covariant RecordPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    _load();
  }

  Widget failed() => Container(
    height: widget.height,
    alignment: Alignment.center,
    color: const Color(0xFFEFEFF1),
    child: TextButton.icon(
      onPressed: () {
        setState(() {
          _path = null;
          _load();
        });
      },
      icon: const Icon(Icons.refresh),
      label: const Text('사진 다시 불러오기'),
    ),
  );
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.card),
    child: widget.record.photoBytes != null
        ? Image.memory(
            widget.record.photoBytes!,
            height: widget.height,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => failed(),
          )
        : _url == null
        ? PhotoPlaceholder(
            height: widget.height,
            label: widget.record.hasPhoto ? '사진 (예시에서는 비워둠)' : '사진 없음',
          )
        : FutureBuilder<String>(
            future: _url,
            builder: (context, snapshot) {
              if (snapshot.hasError) return failed();
              if (!snapshot.hasData) {
                return SizedBox(
                  height: widget.height,
                  child: const Center(child: CircularProgressIndicator()),
                );
              }
              return Image.network(
                snapshot.data!,
                height: widget.height,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => failed(),
              );
            },
          ),
  );
}
