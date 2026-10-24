import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:webview_flutter/webview_flutter.dart';

class GuidesScreen extends StatelessWidget {
  const GuidesScreen({super.key});

  Future<List<Map<String, dynamic>>> _fetchGuides() async {
    final doc = await FirebaseFirestore.instance
        .collection('cms')
        .doc('main_content')
        .get();

    final data = doc.data();
    if (data == null) return [];

    final landingContent = data['landingContent'] as Map<String, dynamic>?;
    if (landingContent == null || landingContent['guides'] == null) return [];

    final guides = List<Map<String, dynamic>>.from(
      (landingContent['guides'] as List).map((g) => Map<String, dynamic>.from(g as Map)),
    );
    return guides;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: 'Guides',
          fontWeight: FontWeight.bold,
        ),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _fetchGuides(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Ionicons.book_outline, size: 64.sp, color: Colors.grey.shade400),
                  SizedBox(height: 16.h),
                  WidgetText(
                    text: 'No guides available',
                    fontSize: 16.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
            );
          }

          final guides = snapshot.data!;

          return ListView.builder(
            padding: EdgeInsets.all(16.w),
            itemCount: guides.length,
            itemBuilder: (context, index) {
              final guide = guides[index];
              return _buildGuideCard(context, guide);
            },
          );
        },
      ),
    );
  }

  Widget _buildGuideCard(BuildContext context, Map<String, dynamic> guide) {
    final title = guide['title'] as String? ?? 'Untitled';
    final time = guide['time'] as String? ?? '';
    final image = guide['image'] as String? ?? '';
    final level = guide['level'] is Map
        ? (guide['level'] as Map)['text'] as String? ?? ''
        : guide['level'] as String? ?? '';
    final content = guide['content'] as String? ?? '';

    return GestureDetector(
      onTap: () => context.navigateTo(
        GuideDetailScreen(title: title, htmlContent: content),
      ),
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (image.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
                child: Image.network(
                  image,
                  width: double.infinity,
                  height: 150.h,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 150.h,
                    color: AppColors.primary.withValues(alpha: 0.1),
                    child: Center(
                      child: Icon(
                        Ionicons.book_outline,
                        size: 40.sp,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: title,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      if (level.isNotEmpty) ...[
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: WidgetText(
                            text: level,
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w600,
                            textColor: AppColors.primary,
                          ),
                        ),
                        SizedBox(width: 8.w),
                      ],
                      if (time.isNotEmpty) ...[
                        Icon(Ionicons.time_outline,
                            size: 14.sp, color: Colors.grey),
                        SizedBox(width: 4.w),
                        WidgetText(
                          text: time,
                          fontSize: 11.sp,
                          textColor: Colors.grey,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Displays HTML content from a guide using a WebView.
class GuideDetailScreen extends StatelessWidget {
  final String title;
  final String htmlContent;

  const GuideDetailScreen({
    super.key,
    required this.title,
    required this.htmlContent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? '#1a1a1a' : '#ffffff';
    final textColor = isDark ? '#e0e0e0' : '#1a1a1a';

    final fullHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, sans-serif;
      font-size: 16px;
      line-height: 1.6;
      color: $textColor;
      background-color: $bgColor;
      padding: 16px;
      margin: 0;
    }
    h1, h2, h3 { font-weight: 700; margin-top: 24px; margin-bottom: 8px; }
    h1 { font-size: 24px; }
    h2 { font-size: 20px; }
    h3 { font-size: 18px; }
    p { margin-bottom: 12px; }
    img { max-width: 100%; height: auto; border-radius: 8px; margin: 12px 0; }
    ul, ol { padding-left: 20px; }
    li { margin-bottom: 6px; }
    a { color: #00C853; }
    blockquote {
      border-left: 3px solid #00C853;
      margin: 12px 0;
      padding: 8px 16px;
      background: ${isDark ? '#2a2a2a' : '#f5f5f5'};
      border-radius: 4px;
    }
  </style>
</head>
<body>
$htmlContent
</body>
</html>
''';

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(
          text: title,
          fontWeight: FontWeight.bold,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: _HtmlWebView(html: fullHtml),
    );
  }
}

class _HtmlWebView extends StatefulWidget {
  final String html;
  const _HtmlWebView({required this.html});

  @override
  State<_HtmlWebView> createState() => _HtmlWebViewState();
}

class _HtmlWebViewState extends State<_HtmlWebView> {
  late final _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..loadHtmlString(widget.html);

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
