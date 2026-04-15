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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBg = widget.color ?? AppColors.primary;
    final defaultTextColor =
        widget.textColor ??
        (widget.color == Colors.white
            ? (isDark ? Colors.white : AppColors.black)
            : Colors.white);

    final bool isDisabled = widget.onPressed == null || _isProcessing;

    return SizedBox(
      width: widget.width ?? double.infinity,
      height: widget.height ?? 60,
      child: ElevatedButton(
        onPressed: isDisabled ? null : _handlePress,
        style: ElevatedButton.styleFrom(
          backgroundColor: defaultBg,
          disabledBackgroundColor: isDark
              ? Colors.grey.shade800
              : Colors.grey.shade200,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: widget.color == Colors.white
                ? BorderSide(
                    color: isDark ? Colors.grey.shade600 : Colors.grey.shade300,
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
