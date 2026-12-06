import 'package:flutter/material.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import 'profile_screen.dart';

/// 12 반려견 관리 (design/prototype/Pets.dc.html)
/// 지금 보는 반려견 고르기 + 그 반려견의 프로필 수정. 오른쪽 위 "+ 추가"로 새로 등록.
class PetScreen extends StatefulWidget {
  const PetScreen({super.key});
  @override
  State<PetScreen> createState() => _PetScreenState();
}

class _PetScreenState extends State<PetScreen> {
  static const sexes = ['여아', '남아'];
  static const neuters = ['했어요', '안 했어요', '모름'];

  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final breed = TextEditingController();
  final birthday = TextEditingController();
  final weight = TextEditingController();
  final notes = TextEditingController();
  String? editingId; // 지금 폼에 올라와 있는 반려견
  bool adding = false, busy = false;
  int sex = 0, neuter = 2;
  String? error;

  @override
  void dispose() {
    for (final c in [name, breed, birthday, weight, notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = DemoScope.of(context);
    if (!adding && editingId != store.selectedPetId) _fill(store.pet);
  }

  void _fill(Pet? pet) {
    editingId = pet?.id;
    name.text = pet?.name ?? '';
    breed.text = pet?.breed ?? '';
    birthday.text = pet?.birthday ?? '';
    weight.text = pet?.weight ?? '';
    notes.text = pet?.notes ?? '';
    final s = pet?.sex ?? '';
    sex = s.contains('남') ? 1 : 0;
    neuter = s.contains('안') || s.contains('미완')
        ? 1
        : s.contains('중성화')
        ? 0
        : 2;
    error = null;
  }

  Future<void> _select(DemoStore store, Pet pet) async {
    setState(() {
      adding = false;
      _fill(pet);
    });
    store.selectPet(pet.id);
    // 다음에 앱을 열어도 이 반려견이 먼저 보이게 한다
    try {
      await store.setDefault(true);
    } catch (e) {
      if (mounted) showSaveError(context, e);
    }
  }

  Future<void> _save(DemoStore store) async {
    if (busy || !form.currentState!.validate()) return;
    final base = adding ? null : store.pet;
    final pet = Pet(
      id: base?.id ?? store.newPetId(),
      name: name.text.trim(),
      breed: breed.text.trim(),
      sex: [
        sexes[sex],
        if (neuter == 0) '중성화 완료',
        if (neuter == 1) '중성화 안 함',
      ].join(' · '),
      birthday: birthday.text.trim(),
      weight: weight.text.trim(),
      notes: notes.text.trim(),
    );
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await store.savePet(pet);
      if (!mounted) return;
      setState(() {
        adding = false;
        editingId = pet.id;
        busy = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${pet.name} 프로필을 저장했어요.')));
    } catch (e) {
      if (mounted) {
        setState(() {
          error = errorMessage(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    return AppPage(
      title: '반려견 관리',
      trailing: headerAction(
        '+ 추가',
        () => setState(() {
          adding = true;
          _fill(null);
        }),
        color: AppColors.primary,
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      gap: 18,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '지금 보는 반려견',
                style: AppType.h5.copyWith(fontSize: 17),
              ),
            ),
            for (final p in store.pets) ...[
              if (p != store.pets.first) const SizedBox(height: 8),
              _petRow(store, p, !adding && p.id == store.selectedPetId),
            ],
          ],
        ),
        SurfaceCard(
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  adding ? '새 반려견 등록' : '${store.pet.name} 프로필',
                  style: AppType.h5.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: name,
                  enabled: !busy,
                  decoration: const InputDecoration(labelText: '이름'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? '이름을 입력해 주세요.' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: breed,
                  enabled: !busy,
                  decoration: const InputDecoration(labelText: '견종'),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: birthday,
                        enabled: !busy,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(
                          labelText: '생일',
                          hintText: '2025. 04. 06',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: weight,
                        enabled: !busy,
                        decoration: const InputDecoration(
                          labelText: '체중',
                          hintText: '5.6kg',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                smallLabel('성별'),
                SegmentedBar(
                  label: '성별',
                  options: sexes,
                  selected: sex,
                  onChanged: (i) => setState(() => sex = i),
                ),
                const SizedBox(height: 12),
                smallLabel('중성화'),
                SegmentedBar(
                  label: '중성화',
                  options: neuters,
                  selected: neuter,
                  onChanged: (i) => setState(() => neuter = i),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: notes,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    labelText: '특이사항',
                    hintText: '예: 슬개골 1~2기',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    error!,
                    style: AppType.body3.copyWith(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 14),
                ActionButton(
                  busy ? '저장 중…' : '저장',
                  height: 52,
                  onPressed: busy ? null : () => _save(store),
                ),
              ],
            ),
          ),
        ),
        hint('반려견마다 기록이 따로 저장돼요', align: TextAlign.center),
      ],
    );
  }

  Widget _petRow(DemoStore store, Pet p, bool on) {
    final count = store.records.where((r) => r.petId == p.id).length;
    return Semantics(
      button: true,
      selected: on,
      child: SurfaceCard(
        radius: AppRadius.card,
        borderColor: on ? AppColors.primary : AppColors.line,
        borderWidth: on ? 1.5 : 1,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => _select(store, p),
        child: Row(
          children: [
            PetAvatar(p.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: AppType.h5),
                  hint(
                    [
                      p.breed,
                      petAge(p.birthday),
                      '기록 $count개',
                    ].where((x) => x.trim().isNotEmpty).join(' · '),
                  ),
                ],
              ),
            ),
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: on ? AppColors.primary : const Color(0xFFD1D2D3),
                  width: 2,
                ),
              ),
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? AppColors.primary : Colors.transparent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
