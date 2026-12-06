import 'dart:typed_data';

/// 저장된 기록과 화면에서 편집 중인 초안입니다.
/// copy()로 입력 초안을 분리하여 '뒤로'를 누르면 기존 기록이 바뀌지 않습니다.
class HealthRecord {
  HealthRecord({
    required this.id,
    required this.petId,
    required this.date,
    this.kind = '구토',
    this.meal = '공복',
    this.food = '',
    this.memo = '',
    this.hasPhoto = false,
    this.photoPath,
    this.photoBytes,
    this.photoMimeType,
    this.analysis,
    this.featuresConfirmed = false,
    this.color = '노란색 계열',
    this.solid = '있음',
    this.foam = '있음',
    this.red = '없음',
    this.by,
  });
  final String id;

  /// 처음 남긴 사람 (서버 user_id). 이 기기에서 새로 만든 기록은 null.
  String? by;
  final String petId;
  DateTime date;
  String kind, meal, food, memo, color, solid, foam, red;
  bool hasPhoto;

  /// AI 사진 분석 · 관찰 특징 · 비슷한 기록 찾기는 구토 기록에만 쓴다
  bool get isVomit => kind == '구토';
  bool featuresConfirmed;
  Map<String, dynamic>? analysis;
  void clearFeatures() {
    color = solid = foam = red = '미확인';
    analysis = null;
    featuresConfirmed = false;
  }

  /// 기기에 남겨 두는 모양 (오프라인 시작용, 사진 파일은 빼고)
  Map<String, dynamic> toJson() => {
    'id': id,
    'petId': petId,
    'date': date.toIso8601String(),
    'kind': kind,
    'meal': meal,
    'food': food,
    'memo': memo,
    'photoPath': photoPath,
    'analysis': analysis,
    'featuresConfirmed': featuresConfirmed,
    'color': color,
    'solid': solid,
    'foam': foam,
    'red': red,
    'by': by,
  };

  factory HealthRecord.fromJson(Map<String, dynamic> j) => HealthRecord(
    id: j['id'] as String,
    petId: j['petId'] as String,
    date: DateTime.parse(j['date'] as String),
    kind: j['kind'] as String,
    meal: j['meal'] as String,
    food: j['food'] as String,
    memo: j['memo'] as String,
    photoPath: j['photoPath'] as String?,
    hasPhoto: j['photoPath'] != null,
    analysis: j['analysis'] == null
        ? null
        : Map<String, dynamic>.from(j['analysis'] as Map),
    featuresConfirmed: j['featuresConfirmed'] == true,
    color: j['color'] as String,
    solid: j['solid'] as String,
    foam: j['foam'] as String,
    red: j['red'] as String,
    by: j['by'] as String?,
  );

  String? photoPath, photoMimeType;
  Uint8List? photoBytes;
  HealthRecord copy() => HealthRecord(
    id: id,
    petId: petId,
    date: date,
    kind: kind,
    meal: meal,
    food: food,
    memo: memo,
    hasPhoto: hasPhoto,
    photoPath: photoPath,
    photoBytes: photoBytes,
    photoMimeType: photoMimeType,
    analysis: analysis == null ? null : Map<String, dynamic>.from(analysis!),
    featuresConfirmed: featuresConfirmed,
    color: color,
    solid: solid,
    foam: foam,
    red: red,
    by: by,
  );
}

class Pet {
  Pet({
    required this.id,
    this.name = '토리',
    this.breed = '말티푸',
    this.sex = '여아 · 중성화 완료',
    this.birthday = '2025. 04. 06',
    this.weight = '5.6kg',
    this.notes = '슬개골 1~2기',
  });
  final String id;
  String name, breed, sex, birthday, weight, notes;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'breed': breed,
    'sex': sex,
    'birthday': birthday,
    'weight': weight,
    'notes': notes,
  };

  factory Pet.fromJson(Map<String, dynamic> j) => Pet(
    id: j['id'] as String,
    name: j['name'] as String,
    breed: j['breed'] as String,
    sex: j['sex'] as String,
    birthday: j['birthday'] as String,
    weight: j['weight'] as String,
    notes: j['notes'] as String,
  );

  Pet copy() => Pet(
    id: id,
    name: name,
    breed: breed,
    sex: sex,
    birthday: birthday,
    weight: weight,
    notes: notes,
  );
}

/// + 시트 '건강 이상'에서 고를 수 있는 종류
const healthKinds = ['구토', '설사'];

String recordDate(DateTime date) =>
    '${date.year}. ${date.month.toString().padLeft(2, '0')}. ${date.day.toString().padLeft(2, '0')}';
String recordTime(DateTime date) =>
    '${date.hour < 12 ? '오전' : '오후'} ${date.hour % 12 == 0 ? 12 : date.hour % 12}:${date.minute.toString().padLeft(2, '0')}';
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// 생일("2025. 04. 06")로 나이를 "1살 7개월"처럼. 모르면 빈 글자.
String petAge(String birthday, {DateTime? now}) {
  final m = RegExp(r'(\d{4})\D+(\d{1,2})\D+(\d{1,2})').firstMatch(birthday);
  if (m == null) return '';
  final born = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  final today = now ?? DateTime.now();
  var months = (today.year - born.year) * 12 + today.month - born.month;
  if (today.day < born.day) months--;
  if (months < 0) return '';
  final years = months ~/ 12, rest = months % 12;
  if (years == 0) return '$rest개월';
  return rest == 0 ? '$years살' : '$years살 $rest개월';
}

/// 반려견 한 줄 소개: "말티푸 · 여아 · 1살 7개월"
String petLine(Pet pet) => [
  pet.breed,
  pet.sex.split(' · ').first,
  petAge(pet.birthday),
].where((x) => x.trim().isNotEmpty).join(' · ');
