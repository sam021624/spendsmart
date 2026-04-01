import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';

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

  @override
  Widget build(BuildContext context) {
    const double defaultSize = 250;
    final double iconWidth = width ?? defaultSize;
    final double iconHeight = height ?? defaultSize;

    // Check if the path is a remote URL or a local asset
    final bool isNetwork = imageLoc.startsWith('http');
    final bool useSvg = isSvg ?? true;

    Widget imageWidget;

    if (useSvg) {
      // SVG Logic
      imageWidget = isNetwork
          ? SvgPicture.network(
              imageLoc,
              width: iconWidth,
              height: iconHeight,
              placeholderBuilder: (context) =>
                  const CircularProgressIndicator(),
            )
          : SvgPicture.asset(imageLoc, width: iconWidth, height: iconHeight);
    } else {
      // Standard Image Logic (PNG/JPG)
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
                  return const Center(child: CircularProgressIndicator());
                },
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.broken_image),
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
