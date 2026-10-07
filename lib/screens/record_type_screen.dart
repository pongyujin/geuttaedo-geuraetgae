import 'package:flutter/material.dart';
import '../components/app_bottom_bar.dart';
import '../components/memo_notice.dart';
import '../components/record_type_card.dart';
import '../theme/app_theme.dart';
import '../state/demo_store.dart';
import '../components/screen_parts.dart';

/// 01_RECORD_기록 종류 선택 — 기준 화면은 402 × 874입니다.
/// 이미지 바깥의 Figma 프레임 이름과 둥근 캔버스 모서리는 앱 UI가 아닙니다.
class RecordTypeScreen extends StatelessWidget {
  const RecordTypeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: const AppBottomBar(),
    body: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, viewport) {
          // 기준 높이에서는 원본 위치를 유지합니다. 작은 화면이나 큰 글씨에서는
          // 본문만 스크롤되고 하단 메뉴는 계속 화면 아래에 남습니다.
          // SafeArea 안에서는 상태 표시줄 여백이 이미 제거되어 있습니다.
          // 실제 남은 높이에 맞춰 카드 사이 여백만 조절하고 글씨는 축소하지 않습니다.
          final compact = viewport.maxHeight < 760;
          final cardGap = compact ? 16.0 : 24.0;
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: '건강 기록 보기',
                            onPressed: () => Navigator.pushNamed(context, '/history'),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Expanded(child: Text(
                            '건강 기록하기',
                            style: AppTheme.text(20, weight: FontWeight.w700),
                          )),
                        ],
                      ),
                      SizedBox(height: compact ? 20 : 30),
                      Text(
                        '어떤 상태를 기록할까요?',
                        style: AppTheme.text(24, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '기록 종류에 따라 입력 항목과 AI 분석 기준이 달라져요.',
                        style: AppTheme.text(13, color: AppColors.muted),
                      ),
                      SizedBox(height: compact ? 24 : 32),
                      RecordTypeCard(
                        onTap: () => Navigator.pushNamed(
                          context,
                          '/record',
                          arguments: DemoScope.of(context).draft(),
                        ),
                        symbol: '↗',
                        title: '구토 기록',
                        description: '구토 사진과 식사 상태를 함께 기록해요',
                        badgeColor: AppColors.pink,
                      ),
                      SizedBox(height: cardGap),
                      RecordTypeCard(
                        onTap: () => showDemoInfo(
                          context,
                          '변 기록 입력 화면은 준비 중이에요. 현재는 구토 기록 흐름을 시연할 수 있어요.',
                        ),
                        symbol: '●',
                        title: '변 기록',
                        description: '변의 사진과 형태, 횟수를 기록해요',
                        badgeColor: AppColors.yellow,
                      ),
                      SizedBox(height: cardGap),
                      RecordTypeCard(
                        onTap: () => showDemoInfo(
                          context,
                          '소변 기록 입력 화면은 준비 중이에요. 현재는 구토 기록 흐름을 시연할 수 있어요.',
                        ),
                        symbol: '◆',
                        title: '소변 기록',
                        description: '소변 사진과 색상, 횟수를 기록해요',
                        badgeColor: AppColors.blue,
                      ),
                      SizedBox(height: compact ? 24 : 40),
                      Semantics(
                        button: true,
                        child: InkWell(
                          onTap: () => Navigator.pushNamed(
                            context,
                            '/record',
                            arguments: DemoScope.of(context).draft(kind: '메모'),
                          ),
                          child: const MemoNotice(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
