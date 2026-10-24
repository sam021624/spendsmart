import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';

class WidgetTextField extends StatefulWidget {
  const WidgetTextField({
    super.key,
    required this.hintText,
    this.iconData,
    this.hintTextColor,
    required this.controller,
    this.validator,
    this.obscureText,
    this.keyboardType,
    this.maxLength,
    this.textAlign,
    this.onChanged,
    this.inputFormatters,
    this.prefixText,
    this.focusNode,
    this.maxValue,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String hintText;
  final Color? hintTextColor;
  final IconData? iconData;
  final String? Function(String?)? validator;
  final bool? obscureText;
  final TextInputType? keyboardType;
  final int? maxLength;
  final TextAlign? textAlign;
  final Function(String)? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final String? prefixText;
  final FocusNode? focusNode;
  final double? maxValue;
  final bool enabled;

  @override
  State<WidgetTextField> createState() => _WidgetTextFieldState();
}

class _WidgetTextFieldState extends State<WidgetTextField> {
  late bool _isObscure;

  @override
  void initState() {
    super.initState();
    _isObscure = widget.obscureText ?? false;
  }

  void _toggleVisibility() {
    setState(() {
      _isObscure = !_isObscure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;
    final iconColor = isDark ? Colors.grey.shade400 : AppColors.grey;

    final bool showToggle = widget.obscureText ?? false;
    return TextFormField(
      controller: widget.controller,
      validator: widget.validator,
      focusNode: widget.focusNode,
      keyboardType: widget.keyboardType,
      obscureText: _isObscure,
      enabled: widget.enabled,
      maxLength:
          widget.keyboardType == TextInputType.number ||
              widget.keyboardType ==
                  const TextInputType.numberWithOptions(decimal: true) ||
              widget.keyboardType ==
                  const TextInputType.numberWithOptions(signed: true)
          ? null
          : widget.maxLength,
      onChanged: widget.onChanged,
      inputFormatters: [
        ...?widget.inputFormatters,
        if (widget.maxValue != null) _MaxValueFormatter(widget.maxValue!),
      ],
      autovalidateMode: AutovalidateMode.onUserInteraction,
      textAlign: widget.textAlign ?? TextAlign.start,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      decoration: InputDecoration(
        counterText: '',
        hintText: widget.hintText,
        hintStyle: TextStyle(color: widget.hintTextColor ?? iconColor),
        prefixIcon: widget.iconData != null ? Icon(widget.iconData) : null,
        prefixIconColor: iconColor,
        prefixText: widget.prefixText,
        prefixStyle: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 16,
        ),
        suffixIcon: showToggle
            ? IconButton(
                icon: Icon(
                  _isObscure ? Ionicons.eye_off : Ionicons.eye,
                  color: iconColor,
                ),
                onPressed: _toggleVisibility,
              )
            : null,
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: borderColor),
          borderRadius: BorderRadius.circular(12.r),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          borderRadius: BorderRadius.circular(12.r),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.red),
          borderRadius: BorderRadius.circular(12.r),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
    );
  }
}

class _MaxValueFormatter extends TextInputFormatter {
  final double maxValue;
  _MaxValueFormatter(this.maxValue);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final parsed = double.tryParse(newValue.text.replaceAll(',', ''));
    if (parsed == null) return oldValue;
    if (parsed > maxValue) return oldValue;
    return newValue;
  }
}
