import 'package:flutter/material.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

/// Displays a profile image when available and user initials otherwise.
class WidgetProfileAvatar extends StatefulWidget {
  const WidgetProfileAvatar({
    super.key,
    required this.name,
    required this.radius,
    this.imageUrl,
  });

  final String name;
  final String? imageUrl;
  final double radius;

  @override
  State<WidgetProfileAvatar> createState() => _WidgetProfileAvatarState();
}

class _WidgetProfileAvatarState extends State<WidgetProfileAvatar> {
  bool _imageFailed = false;

  @override
  void didUpdateWidget(covariant WidgetProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _imageFailed = false;
    }
  }

  String get _initials {
    final parts = widget.name
        .trim()
        .split(RegExp(r'[\s_]+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.imageUrl?.trim() ?? '';
    final showImage = imageUrl.isNotEmpty && !_imageFailed;

    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: AppColors.primary,
      foregroundImage: showImage ? NetworkImage(imageUrl) : null,
      onForegroundImageError: showImage
          ? (_, __) {
              if (mounted) setState(() => _imageFailed = true);
            }
          : null,
      child: WidgetText(
        text: _initials,
        fontSize: widget.radius * 0.8,
        fontWeight: FontWeight.bold,
        textColor: AppColors.white,
      ),
    );
  }
}
