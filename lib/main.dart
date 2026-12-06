import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/auth_gate.dart';
import 'services/attachment_files.dart';
import 'services/notification_service.dart';
import 'services/server_config.dart';
import 'services/widget_bridge.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await ServerConfig.load();
    await AttachmentFiles.init();
    await NotificationService.init();
    const url = String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://jhdseiziucocyrdyqodf.supabase.co',
    );
    const key = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_b2ndYux9dnw1DGuitDzbYg_gk0_g1Bg',
    );
    await Supabase.initialize(url: url, publishableKey: key);
    WidgetBridge.configure(url: url, key: key);
    runApp(const AuthGate());
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('앱 연결을 초기화하지 못했어요. 앱을 닫고 다시 실행해 주세요.')),
        ),
      ),
    );
  }
}
