import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class AppearanceSettingsScreen extends ConsumerStatefulWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  ConsumerState<AppearanceSettingsScreen> createState() =>
      _AppearanceSettingsScreenState();
}

class _AppearanceSettingsScreenState
    extends ConsumerState<AppearanceSettingsScreen> {
  bool _isDarkMode = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Appearance",
          fontWeight: FontWeight.bold,
        ),
        forceMaterialTransparency: true,
      ),
      body: Padding(
        padding: EdgeInsetsGeometry.symmetric(horizontal: 12.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8.h,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: Colors.grey.shade100),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: SwitchListTile(
                secondary: Icon(
                  _isDarkMode ? Ionicons.moon : Ionicons.sunny,
                  color: _isDarkMode ? Colors.indigo : Colors.orange,
                  size: 24.sp,
                ),
                title: WidgetText(
                  text: "Dark Mode",
                  fontWeight: FontWeight.w600,
                  fontSize: 15.sp,
                ),
                subtitle: WidgetText(
                  text: _isDarkMode
                      ? "Easier on the eyes at night"
                      : "Classic light experience",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                value: _isDarkMode,
                activeThumbColor: AppColors.primary,
                onChanged: (val) {
                  setState(() => _isDarkMode = val);
                },
              ),
            ),

            WidgetText(
              text:
                  "System settings will override this preference if 'Auto' is enabled in your device settings.",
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
