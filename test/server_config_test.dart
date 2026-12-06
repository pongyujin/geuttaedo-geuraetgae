import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geuttaedo_geuraetgae/services/server_config.dart';

void main() {
  test('맥 주소와 HTTPS 주소 허용, 외부 HTTP·자격정보·쿼리 거부', () {
    expect(
      ServerConfig.validate('http://my-mac.local:8766/'),
      'http://my-mac.local:8766',
    );
    expect(ServerConfig.validate('https://example.com'), 'https://example.com');
    for (final ip in ['10.35.12.216', '172.20.10.2', '192.168.1.2']) {
      expect(ServerConfig.validate('http://$ip:8766'), 'http://$ip:8766');
    }
    for (final value in [
      'http://example.com',
      'http://8.8.8.8',
      'http://10.999.0.1',
      'http://172.32.0.1',
      'https://user:pass@example.com',
      'https://example.com?token=secret',
      'not a url',
    ]) {
      expect(() => ServerConfig.validate(value), throwsFormatException);
    }
  });
  test('서버 주소 저장과 다시 로딩', () async {
    SharedPreferences.setMockInitialValues({});
    await ServerConfig.save('http://my-mac.local:8766');
    ServerConfig.url = defaultServerUrl;
    await ServerConfig.load();
    expect(ServerConfig.url, 'http://my-mac.local:8766');
  });
}
