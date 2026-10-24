import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/notification_provider.dart';

/// Notification action that displays the current unread count.
class WidgetNotificationBell extends ConsumerWidget {
  const WidgetNotificationBell({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider).value ?? 0;
    final semanticLabel = unreadCount == 0
        ? 'Notifications'
        : 'Notifications, $unreadCount unread';
    final countLabel = unreadCount > 99 ? '99+' : unreadCount.toString();

    return Semantics(
      label: semanticLabel,
      button: true,
      excludeSemantics: true,
      child: IconButton(
        tooltip: semanticLabel,
        onPressed: onPressed,
        icon: SizedBox(
          width: 28.w,
          height: 28.w,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(Ionicons.notifications_outline, size: 24.sp),
              if (unreadCount > 0)
                Positioned(
                  top: -5.h,
                  right: -7.w,
                  child: Container(
                    constraints: BoxConstraints(
                      minWidth: 16.w,
                      minHeight: 16.w,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: 4.w,
                      vertical: 1.h,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.red,
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: WidgetText(
                      text: countLabel,
                      fontSize: 9.sp,
                      fontWeight: FontWeight.bold,
                      textColor: AppColors.white,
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
