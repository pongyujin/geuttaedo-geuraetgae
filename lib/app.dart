import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'theme/app_theme.dart';
import 'state/demo_store.dart';
import 'models/health_record.dart';
import 'screens/family_screen.dart';
import 'screens/home_screen.dart';
import 'screens/record_form_screen.dart';
import 'screens/analysis_screen.dart';
import 'screens/analyzing_screen.dart';
import 'screens/hospital_form_screen.dart';
import 'screens/food_form_screen.dart';
import 'screens/daily_form_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/search_screen.dart';
import 'screens/server_settings_screen.dart';
import 'models/life_record.dart';
import 'screens/similar_records_screen.dart';
import 'screens/history_screen.dart';
import 'screens/record_detail_screen.dart';
import 'screens/report_screen.dart';
import 'screens/pet_screen.dart';
import 'screens/hospital_summary_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/photos_screen.dart';
import 'screens/prevention_screen.dart';
import 'dart:async';
import 'package:app_links/app_links.dart';
import 'services/notification_service.dart';
import 'services/widget_bridge.dart';
import 'services/record_search.dart';

class GeuttaedoApp extends StatefulWidget {
  const GeuttaedoApp({super.key, this.store});
  final DemoStore? store;
  @override
  State<GeuttaedoApp> createState() => _GeuttaedoAppState();
}

class _GeuttaedoAppState extends State<GeuttaedoApp>
    with WidgetsBindingObserver {
  late final store = widget.store ?? DemoStore();
  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wakeAi();
    // 기록이 바뀔 때마다 휴대폰 알림(저녁 질문 · 예방 일정)을 다시 잡는다
    store.onRemindersChanged = NotificationService.schedule;
    NotificationService.schedule(store);
    NotificationService.onOpen = () =>
        navigatorKey.currentState?.pushNamed('/notifications');
    // 홈 화면 위젯: 기록이 바뀌면 위젯에 적어 두고, 위젯에서 누른 것은 앱을 열 때 올린다
    store.addListener(_toWidget);
    WidgetBridge.update(store); // 이미 불러온 기록도 위젯에 한 번 보낸다
    WidgetBridge.flushPending(store);
    // 실제 앱에서만 (테스트 · 예시 모드에는 딥링크가 없다)
    if (store.isCloud) {
      _links = AppLinks().uriLinkStream.listen(_openLink, onError: (_) {});
    }
  }

  StreamSubscription<Uri>? _links;
  void _toWidget() => WidgetBridge.update(store);

  /// 위젯의 '건강 이상 기록하기' → 구토 기록 화면 (geuttaedo://record/health)
  void _openLink(Uri uri) {
    if (uri.scheme != 'geuttaedo' || uri.host != 'record') return;
    final nav = navigatorKey.currentState;
    if (nav == null || store.pets.isEmpty) return;
    nav.popUntil((r) => r.isFirst);
    nav.pushNamed('/record', arguments: store.draft());
  }

  /// 쉬는 동안 맥이 모델 메모리를 압축해 첫 답이 30초 넘게 걸린다.
  /// 앱을 열거나 다시 볼 때 미리 깨워 둔다.
  void _wakeAi() {
    if (store.isCloud) SearchAssistant().warm();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _wakeAi();
      WidgetBridge.flushPending(store);
      WidgetBridge.update(store); // 날짜가 바뀌었을 수 있다
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.onRemindersChanged = null;
    store.removeListener(_toWidget);
    _links?.cancel();
    NotificationService.onOpen = null;
    if (widget.store == null) store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoScope(
    store: store,
    child: MaterialApp(
      navigatorKey: navigatorKey,
      title: '그때도 그랬개',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // 데스크톱에서도 모바일 기준 폭으로 보여 주며 작은 창에서는 자연스럽게 줄어듭니다.
      builder: (context, child) => ColoredBox(
        color: AppColors.dark,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            // 휴대폰은 기기 너비를 사용하고 큰 화면만 읽기 좋은 폭으로 제한합니다.
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width < 600
                  ? double.infinity
                  : 402,
            ),
            child: child!,
          ),
        ),
      ),
      home: const HomeScreen(),
      onGenerateRoute: (settings) {
        final screen = switch (settings.name) {
          '/record' => RecordFormScreen(
            draft: settings.arguments as HealthRecord,
          ),
          '/edit' => RecordFormScreen(
            draft: settings.arguments as HealthRecord,
            editing: true,
          ),
          '/analyzing' => AnalyzingScreen(
            draft: settings.arguments as HealthRecord,
          ),
          '/hospital' => HospitalFormScreen(
            visit: settings.arguments as HospitalVisit?,
          ),
          '/food' => FoodFormScreen(log: settings.arguments as FoodLog?),
          '/daily' => DailyFormScreen(log: settings.arguments as DailyLog?),
          '/search' => SearchScreen(question: settings.arguments as String?),
          '/pets' => const PetScreen(),
          '/family' => const FamilyScreen(),
          '/server' => const ServerSettingsScreen(),
          '/analysis' => AnalysisScreen(
            draft: settings.arguments as HealthRecord,
          ),
          '/similar' => SimilarRecordsScreen(
            recordId: settings.arguments as String,
          ),
          '/history' => const HistoryScreen(),
          '/detail' => RecordDetailScreen(
            recordId: settings.arguments as String,
          ),
          '/pet' => const ProfileScreen(),
          '/summary' => const HospitalSummaryScreen(),
          '/photos' => PhotosScreen(args: settings.arguments as PhotosArgs),
          '/prevention' => const PreventionScreen(),
          '/notifications' => const NotificationsScreen(),
          '/report' => ReportScreen(month: settings.arguments as DateTime?),
          _ => const HomeScreen(),
        };
        // 하단바 탭은 옆으로 밀리지 않고 바로 바뀐다
        if (const {'/history', '/search', '/pet'}.contains(settings.name)) {
          return PageRouteBuilder<void>(
            settings: settings,
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => screen,
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => screen,
        );
      },
    ),
  );
}
