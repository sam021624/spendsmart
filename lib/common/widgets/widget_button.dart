import 'package:flutter/material.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class WidgetButton extends StatelessWidget {
  const WidgetButton({
    super.key,
    required this.text,
    this.onPressed,
    this.height,
    this.width,
    this.color,
    this.textColor,
    this.child,
    this.icon,
  });

  final String text;
  final Color? textColor;
  final Function()? onPressed;
  final double? width;
  final double? height;
  final Color? color;
  final Widget? child;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBg = color ?? AppColors.primary;
    final defaultTextColor =
        textColor ??
        (color == Colors.white
            ? (isDark ? Colors.white : AppColors.black)
            : Colors.white);

    return SizedBox(
      width: width ?? double.infinity,
      height: height ?? 60,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: defaultBg,
          disabledBackgroundColor: isDark
              ? Colors.grey.shade800
              : Colors.grey.shade200,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: color == Colors.white
                ? BorderSide(
                    color: isDark ? Colors.grey.shade600 : Colors.grey.shade300,
                    width: 1,
                  )
                : BorderSide.none,
          ),
          elevation: 0,
        ),
        child:
            child ??
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[icon!, const SizedBox(width: 12)],
                WidgetText(
                  text: text,
                  fontWeight: FontWeight.bold,
                  textColor: onPressed == null
                      ? (isDark ? Colors.grey.shade600 : Colors.grey)
                      : defaultTextColor,
                ),
              ],
            ),
      ),
    );
  }
}
