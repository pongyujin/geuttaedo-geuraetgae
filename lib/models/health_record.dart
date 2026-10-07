/// 서버 대신 화면 사이에 전달하는 시연용 기록입니다.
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
    this.color = '노란색 계열',
    this.solid = '있음',
    this.foam = '있음',
    this.red = '없음',
  });
  final String id;
  final String petId;
  DateTime date;
  String kind, meal, food, memo, color, solid, foam, red;
  bool hasPhoto;
  HealthRecord copy() => HealthRecord(
    id: id,
    petId: petId,
    date: date,
    kind: kind,
    meal: meal,
    food: food,
    memo: memo,
    hasPhoto: hasPhoto,
    color: color,
    solid: solid,
    foam: foam,
    red: red,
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

String recordDate(DateTime date) =>
    '${date.year}. ${date.month.toString().padLeft(2, '0')}. ${date.day.toString().padLeft(2, '0')}';
String recordTime(DateTime date) =>
    '${date.hour < 12 ? '오전' : '오후'} ${date.hour % 12 == 0 ? 12 : date.hour % 12}:${date.minute.toString().padLeft(2, '0')}';
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
