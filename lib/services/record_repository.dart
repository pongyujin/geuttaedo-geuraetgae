import '../models/health_record.dart';
import '../models/life_record.dart';

abstract class RecordRepository {
  Future<List<Pet>> loadPets();
  Future<List<HealthRecord>> loadRecords();
  Future<void> savePet(Pet pet);
  Future<HealthRecord> saveRecord(HealthRecord record);
  Future<void> deleteRecord(HealthRecord record);
  Future<void> setDefaultPet(String? id);
  String? get defaultPetId;
  String? takeWarning();

  /// 기기에 남겨 두는 기록의 주인 (로그인한 사람). 없으면 남기지 않는다.
  String? get userKey;
  Future<String> photoUrl(String path);
}

/// 생활 기록(병원 · 약, 먹는 것, 일상, 오늘 컨디션) 저장소.
/// supabase/add_life_records.sql, add_food_daily.sql, add_photos_prevention.sql 의 테이블을 쓴다.
/// 테이블이 아직 없으면 호출이 실패하고, 앱은 그동안 기기에 보관한다.
abstract class LifeRepository {
  Future<List<HospitalVisit>> loadVisits();
  Future<void> saveVisit(HospitalVisit visit);
  Future<void> deleteVisit(String id);

  Future<List<FoodLog>> loadFoods();
  Future<void> saveFood(FoodLog log);
  Future<void> deleteFood(String id);

  Future<List<DailyLog>> loadDailies();
  Future<void> saveDaily(DailyLog log);
  Future<void> deleteDaily(String id);

  /// 예방 일정 (supabase/add_photos_prevention.sql)
  Future<List<Prevention>> loadPreventions();
  Future<void> savePrevention(Prevention p);
  Future<void> deletePrevention(String id);

  /// 약 복용 기록 (supabase/add_medication.sql)
  Future<List<MedDose>> loadDoses();
  Future<void> saveDose(MedDose d);
  Future<void> deleteDose(String id);

  /// 기록에서 뺀 사진을 저장소에서도 지운다
  Future<void> removePhotos(List<String> paths);

  /// "petId|2026-11-11" → 컨디션과 마지막에 남긴 사람
  Future<Map<String, MoodMark>> loadMoods();
  Future<void> saveMood(String petId, DateTime day, Mood mood);
}

/// 하루 컨디션과 그것을 마지막에 남긴 사람 (서버 user_id)
typedef MoodMark = ({Mood mood, String? by});

/// 알림 읽음 표시 (supabase/add_notice_reads.sql). 사람마다 따로 남는다.
/// 알림 목록은 기록에서 계산하므로 저장하지 않는다.
abstract class NoticeReadRepository {
  Future<Set<String>> loadNoticeReads();
  Future<void> saveNoticeReads(Iterable<String> ids);
}
