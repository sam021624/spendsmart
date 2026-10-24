class SubscriptionPlanModel {
  final String id;
  final String name;
  final double price;
  final String billingPeriod;
  final List<String> benefits;
  final String? savingsLabel;

  SubscriptionPlanModel({
    required this.id,
    required this.name,
    required this.price,
    required this.billingPeriod,
    required this.benefits,
    this.savingsLabel,
  });

  factory SubscriptionPlanModel.fromMap(Map<String, dynamic> map, String id) {
    return SubscriptionPlanModel(
      id: id,
      name: map['name'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      billingPeriod: map['billingPeriod'] ?? '',
      benefits: List<String>.from(map['benefits'] ?? []),
      savingsLabel: map['savingsLabel'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'price': price,
      'billingPeriod': billingPeriod,
      'benefits': benefits,
      'savingsLabel': savingsLabel,
    };
  }

  static List<SubscriptionPlanModel> defaults = [
    SubscriptionPlanModel(
      id: 'monthly',
      name: 'Monthly',
      price: 99.0,
      billingPeriod: 'month',
      benefits: [
        'AI Budgeting Assistant',
        'Automatic Bank Linking',
        'Unlimited Envelopes',
        'Smart Spending Insights',
      ],
    ),
    SubscriptionPlanModel(
      id: 'annual',
      name: 'Annual',
      price: 999.0,
      billingPeriod: 'year',
      benefits: [
        'AI Budgeting Assistant',
        'Automatic Bank Linking',
        'Unlimited Envelopes',
        'Smart Spending Insights',
      ],
      savingsLabel: 'Save 16%',
    ),
  ];
}
