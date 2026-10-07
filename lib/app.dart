import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'state/demo_store.dart';
import 'models/health_record.dart';
import 'screens/record_type_screen.dart';
import 'screens/record_form_screen.dart';
import 'screens/analysis_screen.dart';
import 'screens/similar_records_screen.dart';
import 'screens/history_screen.dart';
import 'screens/record_detail_screen.dart';
import 'screens/pet_screen.dart';

class GeuttaedoApp extends StatefulWidget {
  const GeuttaedoApp({super.key});
  @override
  State<GeuttaedoApp> createState() => _GeuttaedoAppState();
}

class _GeuttaedoAppState extends State<GeuttaedoApp> {
  final store = DemoStore();
  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoScope(
    store: store,
    child: MaterialApp(
      title: '그때도 그랬개',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // 데스크톱에서도 모바일 기준 폭으로 보여 주며 작은 창에서는 자연스럽게 줄어듭니다.
      builder: (context, child) => ColoredBox(
        color: AppColors.cream,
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
      home: const RecordTypeScreen(),
      onGenerateRoute: (settings) {
        final screen = switch (settings.name) {
          '/record' => RecordFormScreen(
            draft: settings.arguments as HealthRecord,
          ),
          '/edit' => RecordFormScreen(
            draft: settings.arguments as HealthRecord,
            editing: true,
          ),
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
          '/pet' => const PetScreen(),
          _ => const RecordTypeScreen(),
        };
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => screen,
        );
      },
    ),
  );
}
