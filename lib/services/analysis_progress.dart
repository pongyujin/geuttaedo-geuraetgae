import 'dart:math' as math;

/// AI 분석 중 화면의 퍼센트 계산.
/// 서버가 보내는 단계(received → extracting → summarizing)에 맞추고,
/// 단계 안에서는 지난 실행 평균 시간으로 부드럽게 채운다. 100은 화면이 done을 받았을 때만 올린다.
class AnalysisProgress {
  static const starts = [0.0, 15.0, 80.0, 100.0];
  static const _names = ['received', 'extracting', 'summarizing'];

  /// 단계별 평균 시간(초). 분석이 끝날 때마다 고친다.
  static List<double> expected = [2, 9, 0.5];

  /// 단계를 알려주지 않는 옛 서버일 때 쓰는 전체 시간 어림(초)
  static double expectedTotal = 20;

  int stage = 0;
  bool heard = false; // 서버가 단계를 하나라도 알려줬는지
  double _stageAt = 0;
  double percent = 0;
  final _seconds = <int, double>{};

  void onStep(String name, double now) {
    final next = _names.indexOf(name);
    if (next < 0) return;
    heard = true;
    if (next <= stage) return;
    _seconds[stage] = now - _stageAt;
    stage = next;
    _stageAt = now;
    percent = math.max(percent, starts[stage]);
  }

  /// 지금 보여줄 퍼센트. 뒤로 가지 않고, 100에는 닿지 않는다.
  double at(double now) {
    final double value;
    if (!heard && now > expected[0] + 3) {
      value = _estimate(now); // 옛 서버: 시간으로 어림
    } else {
      final from = starts[stage], span = starts[stage + 1] - starts[stage];
      final t = (now - _stageAt) / expected[stage];
      // 평균 시간에 90%까지, 그 뒤로는 천천히 다가가기만 한다
      final part = t <= 1 ? 0.9 * t : 0.9 + 0.08 * (1 - math.exp(1 - t));
      value = from + span * part;
    }
    return percent = math.max(percent, value);
  }

  /// 분석이 끝났을 때: 걸린 시간을 평균에 반영한다
  void finish(double now) {
    expectedTotal = now.clamp(5, 90).toDouble();
    if (!heard) return;
    _seconds[stage] = now - _stageAt;
    _seconds.forEach((i, s) {
      expected[i] = ((expected[i] + s) / 2).clamp(0.2, 60).toDouble();
    });
  }

  static double _estimate(double seconds) {
    if (seconds <= expectedTotal) return 80 * seconds / expectedTotal;
    return 80 + 15 * (1 - math.exp(-(seconds - expectedTotal) / expectedTotal));
  }
}
