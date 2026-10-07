import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'screen_parts.dart';

/// 홈 화면은 이번 7개 프레임 범위 밖이므로 안내를 제공합니다.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, this.selected = '기록하기'});
  final String selected;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 9, 0, 6),
        child: Row(
          children: [
            Expanded(
              child: _item(
                context,
                Icons.home_outlined,
                '홈',
                () => showDemoInfo(
                  context,
                  '홈 화면은 이번 7개 세부 화면에 포함되지 않아요. 가운데 기록하기 버튼으로 새 기록을 시작할 수 있어요.',
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                selected: selected == '기록하기',
                button: true,
                child: InkWell(
                  onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 49,
                        height: 49,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.sage,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '+',
                          style: AppTheme.text(30, color: Colors.white),
                        ),
                      ),
                      Text(
                        '기록하기',
                        style: AppTheme.text(10, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: _item(context, Icons.calendar_view_month, '기록', () {
                if (selected != '기록') Navigator.pushNamed(context, '/history');
              }),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _item(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback action,
  ) => Semantics(
    selected: selected == label,
    button: true,
    child: InkWell(
      onTap: action,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: selected == label ? AppColors.sage : AppColors.muted,
            ),
            Text(
              label,
              style: AppTheme.text(
                10,
                color: selected == label ? AppColors.sage : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
