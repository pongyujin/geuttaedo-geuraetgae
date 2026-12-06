/// 같은 반려견을 함께 돌보는 가족 한 사람 (supabase/add_family.sql 의 pet_members)
class PetMember {
  const PetMember({required this.petId, required this.userId, this.name = ''});
  final String petId, userId;
  final String name; // 가족 안에서 보이는 이름 (엄마, 아빠 …). 비어 있을 수 있다.

  Map<String, dynamic> toJson() => {
    'petId': petId,
    'userId': userId,
    'name': name,
  };
  factory PetMember.fromJson(Map<String, dynamic> j) => PetMember(
    petId: j['petId'] as String,
    userId: j['userId'] as String,
    name: j['name'] as String? ?? '',
  );
}

/// 가족 공유: 초대 코드로 같은 반려견의 기록을 함께 보고 남긴다. 가족은 모두 같은 권한이다.
abstract class FamilyRepository {
  Future<List<PetMember>> loadMembers();

  /// 8자리 초대 코드 (3일 동안 쓸 수 있다)
  Future<String> createInvite(String petId);

  /// 코드로 가족이 된다. 그 반려견의 id를 돌려준다.
  Future<String> joinPet(String code, String name);

  /// 내 이름을 모든 반려견 가족에서 바꾼다
  Future<void> setMyName(String name);

  /// 가족에서 뺀다 (나 자신이면 나가기)
  Future<void> removeMember(String petId, String userId);

  /// 가족이 기록을 남기거나 고치면 [onChange]에 바뀐 표 이름을 알려 준다 (실시간).
  /// 돌려받은 함수를 부르면 그만 듣는다.
  void Function() watchChanges(void Function(String table) onChange);
}

/// 가족이 함께 쓰는 표 (실시간으로 듣는 표, supabase/add_realtime.sql)
const familyTables = [
  'pets',
  'pet_members',
  'health_records',
  'hospital_visits',
  'food_logs',
  'daily_logs',
  'preventions',
  'daily_conditions',
  'medication_doses',
];

/// 'ABCD2345' → 'ABCD-2345'
String inviteCodeText(String code) {
  final c = code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return c.length == 8 ? '${c.substring(0, 4)}-${c.substring(4)}' : c;
}
