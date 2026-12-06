import 'package:flutter/material.dart';
import '../components/progress_view.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../services/analysis_progress.dart';
import '../services/photo_analysis_service.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';

/// 8-1 AI 분석 중 (design/prototype/LoadingAI.dc.html)
/// 서버가 보내는 단계에 퍼센트를 맞춘다([AnalysisProgress]). 옛 서버면 시간으로 어림한다.
/// 분석이 끝나면 100%로 올린 뒤 결과 화면으로 넘어간다.
class AnalyzingScreen extends StatefulWidget {
  const AnalyzingScreen({super.key, required this.draft});
  final HealthRecord draft;

  @override
  State<AnalyzingScreen> createState() => _AnalyzingScreenState();
}

class _AnalyzingScreenState extends State<AnalyzingScreen>
    with SingleTickerProviderStateMixin {
  static const steps = [
    ProgressStep('사진 보내는 중', 0, 15, '사진을 보내고 있어요'),
    ProgressStep('특징 살펴보는 중', 15, 80, '사진을 살펴보고 있어요', '색 · 거품 확인'),
    ProgressStep('결과 정리하는 중', 80, 100, '결과를 정리하고 있어요', '거의 다 됐어요'),
  ];

  late final ticker = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 10),
  );
  late final HealthRecord result = widget.draft.copy();
  bool started = false, saving = false;
  double percent = 0;
  var progress = AnalysisProgress();
  double? finishFrom; // 분석이 끝난 순간의 퍼센트
  Duration? finishAt;
  String? error;

  @override
  void initState() {
    super.initState();
    ticker.addListener(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      _run();
    }
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  Duration get _elapsed => ticker.lastElapsedDuration ?? Duration.zero;

  double get _seconds => _elapsed.inMilliseconds / 1000;

  void _tick() {
    if (finishAt != null) {
      // 끝난 뒤 0.6초 동안 100%까지 채운다
      final t = ((_elapsed - finishAt!).inMilliseconds / 600).clamp(0.0, 1.0);
      setState(() => percent = finishFrom! + (100 - finishFrom!) * t);
      if (t >= 1) {
        ticker.stop();
        Navigator.pushReplacementNamed(context, '/analysis', arguments: result);
      }
      return;
    }
    setState(() => percent = progress.at(_seconds));
  }

  Future<void> _run() async {
    final cloud = DemoScope.of(context).isCloud;
    setState(() {
      error = null;
      percent = 0;
      progress = AnalysisProgress();
      finishAt = null;
    });
    ticker
      ..reset()
      ..forward();
    try {
      // 예시 모드에서는 서버 없이 미리 채워진 값을 그대로 보여준다
      if (cloud) {
        await PhotoAnalysisService().analyze(
          result,
          onStep: (step) {
            if (mounted) progress.onStep(step, _seconds);
          },
        );
      }
      if (!mounted) return;
      if (cloud) progress.finish(_seconds);
      finishFrom = percent;
      finishAt = _elapsed;
    } catch (e) {
      if (!mounted) return;
      ticker.stop();
      setState(() => error = errorMessage(e));
    }
  }

  /// 분석을 기다리지 않고 기록만 저장
  Future<void> _saveOnly() async {
    if (saving) return;
    final store = DemoScope.of(context);
    setState(() => saving = true);
    ticker.stop();
    try {
      await store.save(widget.draft);
      if (!mounted) return;
      if (store.lastWarning != null) {
        showSaveError(context, FormatException(store.lastWarning!));
      }
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/detail',
        (route) => route.isFirst,
        arguments: widget.draft.id,
      );
    } catch (e) {
      if (!mounted) return;
      showSaveError(context, e);
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final left = (AnalysisProgress.expectedTotal - _seconds).round();
    return AppPage(
      title: 'AI 사진 분석 중',
      close: true,
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 20),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (error != null) ...[
            ActionButton('다시 시도', onPressed: saving ? null : _run),
            const SizedBox(height: 8),
          ],
          ActionButton(
            saving ? '저장 중…' : '분석 없이 기록만 저장하기',
            secondary: true,
            onPressed: saving || finishAt != null ? null : _saveOnly,
          ),
        ],
      ),
      children: [
        ProgressView(
          percent: percent,
          steps: steps,
          semanticLabel: 'AI 사진 분석',
          doneHeadline: '분석이 끝났어요',
          eta: left > 0 ? '약 $left초 남음' : '조금만 더 기다려 주세요',
          subtitle: '맥북 AI 서버가 사진에서 색 · 거품 · 고형물 · 붉은 영역을 살펴보고 있어요',
          note: '끝나면 바로 결과를 보여드려요 · 남은 시간은 어림값이에요',
        ),
        if (error != null) ...[
          gap(16),
          SurfaceCard(
            borderColor: const Color(0xFFFF3D00),
            borderWidth: 1.5,
            child: Text(error!),
          ),
        ],
      ],
    );
  }
}
