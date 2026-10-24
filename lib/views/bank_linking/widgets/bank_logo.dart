import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

class BankLogo extends StatelessWidget {
  const BankLogo({super.key, required this.bankId, required this.size});

  final String bankId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final normalizedId = bankId.toLowerCase().replaceAll(' ', '');
    final assetPath = switch (normalizedId) {
      'gcash' => 'assets/icons/gcash.png',
      'bpi' => 'assets/icons/bpi.png',
      'unionbank' => 'assets/icons/unionbank.png',
      _ => null,
    };

    if (assetPath == null) {
      return Icon(Ionicons.business_outline, color: Colors.white, size: size);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.25),
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            Icon(Ionicons.business_outline, color: Colors.white, size: size),
      ),
    );
  }
}
