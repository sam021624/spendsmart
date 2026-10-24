class TrialWarningConfig {
  final bool isActive;
  final List<int> warningDays;
  final List<int> emailTriggerDays;
  final String warningText;
  final String backgroundColorHex;
  final String textColorHex;
  final String emailSubject;
  final String emailBody;

  const TrialWarningConfig({
    this.isActive = false,
    this.warningDays = const [],
    this.emailTriggerDays = const [],
    this.warningText = '',
    this.backgroundColorHex = '',
    this.textColorHex = '',
    this.emailSubject = '',
    this.emailBody = '',
  });

  factory TrialWarningConfig.fromMap(Map<String, dynamic> map) {
    return TrialWarningConfig(
      isActive: map['isActive'] == true,
      warningDays: _parseDays(map['warningDays']),
      emailTriggerDays: _parseDays(map['emailTriggerDays']),
      warningText: map['warningText'] as String? ?? '',
      backgroundColorHex: map['bgColor'] as String? ?? '',
      textColorHex: map['textColor'] as String? ?? '',
      emailSubject: map['emailSubject'] as String? ?? '',
      emailBody: map['emailBody'] as String? ?? '',
    );
  }

  static List<int> _parseDays(dynamic value) {
    final Iterable<dynamic> values = value is Iterable
        ? value
        : value == null
        ? const <dynamic>[]
        : value.toString().split(',');
    final days =
        values
            .map((value) => int.tryParse(value.toString().trim()))
            .whereType<int>()
            .where((day) => day > 0)
            .toSet()
            .toList()
          ..sort((first, second) => second.compareTo(first));
    return days;
  }
}
