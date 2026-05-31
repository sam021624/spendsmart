import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/services/ai_service.dart';
import 'package:spendsmart/views/bills/presentation/bills_screen.dart';
import 'package:spendsmart/views/envelope/presentation/envelope_detail_screen.dart';
import 'package:spendsmart/views/notifications/notifications_screen.dart';
import 'package:spendsmart/views/envelope/widgets/budget_modal.dart';
import '../../../providers/envelop_provider.dart';

/// Category definitions with icons and colors for envelope creation.
class EnvelopeCategory {
  final String name;
  final IconData icon;
  final Color color;

  const EnvelopeCategory({
    required this.name,
    required this.icon,
    required this.color,
  });
}

const List<EnvelopeCategory> _categories = [
  EnvelopeCategory(name: 'Food', icon: Ionicons.restaurant_outline, color: Colors.orange),
  EnvelopeCategory(name: 'Transport', icon: Ionicons.bus_outline, color: Colors.blue),
  EnvelopeCategory(name: 'Phone', icon: Ionicons.phone_portrait_outline, color: Colors.indigo),
  EnvelopeCategory(name: 'Bills', icon: Ionicons.receipt_outline, color: Colors.teal),
  EnvelopeCategory(name: 'Shopping', icon: Ionicons.bag_outline, color: Colors.pink),
  EnvelopeCategory(name: 'Fun', icon: Ionicons.game_controller_outline, color: Colors.purple),
  EnvelopeCategory(name: 'Health', icon: Ionicons.heart_outline, color: Colors.red),
  EnvelopeCategory(name: 'Fees', icon: Ionicons.briefcase_outline, color: Colors.brown),
  EnvelopeCategory(name: 'Other', icon: Ionicons.grid_outline, color: Colors.grey),
];

class EnvelopeScreen extends ConsumerStatefulWidget {
  const EnvelopeScreen({super.key});

  @override
  ConsumerState<EnvelopeScreen> createState() => _EnvelopeScreenState();
}

class _EnvelopeScreenState extends ConsumerState<EnvelopeScreen> {
  final TextEditingController amountController = TextEditingController();
  final TextEditingController customNameController = TextEditingController();

  @override
  void dispose() {
    amountController.dispose();
    customNameController.dispose();
    super.dispose();
  }

  Color _getProgressColor(double progress) {
    if (progress >= 1.0) return Colors.red;
    if (progress >= 0.9) return Colors.orange;
    if (progress >= 0.7) return Colors.yellow.shade700;
    return Colors.blue;
  }

  EnvelopeCategory _getCategoryDef(String categoryName) {
    return _categories.firstWhere(
      (c) => c.name == categoryName,
      orElse: () => _categories.last,
    );
  }

  void _showCreateEnvelopeModal() {
    String? selectedCategory;
    String selectedResetPeriod = 'monthly';
    amountController.clear();
    customNameController.clear();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20.w,
                right: 20.w,
                top: 20.h,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: "Set Spending Limit",
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 4.h),
                    WidgetText(
                      text: "Choose a category and set a limit to track your spending.",
                      fontSize: 12.sp,
                      textColor: Colors.grey,
                    ),
                    SizedBox(height: 16.h),

                    // Category selection as icon chips
                    const WidgetText(
                      text: "Category",
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: _categories.map((cat) {
                        final isSelected = selectedCategory == cat.name;
                        return GestureDetector(
                          onTap: () => setModalState(() => selectedCategory = cat.name),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? cat.color.withValues(alpha: 0.15)
                                  : Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(
                                color: isSelected ? cat.color : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(cat.icon, size: 18.sp, color: cat.color),
                                SizedBox(width: 6.w),
                                WidgetText(
                                  text: cat.name,
                                  fontSize: 12.sp,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  textColor: isSelected ? cat.color : null,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 16.h),

                    // Custom name field (shown when "Other" is selected)
                    if (selectedCategory == 'Other') ...[
                      WidgetTextField(
                        controller: customNameController,
                        iconData: Ionicons.pricetag_outline,
                        hintText: 'Category name (e.g. Subscriptions)',
                        onChanged: (_) => setModalState(() {}),
                      ),
                      SizedBox(height: 16.h),
                    ],

                    // Amount field
                    WidgetTextField(
                      controller: amountController,
                      hintText: 'Spending Limit (e.g. 1000)',
                      prefixText: "₱ ",
                      inputFormatters: [CurrencyInputFormatter()],
                      keyboardType: TextInputType.number,
                      iconData: Ionicons.cash_outline,
                      onChanged: (_) => setModalState(() {}),
                      maxValue: 999999999,
                    ),
                    SizedBox(height: 16.h),

                    // Reset period
                    const WidgetText(
                      text: "Resets Every",
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: ['daily', 'weekly', 'bi-weekly', 'monthly'].map((period) {
                        final isSelected = selectedResetPeriod == period;
                        final label = period == 'bi-weekly' ? 'Bi-weekly' : '${period[0].toUpperCase()}${period.substring(1)}';
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => selectedResetPeriod = period),
                            child: Container(
                              margin: EdgeInsets.symmetric(horizontal: 3.w),
                              padding: EdgeInsets.symmetric(vertical: 10.h),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary
                                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              alignment: Alignment.center,
                              child: WidgetText(
                                text: label,
                                textColor: isSelected ? Colors.white : null,
                                fontSize: 11.sp,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 20.h),

                    // Save button
                    WidgetButton(
                      text: 'Create Limit',
                      onPressed: (selectedCategory == null ||
                              amountController.text.isEmpty ||
                              (selectedCategory == 'Other' && customNameController.text.trim().isEmpty))
                          ? null
                          : () async {
                              final amount = CurrencyInputFormatter.parse(amountController.text);
                              if (amount <= 0) return;

                              final name = selectedCategory == 'Other'
                                  ? customNameController.text.trim()
                                  : selectedCategory!;

                              final service = ref.read(envelopeServiceProvider);
                              if (service != null) {
                                await service.addEnvelope(
                                  name: name,
                                  amount: amount,
                                  type: 'spending',
                                  category: selectedCategory!,
                                  resetPeriod: selectedResetPeriod,
                                );
                                amountController.clear();
                                customNameController.clear();
                                if (context.mounted) Navigator.pop(context);
                              }
                            },
                    ),
                    SizedBox(height: 8.h),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final envelopesAsync = ref.watch(envelopesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Spending Limits",
          fontWeight: FontWeight.bold,
        ),
        actions: [
          IconButton(
            onPressed: () => context.navigateTo(const NotificationsScreen()),
            icon: const Icon(Ionicons.notifications_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateEnvelopeModal,
        icon: const Icon(Ionicons.add),
        label: const Text('Add limit'),
      ),
      body: envelopesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text("Error: $err")),
        data: (envelopes) {
          if (envelopes.isEmpty) {
            return _buildEmptyState();
          }
          return RefreshIndicator(
            onRefresh: () async {
              final notifier = ref.read(aiTipProvider.notifier);
              final transactions =
                  ref.read(allTransactionsStreamProvider).value ?? [];
              await notifier.fetchNewTip(transactions);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildEnvelopeGrid(envelopes),
                  SizedBox(height: 16.h),
                  _buildAITip(ref),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Ionicons.pie_chart_outline,
              size: 80.sp,
              color: Colors.grey.shade400,
            ),
            SizedBox(height: 16.h),
            WidgetText(
              text: 'No spending limits yet',
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text: 'Set limits for categories like Food, Transport, or Shopping to track your spending.',
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnvelopeGrid(List<EnvelopeModel> envelopes) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12.w,
        mainAxisSpacing: 12.h,
        childAspectRatio: 0.95,
      ),
      itemCount: envelopes.length,
      itemBuilder: (context, index) {
        return _buildEnvelopeCard(envelopes[index]);
      },
    );
  }

  Widget _buildEnvelopeCard(EnvelopeModel envelope) {
    final catDef = _getCategoryDef(envelope.category);
    final spentAmount = (envelope.budgetAmount - envelope.remainingAmount).clamp(0.0, double.infinity);
    final progress = envelope.budgetAmount > 0
        ? (spentAmount / envelope.budgetAmount).clamp(0.0, 1.5)
        : 0.0;
    final progressColor = _getProgressColor(progress);
    final isOverBudget = progress >= 1.0;

    return InkWell(
      onTap: () {
        if (envelope.type == 'bill') {
          context.navigateTo(BillsScreen(envelopeId: envelope.id));
        } else {
          context.navigateTo(EnvelopeDetailScreen(envelope: envelope));
        }
      },
      onLongPress: () {
        HapticFeedback.mediumImpact();
        showAdjustBudgetModal(context, ref, envelope);
      },
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
          border: isOverBudget
              ? Border.all(color: Colors.red.withValues(alpha: 0.4), width: 1.5)
              : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon + category name
            Row(
              children: [
                Container(
                  width: 36.w,
                  height: 36.w,
                  decoration: BoxDecoration(
                    color: catDef.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(catDef.icon, size: 20.sp, color: catDef.color),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: WidgetText(
                    text: envelope.name,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Spacer(),

            // Spent / limit
            WidgetText(
              text: formatPeso(spentAmount),
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              textColor: isOverBudget ? Colors.red : null,
            ),
            SizedBox(height: 2.h),
            WidgetText(
              text: "of ${formatPeso(envelope.budgetAmount)}",
              fontSize: 11.sp,
              textColor: Colors.grey,
            ),
            SizedBox(height: 8.h),

            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 6.h,
                backgroundColor: progressColor.withValues(alpha: 0.1),
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              ),
            ),
            SizedBox(height: 4.h),

            // Reset period label
            WidgetText(
              text: 'Resets ${envelope.resetPeriod}',
              fontSize: 10.sp,
              textColor: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAITip(WidgetRef ref) {
    final aiTipAsync = ref.watch(aiTipProvider);
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, color: Colors.blue),
          SizedBox(width: 12.w),
          Expanded(
            child: aiTipAsync.when(
              data: (tip) => WidgetText(text: "AI: $tip", fontSize: 12.sp),
              loading: () =>
                  const WidgetText(text: "AI is thinking...", fontSize: 12),
              error: (err, _) => const WidgetText(
                text: "AI: Save some money today!",
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
