import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class CurrencyInputFormatter extends TextInputFormatter {
  final _formatter = NumberFormat('#,##0.##', 'en_US');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Allow empty
    if (newValue.text.isEmpty) return newValue;

    // Strip everything except digits and one decimal point
    final stripped = newValue.text.replaceAll(',', '');
    final number = double.tryParse(stripped);
    if (number == null) return oldValue;

    final formatted = _formatter.format(number);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  /// Extract the raw double from a formatted string like "1,500.50"
  static double parse(String value) {
    return double.tryParse(value.replaceAll(',', '')) ?? 0.0;
  }
}
