import 'dart:convert';
import 'package:flutter/material.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';
import '../theme/app_theme.dart';
import '../services/server_config.dart';
import '../services/ui_error.dart';
import '../services/platform_http.dart';

class ServerSettingsScreen extends StatefulWidget {
  const ServerSettingsScreen({super.key});
  @override
  State<ServerSettingsScreen> createState() => _ServerSettingsScreenState();
}

class _ServerSettingsScreenState extends State<ServerSettingsScreen> {
  final address = TextEditingController(text: ServerConfig.url);
  bool busy = false;
  String? status;
  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Map? health; // 연결 확인에 성공했을 때 서버가 돌려준 상태

  /// 주소로 서버 상태를 물어본다. 로그인 토큰이나 사진은 보내지 않는다.
  Future<bool> check() async {
    setState(() {
      busy = true;
      status = null;
      health = null;
    });
    final client = createPlatformClient();
    try {
      final url = ServerConfig.validate(address.text);
      final response = await client
          .get(Uri.parse('$url/health'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw const FormatException('서버에 연결할 수 없어요.');
      }
      final body = jsonDecode(response.body);
      if (body is! Map || body['backend'] != 'mlx') {
        throw const FormatException('맥 모델 서버인지 확인해 주세요.');
      }
      await ServerConfig.learn(body);
      if (mounted) setState(() => health = body);
      return true;
    } catch (e) {
      if (mounted) setState(() => status = errorMessage(e));
      return false;
    } finally {
      client.close();
      if (mounted) setState(() => busy = false);
    }
  }

  /// 주소를 저장한다. 연결이 안 돼도 주소 모양만 맞으면 저장한다.
  Future<void> save() async {
    try {
      await ServerConfig.save(ServerConfig.validate(address.text));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => status = errorMessage(e));
    }
  }

  Widget _model(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppType.body3.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value, textAlign: TextAlign.right, style: AppType.body3),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ready = health?['status'] == 'ready';
    return AppPage(
      title: 'AI 서버 설정',
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      gap: 18,
      footer: ActionButton('저장', onPressed: busy ? null : save),
      children: [
        Text(
          '사진 특징 분석과 비슷한 기록 찾기는 맥북에서 돌아가는 AI 서버를 써요. 서버가 꺼져 있어도 기록은 그대로 저장할 수 있어요.',
          style: AppType.h6.copyWith(
            fontWeight: FontWeight.w400,
            height: 1.7,
            color: const Color(0xFF3A3D42),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: address,
              enabled: !busy,
              autocorrect: false,
              keyboardType: TextInputType.url,
              style: AppType.h6.copyWith(fontWeight: FontWeight.w400),
              decoration: const InputDecoration(labelText: '서버 주소'),
            ),
            const SizedBox(height: 6),
            Text(
              '맥과 휴대폰이 같은 와이파이에 있어야 해요 · 분석할 때 사진과 로그인 확인 정보가 이 주소로 전송돼요',
              style: AppType.body3.copyWith(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            Wrap(
              children: [
                textLink(
                  '기본 주소 넣기',
                  busy
                      ? null
                      : () => setState(() => address.text = defaultServerUrl),
                  size: 13,
                ),
                textLink(
                  '맥 IP 주소 넣기',
                  busy
                      ? null
                      : () => setState(
                          () => address.text = ServerConfig.fallbackUrl,
                        ),
                  size: 13,
                ),
              ],
            ),
          ],
        ),
        ActionButton(
          busy ? '연결 확인 중…' : '연결 확인',
          secondary: true,
          height: 52,
          onPressed: busy ? null : check,
        ),
        if (health != null)
          SurfaceCard(
            radius: AppRadius.card,
            borderColor: AppColors.primary,
            borderWidth: 1.5,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppIcon(
                      AppIcons.checkCircle,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '연결됐어요',
                      style: AppType.body2.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _model('특징 분석', 'Qwen3-VL-8B · ${ready ? '준비됨' : '준비 중'}'),
                _model(
                  '유사 검색',
                  'Qwen3-VL-Embedding-2B · ${ready ? '준비됨' : '준비 중'}',
                ),
              ],
            ),
          ),
        if (status != null)
          SurfaceCard(
            radius: AppRadius.card,
            borderColor: AppColors.error,
            borderWidth: 1.5,
            child: Text(status!, style: AppType.body2),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.fill,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Text(
            '연결이 안 될 때\n· 맥이 잠자기 상태인지 확인\n· 같은 와이파이인지 확인\n· 맥에서 서버 다시 시작',
            style: AppType.body3.copyWith(
              height: 1.7,
              color: const Color(0xFF3A3D42),
            ),
          ),
        ),
      ],
    );
  }
}
