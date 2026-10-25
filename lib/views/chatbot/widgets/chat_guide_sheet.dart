import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

/// Shows the AI chat guide as a non-interactive modal bottom sheet.
void showChatGuideSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _ChatGuideSheet(),
  );
}

class _ChatGuideSheet extends StatelessWidget {
  const _ChatGuideSheet();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final cardBg = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: Column(
          children: [
            // Drag handle
            Container(
              margin: EdgeInsets.only(top: 12.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),

            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 16.w, 0),
              child: Row(
                children: [
                  WidgetText(
                    text: 'Help',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(width: 8.w),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 2.h,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: WidgetText(
                      text: 'GUIDE',
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      textColor: AppColors.primary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),

            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 16.h),
              child: WidgetText(
                text:
                    'Type naturally. These are example prompts to give you an idea of what you can say.',
                fontSize: 12.sp,
                textColor: Colors.grey,
                maxLines: 3,
              ),
            ),

            // Scrollable content
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 32.h),
                children: [
                  // ── Log an expense ─────────────────────────────────────────
                  _SectionHeader(title: 'Log an expense'),
                  _PromptTile(prompt: 'Spent 150 on Jollibee', cardBg: cardBg),
                  _PromptTile(prompt: 'Bought groceries for 500', cardBg: cardBg),
                  _PromptTile(prompt: 'Paid 200 for gas', cardBg: cardBg),
                  _PromptTile(prompt: 'I spent ₱1,200 on medicine', cardBg: cardBg),
                  SizedBox(height: 16.h),

                  // ── Log income ─────────────────────────────────────────────
                  _SectionHeader(title: 'Log income'),
                  _PromptTile(prompt: 'I have a 15k salary income to Cash', cardBg: cardBg),
                  _PromptTile(prompt: 'Got a 500 refund to Cash', cardBg: cardBg),
                  _PromptTile(prompt: 'Received 3,000 freelance income', cardBg: cardBg),
                  SizedBox(height: 16.h),

                  // ── Transfer between wallets ───────────────────────────────
                  _SectionHeader(title: 'Transfer between wallets'),
                  _PromptTile(prompt: 'Transfer 1,000 from Cash to Coins', cardBg: cardBg),
                  _PromptTile(prompt: 'Move 500 from Coins to Cash', cardBg: cardBg),
                  _PromptTile(prompt: 'Send 250 from Cash to Coins', cardBg: cardBg),
                  SizedBox(height: 16.h),

                  // ── Move budget between envelopes ──────────────────────────
                  _SectionHeader(title: 'Move budget between envelopes'),
                  _PromptTile(prompt: 'Transfer 300 from Food to Transport', cardBg: cardBg),
                  _PromptTile(prompt: 'Move 500 from Shopping to Groceries', cardBg: cardBg),
                  _PromptTile(prompt: 'Transfer budget from Health to Fun by 200', cardBg: cardBg),
                  SizedBox(height: 16.h),

                  // ── Ask questions ──────────────────────────────────────────
                  _SectionHeader(title: 'Ask questions'),
                  _PromptTile(prompt: 'What is my Cash balance?', cardBg: cardBg),
                  _PromptTile(prompt: 'How much did I spend on food this month?', cardBg: cardBg),
                  _PromptTile(prompt: 'Which envelope has the most remaining?', cardBg: cardBg),
                  _PromptTile(prompt: 'Am I overspending this month?', cardBg: cardBg),
                  _PromptTile(prompt: 'Give me tips on my spending habits', cardBg: cardBg),
                  SizedBox(height: 16.h),

                  // ── Experimental ───────────────────────────────────────────
                  // _SectionHeader(title: 'Experimental', isExperimental: true),
                  // _ExperimentalNote(
                  //   note: 'Balance queries are still being refined. Answers may not always match what you see in the Budget tab.',
                  //   cardBg: cardBg,
                  // ),
                  // _PromptTile(prompt: 'What is my Ready to Assign balance?', cardBg: cardBg),
                  SizedBox(height: 8.h),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.isExperimental = false});

  final String title;
  final bool isExperimental;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Row(
        children: [
          WidgetText(
            text: title,
            fontSize: 14.sp,
            fontWeight: FontWeight.bold,
          ),
          if (isExperimental) ...[
            SizedBox(width: 8.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6.r),
              ),
              child: WidgetText(
                text: 'EXPERIMENTAL',
                fontSize: 9.sp,
                fontWeight: FontWeight.bold,
                textColor: Colors.orange,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExperimentalNote extends StatelessWidget {
  const _ExperimentalNote({required this.note, required this.cardBg});

  final String note;
  final Color cardBg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.science_outlined, size: 14.sp, color: Colors.orange),
          SizedBox(width: 8.w),
          Expanded(
            child: WidgetText(
              text: note,
              fontSize: 12.sp,
              textColor: Colors.orange.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PromptTile extends StatelessWidget {
  const _PromptTile({required this.prompt, required this.cardBg});

  final String prompt;
  final Color cardBg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: WidgetText(
        text: prompt,
        fontSize: 13.sp,
      ),
    );
  }
}
