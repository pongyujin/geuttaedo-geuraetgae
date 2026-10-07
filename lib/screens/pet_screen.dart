import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../components/screen_parts.dart';

/// 07_PET. 반려견 선택·등록·프로필 수정도 메모리 안에서만 시연합니다.
class PetScreen extends StatelessWidget {
  const PetScreen({super.key});
  Future<void> editor(BuildContext context, {Pet? pet}) async {
    final store = DemoScope.of(context);
    final result = await showDialog<Pet>(
      context: context,
      builder: (_) => _PetEditor(pet: pet),
    );
    if (result != null) store.savePet(result);
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final pet = store.pet;
    return AppPage(
      title: '반려견 관리',
      trailing: TextButton(
        onPressed: () => editor(context),
        child: const Text('+ 추가'),
      ),
      children: [
        if (store.pets.length > 1) ...[
          DropdownButtonFormField<String>(
            initialValue: pet.id,
            key: ValueKey(pet.id),
            decoration: const InputDecoration(labelText: '반려견 선택'),
            items: store.pets
                .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name)))
                .toList(),
            onChanged: (id) {
              if (id != null) store.selectPet(id);
            },
          ),
          gap(16),
        ],
        SurfaceCard(
          color: AppColors.sage,
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: AppColors.cream,
                    child: Image.asset(
                      'assets/images/dog.png',
                      width: 38,
                      height: 38,
                      semanticLabel: '반려견 프로필',
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pet.name,
                          style: AppTheme.text(
                            24,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        gap(8),
                        Text(
                          '${pet.breed} · ${pet.sex.split(' · ').first}',
                          style: AppTheme.text(12, color: Colors.white),
                        ),
                        gap(8),
                        Text(
                          '${pet.birthday} 출생',
                          style: AppTheme.text(11, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              gap(16),
              Wrap(
                spacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (store.defaultPetId == pet.id)
                    pill('대표 반려견', color: AppColors.cream),
                  TextButton(
                    onPressed: () => editor(context, pet: pet),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    child: const Text('프로필 수정 ›'),
                  ),
                ],
              ),
            ],
          ),
        ),
        gap(32),
        sectionLabel('기본 정보'),
        SurfaceCard(
          child: Column(
            children: [
              _row('이름', pet.name),
              const Divider(height: 26),
              _row('품종', pet.breed),
              const Divider(height: 26),
              _row('성별', pet.sex),
              const Divider(height: 26),
              _row('체중', pet.weight),
              const Divider(height: 26),
              _row('특이사항', pet.notes),
            ],
          ),
        ),
        gap(30),
        sectionLabel('기록 설정'),
        SurfaceCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '기본 기록 반려견',
                      style: AppTheme.text(12, weight: FontWeight.w500),
                    ),
                    gap(6),
                    hint('기록할 때 ${pet.name}를 자동 선택해요.'),
                  ],
                ),
              ),
              Switch(
                value: store.defaultPetId == pet.id,
                onChanged: store.setDefault,
              ),
            ],
          ),
        ),
        gap(20),
        SurfaceCard(
          onTap: () => editor(context),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.pink,
                child: Icon(Icons.add, size: 18, color: AppColors.sage),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text('새 반려견 등록하기', style: AppTheme.text(13))),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
        gap(26),
        Center(child: hint('반려견별 건강 기록은 서로 구분되어 저장됩니다.')),
      ],
    );
  }

  Widget _row(String label, String value) => Row(
    children: [
      Text(label, style: AppTheme.text(11, color: AppColors.muted)),
      const SizedBox(width: 16),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: AppTheme.text(12),
        ),
      ),
    ],
  );
}

/// 다이얼로그가 닫힐 때 컨트롤러도 해제합니다. 취소하면 원본은 유지됩니다.
class _PetEditor extends StatefulWidget {
  const _PetEditor({this.pet});
  final Pet? pet;
  @override
  State<_PetEditor> createState() => _PetEditorState();
}

class _PetEditorState extends State<_PetEditor> {
  final form = GlobalKey<FormState>();
  late final draft =
      widget.pet?.copy() ??
      Pet(
        id: 'pet-${DateTime.now().microsecondsSinceEpoch}',
        name: '',
        breed: '',
        sex: '',
        birthday: '',
        weight: '',
        notes: '',
      );
  late final fields = [
    draft.name,
    draft.breed,
    draft.sex,
    draft.birthday,
    draft.weight,
    draft.notes,
  ].map((s) => TextEditingController(text: s)).toList();
  @override
  void dispose() {
    for (final c in fields) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.pet == null ? '새 반려견 등록' : '프로필 수정'),
    content: SizedBox(
      width: 320,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < fields.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: fields[i],
                    decoration: InputDecoration(
                      labelText: [
                        '이름',
                        '품종',
                        '성별 / 중성화',
                        '생일 (YYYY. MM. DD)',
                        '체중',
                        '특이사항',
                      ][i],
                    ),
                    validator: i == 0
                        ? (text) => text == null || text.trim().isEmpty
                              ? '이름을 입력해 주세요.'
                              : null
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('취소'),
      ),
      TextButton(
        onPressed: () {
          if (!form.currentState!.validate()) return;
          draft.name = fields[0].text.trim();
          draft.breed = fields[1].text.trim();
          draft.sex = fields[2].text.trim();
          draft.birthday = fields[3].text.trim();
          draft.weight = fields[4].text.trim();
          draft.notes = fields[5].text.trim();
          Navigator.pop(context, draft);
        },
        child: const Text('저장'),
      ),
    ],
  );
}
