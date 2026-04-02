import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/theme_provider.dart';

class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final isDark = themeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Appearance",
          fontWeight: FontWeight.bold,
        ),
        forceMaterialTransparency: true,
      ),
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 8.h),
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).listTileTheme.tileColor,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: SwitchListTile(
                secondary: Icon(
                  isDark ? Ionicons.moon : Ionicons.sunny,
                  color: isDark ? Colors.indigo : Colors.orange,
                  size: 24.sp,
                ),
                title: WidgetText(
                  text: "Dark Mode",
                  fontWeight: FontWeight.w600,
                  fontSize: 15.sp,
                ),
                subtitle: WidgetText(
                  text: isDark
                      ? "Easier on the eyes at night"
                      : "Classic light experience",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                value: isDark,
                activeThumbColor: AppColors.primary,
                onChanged: (_) => ref.read(themeProvider.notifier).toggle(),
              ),
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text:
                  "Your preference is saved and will persist across sessions.",
              fontSize: 11.sp,
              textColor: Colors.grey.shade500,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
