import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:shimmer/shimmer.dart';

class WidgetIcon extends StatelessWidget {
  const WidgetIcon({
    super.key,
    required this.imageLoc,
    this.height,
    this.width,
    this.isSvg,
    this.boxFit,
  });

  final String imageLoc;
  final double? height;
  final double? width;
  final bool? isSvg;
  final BoxFit? boxFit;

  Widget _shimmer(double w, double h) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const double defaultSize = 250;
    final double iconWidth = width ?? defaultSize;
    final double iconHeight = height ?? defaultSize;

    final bool isNetwork = imageLoc.startsWith('http');
    final bool useSvg = isSvg ?? true;

    Widget imageWidget;

    if (useSvg) {
      imageWidget = isNetwork
          ? SvgPicture.network(
              imageLoc,
              width: iconWidth,
              height: iconHeight,
              placeholderBuilder: (_) => _shimmer(iconWidth, iconHeight),
            )
          : SvgPicture.asset(imageLoc, width: iconWidth, height: iconHeight);
    } else {
      imageWidget = ClipRRect(
        borderRadius: BorderRadius.circular(8.r),
        child: isNetwork
            ? Image.network(
                imageLoc,
                width: iconWidth,
                height: iconHeight,
                fit: boxFit,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return _shimmer(iconWidth, iconHeight);
                },
                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
              )
            : Image.asset(
                imageLoc,
                width: iconWidth,
                height: iconHeight,
                fit: boxFit,
              ),
      );
    }

    return Center(child: imageWidget);
  }
}
