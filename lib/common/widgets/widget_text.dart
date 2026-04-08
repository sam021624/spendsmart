import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class WidgetText extends StatelessWidget {
  const WidgetText({
    super.key,
    required this.text,
    this.fontSize,
    this.overflow,
    this.textColor,
    this.fontWeight,
    this.textAlign,
    this.maxLines,
    this.textUnderline,
    this.fontStyle,
  });

  final String text;
  final Color? textColor;
  final double? fontSize;
  final FontWeight? fontWeight;
  final TextOverflow? overflow;
  final FontStyle? fontStyle;
  final TextAlign? textAlign;
  final int? maxLines;
  final bool? textUnderline;

  @override
  Widget build(BuildContext context) {
    final defaultColor = Theme.of(context).colorScheme.onSurface;

    return Text(
      text,
      textAlign: textAlign,
      maxLines: maxLines,
      style: TextStyle(
        fontSize: fontSize ?? 14.sp,
        color: textColor ?? defaultColor,
        fontWeight: fontWeight ?? FontWeight.normal,
        overflow: overflow ?? TextOverflow.visible,
        fontStyle: fontStyle ?? FontStyle.normal,
        fontFamilyFallback: const ['Roboto', 'NotoSans', 'sans-serif'],
        decoration: (textUnderline == true)
            ? TextDecoration.underline
            : TextDecoration.none,
        decorationColor: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
