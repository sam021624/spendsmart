import 'package:flutter/material.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class WidgetButton extends StatefulWidget {
  const WidgetButton({
    super.key,
    required this.text,
    this.onPressed,
    this.height,
    this.width,
    this.color,
    this.textColor,
    this.adaptWhiteBackgroundForDarkMode = true,
    this.child,
    this.icon,
  });

  final String text;
  final Color? textColor;
  final Function()? onPressed;
  final double? width;
  final double? height;
  final Color? color;

  /// Replaces a white secondary background with a dark surface in dark mode.
  /// Set this to false for controls that are intentionally always white.
  final bool adaptWhiteBackgroundForDarkMode;
  final Widget? child;
  final Widget? icon;

  @override
  State<WidgetButton> createState() => _WidgetButtonState();
}

class _WidgetButtonState extends State<WidgetButton> {
  bool _isProcessing = false;

  Future<void> _handlePress() async {
    if (_isProcessing || widget.onPressed == null) return;
    setState(() => _isProcessing = true);
    try {
      await Future.microtask(widget.onPressed!);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasWhiteBackground = widget.color == Colors.white;
    final adaptsWhiteBackground =
        hasWhiteBackground && widget.adaptWhiteBackgroundForDarkMode;
    final defaultBg = adaptsWhiteBackground && isDark
        ? theme.colorScheme.surfaceContainerHighest
        : widget.color ?? AppColors.primary;
    final defaultTextColor =
        widget.textColor ??
        (hasWhiteBackground ? theme.colorScheme.onSurface : Colors.white);

    final bool isDisabled = widget.onPressed == null || _isProcessing;

    return SizedBox(
      width: widget.width ?? double.infinity,
      height: widget.height ?? 60,
      child: ElevatedButton(
        onPressed: isDisabled ? null : _handlePress,
        style: ElevatedButton.styleFrom(
          backgroundColor: defaultBg,
          foregroundColor: defaultTextColor,
          disabledBackgroundColor: isDark
              ? Colors.grey.shade800
              : Colors.grey.shade200,
          disabledForegroundColor: isDark ? Colors.grey.shade600 : Colors.grey,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: hasWhiteBackground
                ? BorderSide(
                    color: isDark
                        ? theme.colorScheme.outline
                        : Colors.grey.shade300,
                    width: 1,
                  )
                : BorderSide.none,
          ),
          elevation: 0,
        ),
        child:
            widget.child ??
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isProcessing)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: isDisabled
                          ? (isDark ? Colors.grey.shade600 : Colors.grey)
                          : defaultTextColor,
                    ),
                  )
                else ...[
                  if (widget.icon != null) ...[
                    widget.icon!,
                    const SizedBox(width: 12),
                  ],
                  WidgetText(
                    text: widget.text,
                    fontWeight: FontWeight.bold,
                    textColor: isDisabled
                        ? (isDark ? Colors.grey.shade600 : Colors.grey)
                        : defaultTextColor,
                  ),
                ],
              ],
            ),
      ),
    );
  }
}
