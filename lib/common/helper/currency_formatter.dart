import 'package:intl/intl.dart';

class CurrencyUtils {
  static final _formatter = NumberFormat.currency(
    locale: 'fil_PH',
    symbol: '\u20b1 ',
  );

  static final _formatterNoDecimal = NumberFormat.currency(
    locale: 'fil_PH',
    symbol: '\u20b1 ',
    decimalDigits: 0,
  );

  static String formatCurrency(double amount) => _formatter.format(amount);

  static String formatCurrencyInt(double amount) =>
      _formatterNoDecimal.format(amount);
}

// Convenience top-level functions to match existing usage
String formatPeso(double amount) => CurrencyUtils.formatCurrency(amount);
String formatPesoInt(double amount) => CurrencyUtils.formatCurrencyInt(amount);

/// Formats a peso amount or hides it without exposing its sign or magnitude.
String formatPrivatePeso(double amount, {required bool isVisible}) =>
    isVisible ? formatPeso(amount) : '₱ ••••••';
