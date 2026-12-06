import 'package:flutter/material.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';

/// 상단 오른쪽 종. 안 읽은 알림이 있으면 주황 점, 누르면 알림 화면.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final unread = DemoScope.of(context).unreadCount;
    return Tooltip(
      message: unread > 0 ? '알림 $unread개' : '알림',
      child: InkResponse(
        key: const ValueKey('bell'),
        radius: 24,
        onTap: () => Navigator.pushNamed(context, '/notifications'),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const AppIcon(AppIcons.bell, color: AppColors.white, size: 22),
              if (unread > 0)
                Positioned(
                  top: 10,
                  right: 11,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.dark, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
