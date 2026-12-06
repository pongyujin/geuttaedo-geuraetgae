import 'package:shared_preferences/shared_preferences.dart';

const defaultServerUrl = String.fromEnvironment(
  'ANALYSIS_SERVER_URL',
  defaultValue: 'http://jeong-yujin-ui-macbookair.local:8766',
);

const localServerFallbackUrl = 'http://172.30.1.3:8766';

class ServerConfig {
  static String url = defaultServerUrl;

  /// 맥 이름으로 못 찾을 때 쓰는 IP 주소. 서버에 연결될 때마다 지금 주소로 바꿔 기억한다.
  static String fallbackUrl = localServerFallbackUrl;

  /// `/health`가 알려 준 맥의 지금 주소를 기억한다
  static Future<void> learn(Object? health) async {
    final lan = health is Map ? health['lan_url'] : null;
    if (lan is! String) return;
    try {
      final next = validate(lan);
      if (!next.startsWith('http://') || next == fallbackUrl) return;
      fallbackUrl = next;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('analysis_lan_url', next);
    } catch (_) {}
  }

  static String validate(String input) {
    final uri = Uri.tryParse(input.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw const FormatException('서버의 기본 주소만 입력해 주세요.');
    }
    final parts = uri.host.split('.').map(int.tryParse).toList();
    final privateIp =
        parts.length == 4 &&
        parts.every((p) => p != null && p >= 0 && p <= 255) &&
        (parts[0] == 10 ||
            (parts[0] == 172 && parts[1]! >= 16 && parts[1]! <= 31) ||
            (parts[0] == 192 && parts[1] == 168));
    final isLocal =
        privateIp ||
        uri.host.toLowerCase().endsWith('.local') ||
        uri.host == 'localhost' ||
        uri.host == '127.0.0.1';
    if (uri.scheme != 'https' && !(uri.scheme == 'http' && isLocal)) {
      throw const FormatException('HTTPS 주소 또는 맥의 로컬 주소를 입력해 주세요.');
    }
    return uri.replace(path: '').toString();
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      fallbackUrl = validate(
        prefs.getString('analysis_lan_url') ?? fallbackUrl,
      );
    } on FormatException {
      /* 잘못된 값은 기본값을 사용합니다. */
    }
    final saved = prefs.getString('analysis_server_url');
    if (saved != null) {
      try {
        url = validate(saved);
      } on FormatException {
        /* 잘못된 설정은 기본값을 사용합니다. */
      }
    }
  }

  static Future<void> save(String value) async {
    final next = validate(value);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('analysis_server_url', next)) {
      throw const FormatException('서버 주소를 저장하지 못했어요.');
    }
    url = next;
  }
}
