import 'dart:math' as math;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/health_record.dart';
import 'photo_analysis_service.dart';

const embeddingModelId = 'mlx-community/Qwen3-VL-Embedding-2B-4bit';
const embeddingPromptId =
    '15596c256b1bb357a5dedc572c0da862fc603f14f3452c652360503c51063920';

class SimilarMatch {
  SimilarMatch(this.record, this.cosine, this.adjustment);
  final HealthRecord record;
  final double cosine, adjustment;
  double get score => cosine + adjustment;
}

List<double> normalizedVector(dynamic data) {
  if (data is! List ||
      data.length != 2048 ||
      data.any((x) => x is! num || !(x).isFinite)) {
    throw const FormatException('임베딩 결과 형식이 올바르지 않아요.');
  }
  final v = data.map((x) => (x as num).toDouble()).toList();
  final norm = math.sqrt(v.fold<double>(0, (s, x) => s + x * x));
  if (!norm.isFinite || norm < 1e-12) {
    throw const FormatException('비교 벡터가 올바르지 않아요.');
  }
  return v.map((x) => x / norm).toList();
}

double featureAdjustment(HealthRecord q, HealthRecord c) {
  if (!q.featuresConfirmed || !c.featuresConfirmed) return 0;
  double bonus = 0;
  const binary = ['있음', '없음'];
  if (binary.contains(q.red) && binary.contains(c.red)) {
    bonus += q.red == c.red ? 0.02 : -0.02;
  }
  if (colorLabels.containsValue(q.color) &&
      colorLabels.containsValue(c.color) &&
      q.color == c.color) {
    bonus += 0.01;
  }
  if (binary.contains(q.foam) && binary.contains(c.foam) && q.foam == c.foam) {
    bonus += 0.005;
  }
  if (binary.contains(q.solid) &&
      binary.contains(c.solid) &&
      q.solid == c.solid) {
    bonus += 0.005;
  }
  return bonus;
}

/// 색상 우선 규칙 (2026-11-04 실험 color_user 기준)
/// 기준 기록의 특징을 보호자가 확인했다면, 확인된 색이 다른 후보는 제외한다.
/// 특징을 확인하지 않은 후보는 색을 알 수 없으므로 제외하지 않고 보정 없이 비교한다.
/// AI 원본 색만으로는 걸러내지 않는다 (8B가 흰색·투명을 갈색으로 보는 오류가 있음).
bool colorFilterApplies(HealthRecord q) =>
    q.featuresConfirmed && colorLabels.containsValue(q.color);

bool passesColorFilter(HealthRecord q, HealthRecord c) {
  if (!colorFilterApplies(q)) return true;
  if (!c.featuresConfirmed || !colorLabels.containsValue(c.color)) return true;
  return c.color == q.color;
}

List<HealthRecord> pastCandidates(HealthRecord q, List<HealthRecord> records) =>
    records
        .where(
          (c) =>
              c.id != q.id &&
              c.petId == q.petId &&
              c.kind == q.kind &&
              c.photoPath != null &&
              c.date.isBefore(q.date),
        )
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
List<SimilarMatch> rankSimilar(
  HealthRecord q,
  List<HealthRecord> candidates,
  Map<String, List<double>> vectors,
) {
  final query = normalizedVector(vectors[q.id]);
  final matches =
      candidates.where((c) => passesColorFilter(q, c)).map((c) {
        final v = normalizedVector(vectors[c.id]);
        double dot = 0;
        for (var i = 0; i < query.length; i++) {
          dot += query[i] * v[i];
        }
        return SimilarMatch(c, dot.clamp(-1.0, 1.0), featureAdjustment(q, c));
      }).toList()..sort((a, b) {
        final order = b.score.compareTo(a.score);
        return order != 0 ? order : a.record.id.compareTo(b.record.id);
      });
  return matches.take(3).toList();
}

class SimilarityService {
  SimilarityService(this.client, {PhotoAnalysisService? api})
    : api = api ?? PhotoAnalysisService();
  final SupabaseClient client;
  final PhotoAnalysisService api;
  Future<List<SimilarMatch>> search(
    HealthRecord query,
    List<HealthRecord> records, {
    void Function(int, int)? progress,
    bool Function()? cancelled,
  }) async {
    final user = client.auth.currentUser?.id;
    if (user == null) throw const FormatException('로그인이 필요해요.');
    final candidates = pastCandidates(query, records);
    if (candidates.isEmpty) return [];
    final vectors = <String, List<double>>{};
    final all = [query, ...candidates];
    for (var i = 0; i < all.length; i++) {
      if (cancelled?.call() == true || client.auth.currentUser?.id != user) {
        throw const FormatException('검색이 중단됐어요.');
      }
      progress?.call(i, all.length);
      vectors[all[i].id] = await vector(all[i], user);
      progress?.call(i + 1, all.length);
    }
    return rankSimilar(query, candidates, vectors);
  }

  Future<List<double>> vector(HealthRecord record, String user) async {
    final row = await client
        .from('health_records')
        .select('photo_path,image_embedding')
        .eq('id', record.id)
        .single();
    if (row['photo_path'] != record.photoPath || record.photoPath == null) {
      throw const FormatException('사진이 변경됐어요. 기록을 다시 열어 주세요.');
    }
    final stored = row['image_embedding'];
    if (stored is Map &&
        stored['model_id'] == embeddingModelId &&
        stored['prompt_id'] == embeddingPromptId &&
        stored['photo_path'] == record.photoPath) {
      try {
        return normalizedVector(stored['embedding']);
      } on FormatException {
        /* 손상된 캐시는 다시 계산합니다. */
      }
    }
    final output = await api.embed(record);
    if (output['model_id'] != embeddingModelId ||
        output['prompt_id'] != embeddingPromptId ||
        output['dimensions'] != 2048) {
      throw const FormatException('검색 모델 설정이 달라요. 서버 설정을 확인해 주세요.');
    }
    final result = normalizedVector(output['embedding']);
    if (client.auth.currentUser?.id != user) {
      throw const FormatException('로그인이 변경돼 검색을 중단했어요.');
    }
    final updated = await client
        .from('health_records')
        .update({
          'image_embedding': {
            'embedding': result,
            'model_id': embeddingModelId,
            'prompt_id': embeddingPromptId,
            'photo_path': record.photoPath,
          },
        })
        .eq('id', record.id)
        .eq('photo_path', record.photoPath!)
        .select('id')
        .maybeSingle();
    if (updated == null) {
      throw const FormatException('사진이 변경됐어요. 기록을 다시 열어 주세요.');
    }
    return result;
  }
}
