import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'attachment_files.dart';
import 'package:uuid/uuid.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import 'family_repository.dart';
import 'record_repository.dart';

class SupabaseRecordRepository
    implements
        RecordRepository,
        LifeRepository,
        FamilyRepository,
        NoticeReadRepository {
  SupabaseRecordRepository(this.client);
  final SupabaseClient client;
  static const bucket = 'record-photos';
  String? _warning;
  String get userId =>
      client.auth.currentUser?.id ?? (throw StateError('로그인이 필요해요.'));
  @override
  String? get defaultPetId =>
      client.auth.currentUser?.userMetadata?['default_pet_id'] as String?;
  @override
  String? get userKey => client.auth.currentUser?.id;
  @override
  String? takeWarning() {
    final value = _warning;
    _warning = null;
    return value;
  }

  @override
  Future<List<Pet>> loadPets() async {
    final rows = await client.from('pets').select().order('created_at');
    return rows
        .map(
          (row) => Pet(
            id: row['id'] as String,
            name: row['name'] as String,
            breed: row['breed'] as String? ?? '',
            sex: row['sex'] as String? ?? '',
            birthday: (row['birthday'] as String? ?? '').replaceAll('-', '. '),
            weight: row['weight_kg'] == null ? '' : '${row['weight_kg']}kg',
            notes: row['notes'] as String? ?? '',
          ),
        )
        .toList();
  }

  @override
  Future<List<HealthRecord>> loadRecords() async {
    final rows = await client
        .from('health_records')
        .select()
        .order('occurred_at', ascending: false);
    return rows
        .map(
          (row) => HealthRecord(
            id: row['id'] as String,
            petId: row['pet_id'] as String,
            by: row['user_id'] as String?,
            date: DateTime.parse(row['occurred_at'] as String).toLocal(),
            kind: row['kind'] as String,
            meal: row['meal_status'] as String? ?? '모름',
            food: row['food'] as String? ?? '',
            memo: row['memo'] as String? ?? '',
            photoPath: row['photo_path'] as String?,
            hasPhoto: row['photo_path'] != null,
            color: row['observation']?['color'] as String? ?? '미확인',
            solid: row['observation']?['solid'] as String? ?? '미확인',
            foam: row['observation']?['foam'] as String? ?? '미확인',
            red: row['observation']?['red_area'] as String? ?? '미확인',
            featuresConfirmed: row['observation']?['confirmed'] == true,
            analysis: row['observation']?['ai'] == null
                ? null
                : Map<String, dynamic>.from(row['observation']['ai'] as Map),
          ),
        )
        .toList();
  }

  @override
  Future<void> savePet(Pet pet) async {
    String? birthday;
    if (pet.birthday.trim().isNotEmpty) {
      final parts = RegExp(
        r'^(\d{4})[.\-/]\s*(\d{1,2})[.\-/]\s*(\d{1,2})$',
      ).firstMatch(pet.birthday.trim());
      if (parts == null) {
        throw const FormatException('생일은 YYYY. MM. DD 형식으로 입력해 주세요.');
      }
      final y = int.parse(parts[1]!);
      final m = int.parse(parts[2]!);
      final d = int.parse(parts[3]!);
      final date = DateTime(y, m, d);
      if (date.year != y ||
          date.month != m ||
          date.day != d ||
          date.isAfter(DateTime.now())) {
        throw const FormatException('올바른 생일을 입력해 주세요.');
      }
      birthday =
          '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
    }
    double? weight;
    if (pet.weight.trim().isNotEmpty) {
      weight = double.tryParse(pet.weight.replaceAll('kg', '').trim());
      if (weight == null || !weight.isFinite || weight <= 0) {
        throw const FormatException('체중은 0보다 큰 숫자로 입력해 주세요.');
      }
    }
    await client
        .from('pets')
        .upsert({
          'id': pet.id,
          'user_id': userId,
          'name': pet.name,
          'breed': pet.breed,
          'sex': pet.sex,
          'birthday': birthday,
          'weight_kg': weight,
          'notes': pet.notes,
        })
        .select('id')
        .single();
  }

  @override
  Future<void> setDefaultPet(String? id) async {
    await client.auth.updateUser(UserAttributes(data: {'default_pet_id': id}));
  }

  Future<void> _removePhoto(String path) async {
    try {
      await client.storage.from(bucket).remove([path]);
    } catch (_) {
      _warning = '기록은 반영됐지만 이전 사진 정리가 실패했어요. 저장소 점검이 필요해요.';
    }
  }

  @override
  Future<HealthRecord> saveRecord(HealthRecord record) async {
    final saved = record.copy();
    String? uploaded;
    if (record.photoBytes != null) {
      final mime = record.photoMimeType;
      final extension = {
        'image/jpeg': 'jpg',
        'image/png': 'png',
        'image/webp': 'webp',
      }[mime];
      if (extension == null || record.photoBytes!.length > 10 * 1024 * 1024) {
        throw const FormatException('10MB 이하 JPG, PNG, WebP 사진을 선택해 주세요.');
      }
      uploaded = '$userId/${record.id}/${const Uuid().v4()}.$extension';
      await client.storage
          .from(bucket)
          .uploadBinary(
            uploaded,
            record.photoBytes!,
            fileOptions: FileOptions(contentType: mime, upsert: false),
          );
      saved.photoPath = uploaded;
    }
    try {
      await client
          .from('health_records')
          .upsert({
            'id': record.id,
            'user_id': userId,
            'pet_id': record.petId,
            'kind': record.kind,
            'occurred_at': record.date.toUtc().toIso8601String(),
            'meal_status': record.meal,
            'food': record.food,
            'memo': record.memo,
            'photo_path': saved.photoPath,
            if (uploaded != null) 'image_embedding': null,
            'observation': record.featuresConfirmed
                ? {
                    'color': record.color,
                    'solid': record.solid,
                    'foam': record.foam,
                    'red_area': record.red,
                    'confirmed': true,
                    'ai': record.analysis,
                  }
                : null,
          })
          .select('id')
          .single();
    } catch (_) {
      if (uploaded == null) rethrow;
      // 응답이 끊겨도 DB에는 반영됐을 수 있으므로 확인 전 사진을 지우지 않습니다.
      bool? persisted;
      try {
        final row = await client
            .from('health_records')
            .select('photo_path')
            .eq('id', record.id)
            .maybeSingle();
        persisted = row?['photo_path'] == uploaded;
      } catch (_) {
        // 확인도 실패하면 재시도를 위해 초안을 유지하고 업로드 파일을 보존합니다.
      }
      if (persisted != true) {
        if (persisted == false) await _removePhoto(uploaded);
        rethrow;
      }
    }
    if (uploaded != null &&
        record.photoPath != null &&
        uploaded != record.photoPath) {
      await _removePhoto(record.photoPath!);
    }
    saved.photoBytes = null;
    saved.hasPhoto = saved.photoPath != null;
    return saved;
  }

  @override
  Future<void> deleteRecord(HealthRecord record) async {
    await client
        .from('health_records')
        .delete()
        .eq('id', record.id)
        .select('id')
        .single();
    if (record.photoPath != null) await _removePhoto(record.photoPath!);
  }

  @override
  Future<String> photoUrl(String path) =>
      client.storage.from(bucket).createSignedUrl(path, 3600);

  // ── 생활 기록 (supabase/add_life_records.sql) ──
  static String _day(DateTime d) => dayKey(d);

  @override
  Future<List<HospitalVisit>> loadVisits() async {
    final rows = await client
        .from('hospital_visits')
        .select()
        .order('visited_at', ascending: false);
    return rows
        .map(
          (row) => HospitalVisit(
            id: row['id'] as String,
            petId: row['pet_id'] as String,
            by: row['user_id'] as String?,
            date: DateTime.parse(row['visited_at'] as String).toLocal(),
            clinic: row['clinic'] as String? ?? '',
            reason: row['reason'] as String? ?? '',
            tests: (row['tests'] as List? ?? const []).cast<String>(),
            memo: row['memo'] as String? ?? '',
            cost: (row['cost'] as num? ?? 0).toInt(),
            nextVisit: row['next_visit'] == null
                ? null
                : DateTime.parse(row['next_visit'] as String),
            medicine: row['medicine'] as String? ?? '',
            photos: Attachment.listFrom(row['photos']),
            medTrack: row['med_track'] as bool? ?? false,
            medStart: row['med_start'] == null
                ? null
                : DateTime.parse(row['med_start'] as String),
            medDays: (row['med_days'] as num?)?.toInt(),
            medTimes: (row['med_times'] as List? ?? const []).cast<String>(),
          ),
        )
        .toList();
  }

  @override
  Future<void> saveVisit(HospitalVisit visit) async {
    await _uploadPhotos('visit-${visit.id}', visit.photos);
    await client
        .from('hospital_visits')
        .upsert({
          'id': visit.id,
          'user_id': userId,
          'pet_id': visit.petId,
          'visited_at': visit.date.toUtc().toIso8601String(),
          'clinic': visit.clinic,
          'reason': visit.reason,
          'tests': visit.tests,
          'memo': visit.memo,
          'cost': visit.cost,
          'next_visit': visit.nextVisit == null ? null : _day(visit.nextVisit!),
          'medicine': visit.medicine,
          // 복용 관리 칸(add_medication.sql)이 아직 없어도 약 이름만 남긴 기록은 저장되게
          if (visit.medTrack) ...{
            'med_track': true,
            'med_start': visit.medStart == null ? null : _day(visit.medStart!),
            'med_days': visit.medDays,
            'med_times': visit.medTimes,
          } else if (_medColumns) ...{
            'med_track': false,
          },
          // 사진 칸(add_photos_prevention.sql)이 아직 없어도 사진 없는 기록은 저장되게
          if (visit.photos.isNotEmpty)
            'photos': [for (final p in visit.photos) p.toRemote()],
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id')
        .single();
    await _dropLocalFiles(visit.photos);
  }

  @override
  Future<void> deleteVisit(String id) async {
    await client.from('hospital_visits').delete().eq('id', id);
  }

  @override
  Future<Map<String, MoodMark>> loadMoods() async {
    final rows = await client
        .from('daily_conditions')
        .select('pet_id, day, mood, user_id');
    final names = Mood.values.asNameMap();
    return {
      for (final row in rows)
        if (names[row['mood']] != null)
          '${row['pet_id']}|${row['day']}': (
            mood: names[row['mood']]!,
            by: row['user_id'] as String?,
          ),
    };
  }

  @override
  Future<void> saveMood(String petId, DateTime day, Mood mood) async {
    await client.from('daily_conditions').upsert({
      'pet_id': petId,
      'day': _day(day),
      'user_id': userId,
      'mood': mood.name,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  // ── 먹는 것 · 일상 (supabase/add_food_daily.sql) ──
  @override
  Future<List<FoodLog>> loadFoods() async {
    final rows = await client
        .from('food_logs')
        .select()
        .order('occurred_at', ascending: false);
    return rows
        .map(
          (row) => FoodLog(
            id: row['id'] as String,
            petId: row['pet_id'] as String,
            date: DateTime.parse(row['occurred_at'] as String).toLocal(),
            by: row['user_id'] as String?,
            type: row['type'] as String,
            fromFood: row['from_food'] as String? ?? '',
            toFood: row['to_food'] as String? ?? '',
            way: row['way'] as String? ?? '',
            snack: row['snack'] as String? ?? '',
            amount: row['amount'] as String? ?? '',
            what: row['what'] as String? ?? '',
            watch: row['watch'] as bool? ?? false,
            memo: row['memo'] as String? ?? '',
            cost: (row['cost'] as num? ?? 0).toInt(),
            photos: Attachment.listFrom(row['photos']),
          ),
        )
        .toList();
  }

  @override
  Future<void> saveFood(FoodLog log) async {
    await _uploadPhotos('food-${log.id}', log.photos);
    await client
        .from('food_logs')
        .upsert({
          'id': log.id,
          'user_id': userId,
          'pet_id': log.petId,
          'occurred_at': log.date.toUtc().toIso8601String(),
          'type': log.type,
          'from_food': log.fromFood,
          'to_food': log.toFood,
          'way': log.way,
          'snack': log.snack,
          'amount': log.amount,
          'what': log.what,
          'watch': log.watch,
          'memo': log.memo,
          'cost': log.cost,
          if (log.photos.isNotEmpty)
            'photos': [for (final p in log.photos) p.toRemote()],
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id')
        .single();
    await _dropLocalFiles(log.photos);
  }

  @override
  Future<void> deleteFood(String id) async {
    await client.from('food_logs').delete().eq('id', id);
  }

  @override
  Future<List<DailyLog>> loadDailies() async {
    final rows = await client
        .from('daily_logs')
        .select()
        .order('occurred_at', ascending: false);
    return rows
        .map(
          (row) => DailyLog(
            id: row['id'] as String,
            petId: row['pet_id'] as String,
            date: DateTime.parse(row['occurred_at'] as String).toLocal(),
            by: row['user_id'] as String?,
            type: row['type'] as String,
            minutes: (row['minutes'] as num? ?? 0).toInt(),
            walkMood: row['walk_mood'] as String? ?? '',
            potty: (row['potty'] as List? ?? const []).cast<String>(),
            weightKg: (row['weight_kg'] as num? ?? 0).toDouble(),
            place: row['place'] as String? ?? '',
            groomItems: (row['groom_items'] as List? ?? const [])
                .cast<String>(),
            groomWhere: row['groom_where'] as String? ?? '',
            cost: (row['cost'] as num? ?? 0).toInt(),
            title: row['title'] as String? ?? '',
            memo: row['memo'] as String? ?? '',
          ),
        )
        .toList();
  }

  @override
  Future<void> saveDaily(DailyLog log) async {
    await client
        .from('daily_logs')
        .upsert({
          'id': log.id,
          'user_id': userId,
          'pet_id': log.petId,
          'occurred_at': log.date.toUtc().toIso8601String(),
          'type': log.type,
          'minutes': log.type == DailyLog.walk ? log.minutes : null,
          'walk_mood': log.walkMood,
          'potty': log.potty,
          'weight_kg': log.type == DailyLog.weight ? log.weightKg : null,
          'place': log.place,
          'groom_items': log.groomItems,
          'groom_where': log.groomWhere,
          'cost': log.cost,
          'title': log.title,
          'memo': log.memo,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id')
        .single();
  }

  @override
  Future<void> deleteDaily(String id) async {
    await client.from('daily_logs').delete().eq('id', id);
  }

  // ── 사진 (결과지 · 영수증, 먹는 것 사진) ──
  /// 아직 안 올린 사진을 저장소에 올리고 경로를 적는다. 하나라도 실패하면 예외 → 기기에 보관.
  Future<void> _uploadPhotos(String folder, List<Attachment> photos) async {
    for (final a in photos) {
      if (a.path != null) continue;
      final bytes = await AttachmentFiles.read(a);
      if (bytes == null) continue; // 내용을 잃은 사진은 건너뜀
      final png = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
      final path = '$userId/$folder/${a.id}.${png ? 'png' : 'jpg'}';
      await client.storage
          .from(bucket)
          .uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: FileOptions(
              contentType: png ? 'image/png' : 'image/jpeg',
              upsert: true,
            ),
          );
      a.path = path;
    }
  }

  /// 서버에 저장이 끝난 사진은 기기 보관본을 지운다
  Future<void> _dropLocalFiles(List<Attachment> photos) async {
    for (final a in photos) {
      if (a.path != null && a.file != null) {
        await AttachmentFiles.remove(a.file);
        a.file = null;
      }
    }
  }

  @override
  Future<void> removePhotos(List<String> paths) async {
    if (paths.isEmpty) return;
    await client.storage.from(bucket).remove(paths);
  }

  // ── 약 복용 (supabase/add_medication.sql) ──
  bool _medColumns = false; // 복용 표를 읽어 봤으면 병원 기록에도 칸이 있다

  @override
  Future<List<MedDose>> loadDoses() async {
    final rows = await client.from('medication_doses').select().order('given_at');
    _medColumns = true;
    return rows
        .map(
          (row) => MedDose(
            id: row['id'] as String,
            petId: row['pet_id'] as String,
            visitId: row['visit_id'] as String,
            day: DateTime.parse(row['day'] as String),
            slot: row['slot'] as String,
            givenAt: DateTime.parse(row['given_at'] as String).toLocal(),
            by: row['user_id'] as String?,
          ),
        )
        .toList();
  }

  @override
  Future<void> saveDose(MedDose d) async {
    await client
        .from('medication_doses')
        .upsert({
          'id': d.id,
          'user_id': userId,
          'pet_id': d.petId,
          'visit_id': d.visitId,
          'day': _day(d.day),
          'slot': d.slot,
          'given_at': d.givenAt.toUtc().toIso8601String(),
        })
        .select('id')
        .single();
  }

  @override
  Future<void> deleteDose(String id) async {
    await client.from('medication_doses').delete().eq('id', id);
  }

  // ── 예방 일정 (supabase/add_photos_prevention.sql) ──
  @override
  Future<List<Prevention>> loadPreventions() async {
    final rows = await client.from('preventions').select().order('next_date');
    return rows
        .map(
          (row) => Prevention(
            id: row['id'] as String,
            petId: row['pet_id'] as String,
            name: row['name'] as String? ?? '',
            next: DateTime.parse(row['next_date'] as String),
            cycle: row['cycle'] as String? ?? '매달',
            last: row['last_date'] == null
                ? null
                : DateTime.parse(row['last_date'] as String),
            remind: row['remind'] as String? ?? '하루 전',
            done: row['done'] as bool? ?? false,
            by: row['user_id'] as String?,
          ),
        )
        .toList();
  }

  @override
  Future<void> savePrevention(Prevention p) async {
    await client
        .from('preventions')
        .upsert({
          'id': p.id,
          'user_id': userId,
          'pet_id': p.petId,
          'name': p.name,
          'next_date': _day(p.next),
          'cycle': p.cycle,
          'last_date': p.last == null ? null : _day(p.last!),
          'remind': p.remind,
          'done': p.done,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select('id')
        .single();
  }

  @override
  Future<void> deletePrevention(String id) async {
    await client.from('preventions').delete().eq('id', id);
  }

  // ── 가족 공유 (supabase/add_family.sql) ──
  @override
  Future<List<PetMember>> loadMembers() async {
    final rows = await client
        .from('pet_members')
        .select('pet_id, user_id, name')
        .order('joined_at');
    return [
      for (final row in rows)
        PetMember(
          petId: row['pet_id'] as String,
          userId: row['user_id'] as String,
          name: row['name'] as String? ?? '',
        ),
    ];
  }

  @override
  Future<String> createInvite(String petId) async =>
      await client.rpc('create_pet_invite', params: {'p_pet': petId}) as String;

  @override
  Future<String> joinPet(String code, String name) async =>
      await client.rpc('join_pet', params: {'p_code': code, 'p_name': name})
          as String;

  @override
  Future<void> setMyName(String name) async {
    await client
        .from('pet_members')
        .update({'name': name})
        .eq('user_id', userId);
  }

  @override
  Future<void> removeMember(String petId, String userId) async {
    await client
        .from('pet_members')
        .delete()
        .eq('pet_id', petId)
        .eq('user_id', userId)
        .select('pet_id')
        .single();
  }

  @override
  void Function() watchChanges(void Function(String table) onChange) {
    final channel = client.channel('family-${userKey ?? 'guest'}');
    for (final table in familyTables) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onChange(table),
      );
    }
    channel.subscribe();
    return () => client.removeChannel(channel).ignore();
  }

  // ── 알림 읽음 (supabase/add_notice_reads.sql) ──
  @override
  Future<Set<String>> loadNoticeReads() async {
    final rows = await client.from('notice_reads').select('notice_id');
    return {for (final row in rows) row['notice_id'] as String};
  }

  @override
  Future<void> saveNoticeReads(Iterable<String> ids) async {
    final me = userId;
    await client
        .from('notice_reads')
        .upsert(
          [
            for (final id in ids) {'user_id': me, 'notice_id': id},
          ],
          onConflict: 'user_id,notice_id',
          ignoreDuplicates: true,
        );
  }
}
