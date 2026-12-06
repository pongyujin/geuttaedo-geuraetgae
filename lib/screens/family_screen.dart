import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../components/screen_parts.dart';
import '../services/family_repository.dart';
import '../services/ui_error.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import 'profile_screen.dart';
import '../services/korean.dart';

/// 가족과 함께 기록 — 초대 코드로 같은 반려견의 기록을 함께 보고 남긴다.
/// 가족은 모두 같은 권한: 기록 보기 · 남기기 · 고치기 · 지우기, 초대, 내보내기.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final myName = TextEditingController();
  final code = TextEditingController();
  String? invite; // 방금 만든 초대 코드
  bool busy = false;
  String? error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (myName.text.isEmpty) myName.text = DemoScope.of(context).myName;
  }

  @override
  void dispose() {
    myName.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await work();
    } catch (e) {
      if (mounted) setState(() => error = familyError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// 이름이 바뀌었으면 먼저 저장한다
  Future<void> _saveName(DemoStore store) async {
    final name = myName.text.trim();
    if (name != store.myName) await store.setMyName(name);
  }

  Future<void> _invite(DemoStore store) => _run(() async {
    await _saveName(store);
    final c = await store.createInvite();
    if (mounted) setState(() => invite = c);
  });

  Future<void> _share(DemoStore store) async {
    final c = inviteCodeText(invite!);
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text:
            "'그때도 그랬개'에서 ${store.pet.name} 기록을 같이 남겨요.\n"
            '앱의 토리 탭 → 가족과 함께 기록 → 초대 코드 입력에 $c 를 넣어 주세요. (3일 동안 쓸 수 있어요)',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> _join(DemoStore store) => _run(() async {
    if (code.text.trim().isEmpty) {
      throw const FormatException('초대 코드를 입력해 주세요.');
    }
    await store.joinPet(code.text, myName.text.trim());
    if (!mounted) return;
    code.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${store.pet.name} 가족이 됐어요. 함께 남긴 기록이 보여요.')),
    );
  });

  Future<void> _remove(DemoStore store, PetMember m) async {
    final me = m.userId == store.myId;
    final who = me ? '' : (m.name.isEmpty ? '이 가족' : m.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          me ? '${store.pet.name} 가족에서 나갈까요?' : '${josa(who, '을', '를')} 내보낼까요?',
        ),
        content: Text(
          me
              ? '이 기기에서 ${store.pet.name} 기록이 더 보이지 않아요. 남긴 기록은 가족에게 그대로 남아요.'
              : '${josa(who, '은', '는')} ${store.pet.name} 기록을 더 볼 수 없어요. 남긴 기록은 그대로 남아요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(
              me ? '나가기' : '내보내기',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    await _run(() => store.removeMember(m.userId));
    if (me && error == null) nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final family = store.family;
    // 다른 반려견이 없으면 나갈 곳이 없다
    final canLeave = family.length > 1 && store.pets.length > 1;
    return AppPage(
      title: '가족과 함께 기록',
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      gap: 20,
      children: [
        Text(
          '${store.pet.name} 기록을 가족과 함께 보고 남겨요. 가족 모두 기록을 남기고 고칠 수 있어요.',
          style: AppType.body2.copyWith(color: AppColors.textSecondary),
        ),
        TextField(
          controller: myName,
          enabled: !busy,
          maxLength: 12,
          decoration: const InputDecoration(
            labelText: '가족에게 보일 내 이름',
            hintText: '예: 엄마, 아빠, 언니',
            counterText: '',
          ),
          onSubmitted: (_) => _run(() => _saveName(store)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${store.pet.name} 가족 ${family.length}명', style: AppType.h5),
            const SizedBox(height: 4),
            for (final m in family)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFF1F1F2))),
                ),
                child: Row(
                  children: [
                    PetAvatar(m.name.isEmpty ? '?' : m.name, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        [
                          m.name.isEmpty ? '이름 없음' : m.name,
                          if (m.userId == store.myId) '(나)',
                        ].join(' '),
                        style: AppType.body2,
                      ),
                    ),
                    if (m.userId != store.myId || canLeave)
                      TextButton(
                        onPressed: busy ? null : () => _remove(store, m),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
                          textStyle: AppType.body3,
                        ),
                        child: Text(m.userId == store.myId ? '나가기' : '내보내기'),
                      ),
                  ],
                ),
              ),
          ],
        ),
        if (invite == null)
          ActionButton(
            busy ? '만드는 중…' : '가족 초대 코드 만들기',
            onPressed: busy ? null : () => _invite(store),
          )
        else
          SurfaceCard(
            color: AppColors.primary50,
            borderColor: AppColors.primary200,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '초대 코드 · 3일 동안 쓸 수 있어요',
                  style: AppType.body3.copyWith(color: const Color(0xFFE0571A)),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  inviteCodeText(invite!),
                  textAlign: TextAlign.center,
                  style: AppType.h1.copyWith(letterSpacing: 2),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ActionButton(
                        '복사',
                        secondary: true,
                        height: 48,
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await Clipboard.setData(
                            ClipboardData(text: inviteCodeText(invite!)),
                          );
                          messenger.showSnackBar(
                            const SnackBar(content: Text('초대 코드를 복사했어요.')),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ActionButton(
                        '보내기',
                        height: 48,
                        onPressed: () => _share(store),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (error != null)
          Text(error!, style: AppType.body3.copyWith(color: AppColors.error)),
        const Divider(color: AppColors.line, height: 8),
        Text('초대 코드를 받았나요?', style: AppType.h5),
        JoinCodeField(controller: code, enabled: !busy),
        ActionButton(
          busy ? '확인 중…' : '코드로 가족 되기',
          secondary: true,
          onPressed: busy ? null : () => _join(store),
        ),
        hint('받은 코드를 넣으면 그 반려견이 반려견 목록에 생겨요', align: TextAlign.center),
      ],
    );
  }
}

/// 초대 코드 입력칸 (대문자로, 8자리)
class JoinCodeField extends StatelessWidget {
  const JoinCodeField({
    super.key,
    required this.controller,
    this.enabled = true,
  });
  final TextEditingController controller;
  final bool enabled;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    textCapitalization: TextCapitalization.characters,
    autocorrect: false,
    maxLength: 9,
    decoration: const InputDecoration(
      labelText: '초대 코드',
      hintText: 'ABCD-2345',
      counterText: '',
    ),
  );
}

/// 서버 오류를 사람 말로
String familyError(Object e) {
  final text = '$e';
  if (text.contains('기간이 지났') || text.contains('P0002')) {
    return '초대 코드가 맞지 않거나 기간이 지났어요. 새 코드를 받아 주세요.';
  }
  if (text.contains('42501')) return '이 반려견의 가족만 할 수 있어요.';
  if (e is FormatException) return e.message;
  return errorMessage(e);
}
