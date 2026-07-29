import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  Stream<List<_FaqItem>> _faqItems() {
    return FirebaseFirestore.instance
        .collection('cms')
        .doc('main_content')
        .snapshots()
        .map((document) {
          final data = document.data();
          if (data == null) return <_FaqItem>[];

          final landingContent = data['landingContent'];
          final nestedItems = landingContent is Map
              ? landingContent['faqItems']
              : null;
          final rawItems = nestedItems is List ? nestedItems : data['faqItems'];
          if (rawItems is! List) return <_FaqItem>[];

          final faqs = <_FaqItem>[];
          for (final rawItem in rawItems) {
            if (rawItem is! Map) continue;

            final question = (rawItem['question']?.toString() ?? '').trim();
            final answer = (rawItem['answer']?.toString() ?? '').trim();
            final id = int.tryParse(rawItem['id']?.toString() ?? '');
            if (id == null || question.isEmpty || answer.isEmpty) continue;

            faqs.add(_FaqItem(id: id, question: question, answer: answer));
          }
          faqs.sort((first, second) => first.id.compareTo(second.id));
          return faqs;
        });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(text: 'FAQs', fontWeight: FontWeight.bold),
      ),
      body: StreamBuilder<List<_FaqItem>>(
        stream: _faqItems(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _buildState(
              context,
              icon: Ionicons.cloud_offline_outline,
              message: 'Unable to load FAQs. Please try again later.',
            );
          }

          final items = snapshot.data ?? const <_FaqItem>[];
          if (items.isEmpty) {
            return _buildState(
              context,
              icon: Ionicons.help_circle_outline,
              message: 'No FAQs available yet.',
            );
          }

          return ListView.separated(
            padding: EdgeInsets.all(16.w),
            itemCount: items.length,
            separatorBuilder: (_, __) => SizedBox(height: 10.h),
            itemBuilder: (context, index) {
              final item = items[index];
              return Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: ExpansionTile(
                  key: PageStorageKey(item.id),
                  leading: const Icon(
                    Ionicons.help_circle_outline,
                    color: AppColors.primary,
                  ),
                  title: WidgetText(
                    text: item.question,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  childrenPadding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: WidgetText(
                        text: item.answer,
                        fontSize: 13.sp,
                        textColor: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildState(
    BuildContext context, {
    required IconData icon,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56.sp, color: AppColors.primary),
            SizedBox(height: 16.h),
            WidgetText(
              text: message,
              fontSize: 15.sp,
              textAlign: TextAlign.center,
              textColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _FaqItem {
  const _FaqItem({
    required this.id,
    required this.question,
    required this.answer,
  });

  final int id;
  final String question;
  final String answer;
}
