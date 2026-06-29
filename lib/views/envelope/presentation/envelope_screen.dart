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
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/services/ai_service.dart';
import 'package:spendsmart/views/bills/presentation/bills_screen.dart';
import 'package:spendsmart/views/envelope/presentation/envelope_detail_screen.dart';
import 'package:spendsmart/views/notifications/notifications_screen.dart';
import 'package:spendsmart/views/recurring_expenses/recurring_expenses_screen.dart';
import 'package:spendsmart/views/envelope/widgets/budget_modal.dart';
import 'package:spendsmart/views/envelope/widgets/envelope_transfer_modal.dart';
import 'package:spendsmart/views/envelope/widgets/fund_envelope_modal.dart';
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

  void _showCreateEnvelopeModal() {
    String? selectedCategory;
    String selectedResetPeriod = 'monthly';
    String selectedClassification = 'needs';
    String selectedEnvelopeType = 'spending';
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
            final unallocated = ref.watch(unallocatedBalanceProvider);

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
                      text: "Create Envelope",
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 4.h),
                    WidgetText(
                      text: "Choose a category, set a budget from your Ready to Assign balance.",
                      fontSize: 12.sp,
                      textColor: Colors.grey,
                    ),
                    SizedBox(height: 8.h),

                    // Envelope type toggle
                    const WidgetText(
                      text: "Envelope Type",
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(
                                () => selectedEnvelopeType = 'spending'),
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                              decoration: BoxDecoration(
                                color: selectedEnvelopeType == 'spending'
                                    ? AppColors.primary
                                    : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              alignment: Alignment.center,
                              child: Column(
                                children: [
                                  Icon(
                                    Ionicons.wallet_outline,
                                    size: 20.sp,
                                    color: selectedEnvelopeType == 'spending'
                                        ? Colors.white
                                        : Colors.grey,
                                  ),
                                  SizedBox(height: 4.h),
                                  WidgetText(
                                    text: 'Spending',
                                    fontSize: 12.sp,
                                    fontWeight: selectedEnvelopeType == 'spending'
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    textColor: selectedEnvelopeType == 'spending'
                                        ? Colors.white
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(
                                () => selectedEnvelopeType = 'bill'),
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                              decoration: BoxDecoration(
                                color: selectedEnvelopeType == 'bill'
                                    ? AppColors.primary
                                    : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              alignment: Alignment.center,
                              child: Column(
                                children: [
                                  Icon(
                                    Ionicons.receipt_outline,
                                    size: 20.sp,
                                    color: selectedEnvelopeType == 'bill'
                                        ? Colors.white
                                        : Colors.grey,
                                  ),
                                  SizedBox(height: 4.h),
                                  WidgetText(
                                    text: 'Bills',
                                    fontSize: 12.sp,
                                    fontWeight: selectedEnvelopeType == 'bill'
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    textColor: selectedEnvelopeType == 'bill'
                                        ? Colors.white
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (selectedEnvelopeType == 'bill') ...[
                      SizedBox(height: 6.h),
                      WidgetText(
                        text:
                            'A bills envelope holds individual bills (e.g. Meralco, PLDT) that you pay each month.',
                        fontSize: 11.sp,
                        textColor: Colors.grey,
                      ),
                    ],
                    SizedBox(height: 16.h),

                    // Ready to Assign balance indicator
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                      decoration: BoxDecoration(
                        color: unallocated > 0
                            ? AppColors.primary.withValues(alpha: 0.08)
                            : Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: unallocated > 0
                              ? AppColors.primary.withValues(alpha: 0.3)
                              : Colors.red.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Ionicons.wallet_outline,
                            size: 18.sp,
                            color: unallocated > 0 ? AppColors.primary : Colors.red,
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                WidgetText(
                                  text: 'Ready to Assign',
                                  fontSize: 11.sp,
                                  textColor: Colors.grey,
                                ),
                                WidgetText(
                                  text: formatPeso(unallocated),
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  textColor: unallocated > 0 ? AppColors.primary : Colors.red,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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

                    // Classification: Needs or Wants
                    const WidgetText(
                      text: "Type",
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: ['needs', 'wants'].map((cls) {
                        final isSelected = selectedClassification == cls;
                        final label = cls == 'needs' ? 'Needs' : 'Wants';
                        final icon = cls == 'needs'
                            ? Ionicons.shield_checkmark_outline
                            : Ionicons.heart_outline;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => selectedClassification = cls),
                            child: Container(
                              margin: EdgeInsets.symmetric(horizontal: 4.w),
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary
                                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    icon,
                                    size: 16.sp,
                                    color: isSelected ? Colors.white : Colors.grey,
                                  ),
                                  SizedBox(width: 6.w),
                                  WidgetText(
                                    text: label,
                                    textColor: isSelected ? Colors.white : null,
                                    fontSize: 13.sp,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ],
                              ),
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
                      hintText: 'Budget amount (e.g. 5000)',
                      prefixText: "₱ ",
                      inputFormatters: [CurrencyInputFormatter()],
                      keyboardType: TextInputType.number,
                      iconData: Ionicons.cash_outline,
                      onChanged: (_) => setModalState(() {}),
                      maxValue: 999999999,
                    ),
                    SizedBox(height: 16.h),

                    // Reset period (only for spending envelopes)
                    if (selectedEnvelopeType == 'spending') ...[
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
                    ],

                    // Save button
                    WidgetButton(
                      text: 'Create Envelope',
                      onPressed: (selectedCategory == null ||
                              amountController.text.isEmpty ||
                              (selectedCategory == 'Other' && customNameController.text.trim().isEmpty))
                          ? null
                          : () async {
                              final amount = CurrencyInputFormatter.parse(amountController.text);
                              if (amount <= 0) return;

                              if (amount > unallocated) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Insufficient Ready to Assign balance.'),
                                  ),
                                );
                                return;
                              }

                              final name = selectedCategory == 'Other'
                                  ? customNameController.text.trim()
                                  : selectedCategory!;

                              final service = ref.read(envelopeServiceProvider);
                              if (service != null) {
                                await service.addEnvelopeFromReadyToAssign(
                                  name: name,
                                  amount: amount,
                                  type: selectedEnvelopeType,
                                  category: selectedCategory!,
                                  classification: selectedClassification,
                                  resetPeriod: selectedEnvelopeType == 'spending'
                                      ? selectedResetPeriod
                                      : 'monthly',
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
          text: "Envelopes",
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
        label: const Text('Add envelope'),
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
                  _buildReadyToAssignCard(),
                  SizedBox(height: 16.h),
                  _buildEnvelopeSection(
                    title: 'Needs',
                    envelopes: envelopes
                        .where((e) => e.classification == 'needs')
                        .toList(),
                  ),
                  SizedBox(height: 20.h),
                  _buildEnvelopeSection(
                    title: 'Wants',
                    envelopes: envelopes
                        .where((e) => e.classification == 'wants')
                        .toList(),
                  ),
                  SizedBox(height: 16.h),
                  _buildRecurringExpensesEntry(),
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

  Widget _buildReadyToAssignCard() {
    final unallocated = ref.watch(unallocatedBalanceProvider);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: unallocated > 0
              ? [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)]
              : [Colors.red.shade600, Colors.red.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: (unallocated > 0 ? AppColors.primary : Colors.red)
                .withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Ionicons.wallet_outline,
                size: 20.sp,
                color: Colors.white.withValues(alpha: 0.9),
              ),
              SizedBox(width: 8.w),
              WidgetText(
                text: 'Ready to Assign',
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
                textColor: Colors.white.withValues(alpha: 0.9),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          WidgetText(
            text: formatPeso(unallocated),
            fontSize: 26.sp,
            fontWeight: FontWeight.bold,
            textColor: Colors.white,
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text: unallocated > 0
                ? 'Available for envelope budgets'
                : 'All funds have been allocated',
            fontSize: 11.sp,
            textColor: Colors.white.withValues(alpha: 0.7),
          ),
        ],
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
              text: 'No envelopes yet',
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text: 'Create envelopes for categories like Food, Transport, or Shopping to allocate your budget.',
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnvelopeSection({
    required String title,
    required List<EnvelopeModel> envelopes,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WidgetText(
          text: title,
          fontSize: 16.sp,
          fontWeight: FontWeight.bold,
        ),
        SizedBox(height: 12.h),
        if (envelopes.isEmpty)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: WidgetText(
              text: 'No $title envelopes yet',
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          )
        else
          ...envelopes.map((envelope) => Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: _buildEnvelopeListItem(envelope),
              )),
      ],
    );
  }

  Widget _buildEnvelopeListItem(EnvelopeModel envelope) {
    final spentAmount = (envelope.budgetAmount - envelope.remainingAmount)
        .clamp(0.0, double.infinity);
    final progress = envelope.budgetAmount > 0
        ? (spentAmount / envelope.budgetAmount).clamp(0.0, 1.0)
        : 0.0;
    final remaining = envelope.remainingAmount.clamp(0.0, double.infinity);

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
        showModalBottomSheet(
          context: context,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Ionicons.wallet_outline),
                  title: const Text('Fund from Wallet'),
                  subtitle: const Text('Allocate money from a wallet'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showFundEnvelopeModal(context, ref, envelope);
                  },
                ),
                ListTile(
                  leading: const Icon(Ionicons.create_outline),
                  title: const Text('Edit Budget'),
                  subtitle: const Text('Change the budget amount'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showAdjustBudgetModal(context, ref, envelope);
                  },
                ),
                ListTile(
                  leading: const Icon(Ionicons.swap_horizontal_outline),
                  title: const Text('Transfer to Envelope'),
                  subtitle: const Text('Move budget to another envelope'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showEnvelopeTransferModal(context, ref, envelope);
                  },
                ),
              ],
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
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
            // Name + spent/budget
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                WidgetText(
                  text: envelope.name,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                ),
                WidgetText(
                  text: "${formatPeso(spentAmount)} / ${formatPeso(envelope.budgetAmount)}",
                  fontSize: 13.sp,
                  textColor: Colors.blue,
                  fontWeight: FontWeight.w600,
                ),
              ],
            ),
            SizedBox(height: 10.h),

            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8.h,
                backgroundColor: Colors.blue.withValues(alpha: 0.2),
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
            ),
            SizedBox(height: 8.h),

            // Remaining
            Align(
              alignment: Alignment.centerRight,
              child: WidgetText(
                text: "${formatPeso(remaining)} left",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecurringExpensesEntry() {
    return InkWell(
      onTap: () => context.navigateTo(const RecurringExpensesScreen()),
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                Ionicons.repeat_outline,
                size: 20.sp,
                color: AppColors.primary,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: "Recurring Expenses",
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  SizedBox(height: 2.h),
                  WidgetText(
                    text: "Manage auto-deducting subscriptions & bills",
                    fontSize: 11.sp,
                    textColor: Colors.grey,
                  ),
                ],
              ),
            ),
            Icon(
              Ionicons.chevron_forward_outline,
              size: 18.sp,
              color: Colors.grey,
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
