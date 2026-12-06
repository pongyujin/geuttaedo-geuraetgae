import 'family_screen.dart';
import 'dart:async';
import '../services/widget_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../app.dart';
import '../state/demo_store.dart';
import '../models/health_record.dart';
import '../services/supabase_repository.dart';
import '../services/ui_error.dart';
import '../theme/app_theme.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final client = Supabase.instance.client;
  late final StreamSubscription<AuthState> subscription;
  String? userId;
  bool recovering = false; // 메일의 비밀번호 재설정 링크로 들어옴
  @override
  void initState() {
    super.initState();
    userId = client.auth.currentUser?.id;
    subscription = client.auth.onAuthStateChange.listen((event) {
      final id = event.session?.user.id;
      if (id == null) {
        DemoStore.clearSnapshots();
        WidgetBridge.signOut();
      }
      final recovery = event.event == AuthChangeEvent.passwordRecovery;
      if (!mounted || (id == userId && !recovery)) return;
      setState(() {
        userId = id;
        if (recovery) recovering = true;
        if (id == null) recovering = false;
      });
    }, onError: (_) {}); // 인터넷이 없어 로그인 갱신이 실패해도 그대로 둔다
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => userId == null
      ? const LoginScreen()
      : recovering
      ? NewPasswordScreen(onDone: () => setState(() => recovering = false))
      : CloudApp(key: ValueKey(userId));
}

/// 재설정 메일의 링크가 이 앱을 여는 주소. Supabase의 Redirect URLs에도 등록해야 한다.
const passwordResetUrl = 'geuttaedo://reset';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  final form = GlobalKey<FormState>();
  bool signup = false, busy = false;
  String? message;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (signup) {
        final result = await auth.signUp(
          email: email.text.trim(),
          password: password.text,
        );
        if (mounted && result.session == null) {
          setState(() {
            signup = false;
            message = '가입 요청이 완료됐어요. 이메일의 인증 링크를 누른 뒤 이 앱에서 로그인해 주세요.';
          });
        }
      } else {
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } catch (error) {
      if (mounted) setState(() => message = errorMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// 비밀번호 재설정 링크를 메일로 보낸다
  Future<void> forgot() async {
    final address = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(() => message = '이메일을 먼저 적어 주세요. 그 주소로 재설정 링크를 보내드려요.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        address,
        redirectTo: passwordResetUrl,
      );
      if (mounted) {
        setState(
          () => message = '가입된 이메일이면 재설정 링크를 보냈어요. 이 휴대폰에서 메일의 링크를 눌러 주세요.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => message = errorMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '그때도 그랬개',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    locale: const Locale('ko'),
    supportedLocales: const [Locale('ko')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 402),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: _Logo(),
                    ),
                    gap(14),
                    Text(
                      '그때도 그랬개',
                      style: AppType.h1.copyWith(
                        fontSize: 30,
                        height: 1.3,
                        letterSpacing: -0.6,
                      ),
                    ),
                    gap(10),
                    Text(
                      signup
                          ? '계정을 만들고\n반려견의 하루를 기록해요'
                          : '반려견의 하루를 기록하고\n예전 기록과 비교해요',
                      style: AppType.body2.copyWith(
                        height: 1.6,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    gap(36),
                    TextFormField(
                      controller: email,
                      enabled: !busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: '이메일',
                        hintText: 'name@example.com',
                      ),
                      validator: (value) =>
                          value != null &&
                              RegExp(
                                r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                              ).hasMatch(value.trim())
                          ? null
                          : '이메일을 입력해 주세요.',
                    ),
                    gap(16),
                    TextFormField(
                      controller: password,
                      enabled: !busy,
                      obscureText: true,
                      autofillHints: [
                        signup
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      decoration: const InputDecoration(labelText: '비밀번호'),
                      validator: (value) => value != null && value.length >= 6
                          ? null
                          : '비밀번호를 6자 이상 입력해 주세요.',
                    ),
                    if (signup) ...[
                      gap(16),
                      TextFormField(
                        controller: confirm,
                        enabled: !busy,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: '비밀번호 확인'),
                        validator: (value) =>
                            value == password.text ? null : '비밀번호가 서로 달라요.',
                      ),
                    ],
                    gap(22),
                    if (message != null) ...[
                      Text(message!, style: AppType.body3),
                      gap(14),
                    ],
                    ActionButton(
                      busy
                          ? '연결 중…'
                          : signup
                          ? '가입하고 시작하기'
                          : '로그인',
                      onPressed: busy ? null : submit,
                    ),
                    gap(8),
                    Center(
                      child: textLink(
                        signup ? '이미 계정이 있어요 · 로그인' : '처음이에요 · 회원가입',
                        busy
                            ? null
                            : () => setState(() {
                                signup = !signup;
                                message = null;
                              }),
                      ),
                    ),
                    if (!signup)
                      Center(
                        child: textLink(
                          '비밀번호를 잊었어요',
                          busy ? null : forgot,
                          color: AppColors.textSecondary,
                          size: 13,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 재설정 링크로 들어왔을 때: 새 비밀번호 정하기
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final password = TextEditingController();
  final confirm = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false;
  String? message;

  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: password.text),
      );
      if (mounted) widget.onDone();
    } catch (error) {
      if (mounted) {
        setState(() {
          message = errorMessage(error);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    locale: const Locale('ko'),
    supportedLocales: const [Locale('ko')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 402),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('새 비밀번호를 정해요', style: AppType.h2),
                    gap(24),
                    TextFormField(
                      controller: password,
                      enabled: !busy,
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(labelText: '새 비밀번호'),
                      validator: (v) => v != null && v.length >= 6
                          ? null
                          : '비밀번호를 6자 이상 입력해 주세요.',
                    ),
                    gap(16),
                    TextFormField(
                      controller: confirm,
                      enabled: !busy,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: '새 비밀번호 확인'),
                      validator: (v) =>
                          v == password.text ? null : '비밀번호가 서로 달라요.',
                    ),
                    gap(22),
                    if (message != null) ...[
                      Text(message!, style: AppType.body3),
                      gap(14),
                    ],
                    ActionButton(
                      busy ? '저장 중…' : '비밀번호 바꾸기',
                      onPressed: busy ? null : save,
                    ),
                    gap(8),
                    Center(
                      child: textLink(
                        '취소하고 로그인으로',
                        busy
                            ? null
                            : () => Supabase.instance.client.auth.signOut(),
                        color: AppColors.textSecondary,
                        size: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 주황 발바닥이 들어간 둥근 네모
class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.primary50,
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: const AppIcon(AppIcons.paw, color: AppColors.primary, size: 30),
  );
}

class CloudApp extends StatefulWidget {
  const CloudApp({super.key});
  @override
  State<CloudApp> createState() => _CloudAppState();
}

class _CloudAppState extends State<CloudApp> {
  late final store = DemoStore(
    repository: SupabaseRecordRepository(Supabase.instance.client),
  );
  late Future<void> loading;
  final name = TextEditingController();
  final code = TextEditingController();
  bool joining = false; // 초대 코드로 시작하기
  bool busy = false;
  String? message;

  // 앱을 내릴 때 기록을 기기에 남기고, 오프라인이었으면 다시 열 때 연결해 본다
  late final AppLifecycleListener lifecycle;
  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onHide: store.saveSnapshot,
      // 오프라인이었거나 1분 넘게 지났으면 다시 받아온다 (가족이 남긴 기록)
      onResume: () => store.refresh().ignore(),
    );
    loading = store.load();
  }

  @override
  void dispose() {
    lifecycle.dispose();
    name.dispose();
    code.dispose();
    store.dispose();
    super.dispose();
  }

  Future<void> addPet() async {
    if (name.text.trim().isEmpty) {
      setState(() => message = '반려견 이름을 입력해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await store.savePet(
        Pet(
          id: store.newPetId(),
          name: name.text.trim(),
          breed: '',
          sex: '',
          birthday: '',
          weight: '',
          notes: '',
        ),
      );
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => message = errorMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// 가족에게 받은 초대 코드로 그 반려견의 가족이 된다
  Future<void> joinFamily() async {
    if (code.text.trim().isEmpty) {
      setState(() => message = '초대 코드를 입력해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await store.joinPet(code.text, name.text.trim());
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => message = familyError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError &&
          store.pets.isNotEmpty) {
        return GeuttaedoApp(store: store);
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: const Locale('ko'),
        supportedLocales: const [Locale('ko')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 402),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (snapshot.connectionState != ConnectionState.done)
                        const Center(child: CircularProgressIndicator())
                      else if (snapshot.hasError) ...[
                        const Text('기록을 불러오지 못했어요. 연결 상태를 확인해 주세요.'),
                        gap(16),
                        ActionButton(
                          '다시 불러오기',
                          onPressed: () =>
                              setState(() => loading = store.load()),
                        ),
                      ] else ...[
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: _Logo(),
                        ),
                        gap(14),
                        Text(
                          joining ? '가족 초대 코드로 시작해요' : '첫 반려견을 등록해요',
                          style: AppType.h2,
                        ),
                        gap(6),
                        Text(
                          joining
                              ? '가족이 보낸 코드를 넣으면 함께 남긴 기록이 보여요'
                              : '이름만 먼저 적고, 나머지는 나중에 채워도 돼요',
                          style: AppType.body2.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        gap(28),
                        if (joining) ...[
                          JoinCodeField(controller: code, enabled: !busy),
                          gap(16),
                        ],
                        TextField(
                          controller: name,
                          enabled: !busy,
                          maxLength: joining ? 12 : null,
                          decoration: InputDecoration(
                            labelText: joining ? '가족에게 보일 내 이름' : '반려견 이름',
                            hintText: joining ? '예: 엄마, 아빠, 언니' : null,
                            counterText: '',
                          ),
                        ),
                        gap(16),
                        if (message != null) ...[Text(message!), gap(12)],
                        ActionButton(
                          busy
                              ? (joining ? '확인 중…' : '저장 중…')
                              : (joining ? '코드로 가족 되기' : '반려견 등록하기'),
                          onPressed: busy
                              ? null
                              : (joining ? joinFamily : addPet),
                        ),
                        gap(8),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  joining = !joining;
                                  message = null;
                                  name.clear();
                                }),
                          child: Text(
                            joining ? '새 반려견을 등록할래요' : '가족에게 초대 코드를 받았어요',
                          ),
                        ),
                      ],
                      gap(16),
                      TextButton(
                        onPressed: () async {
                          try {
                            await Supabase.instance.client.auth.signOut();
                          } catch (error) {
                            if (mounted) {
                              setState(() => message = errorMessage(error));
                            }
                          }
                        },
                        child: const Text('로그아웃'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
