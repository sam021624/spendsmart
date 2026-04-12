import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class CurrencyInputFormatter extends TextInputFormatter {
  final _intFormatter = NumberFormat('#,##0', 'en_US');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;

    // Only allow digits, commas, and one decimal point
    final raw = newValue.text.replaceAll(',', '');
    if (!RegExp(r'^\d*\.?\d*$').hasMatch(raw)) return oldValue;

    // Split on decimal point
    final parts = raw.split('.');
    final intPart = parts[0];
    final hasDecimal = raw.contains('.');
    final decimalPart = parts.length > 1 ? parts[1] : '';

    // Format only the integer part with commas
    final formattedInt = intPart.isEmpty
        ? ''
        : _intFormatter.format(int.parse(intPart));

    // Reconstruct — preserve trailing dot and decimal digits as typed
    final formatted = hasDecimal ? '$formattedInt.$decimalPart' : formattedInt;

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
