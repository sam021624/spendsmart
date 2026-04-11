import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/user_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/services/activity_log_service.dart';
import 'package:spendsmart/services/ai_service.dart';
import 'package:spendsmart/views/bills/presentation/bills_screen.dart';
import 'package:spendsmart/views/envelope/presentation/envelope_detail_screen.dart';
import 'package:spendsmart/views/notifications/notifications_screen.dart';
import 'package:spendsmart/views/envelope/widgets/budget_modal.dart';
import '../../../providers/envelop_provider.dart';

class EnvelopeScreen extends ConsumerStatefulWidget {
  const EnvelopeScreen({super.key});

  @override
  ConsumerState<EnvelopeScreen> createState() => _EnvelopeScreenState();
}

class _EnvelopeScreenState extends ConsumerState<EnvelopeScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController amountController = TextEditingController();

  @override
  void dispose() {
    nameController.dispose();
    amountController.dispose();
    super.dispose();
  }

  Color _getProgressColor(double progress) {
    if (progress >= 1.0) return Colors.red;
    if (progress >= 0.9) return Colors.orange;
    if (progress >= 0.7) return Colors.yellow.shade700;
    return Colors.blue;
  }

  void _showCreateEnvelopeModal() {
    bool isBill = false;
    String selectedCategory = "AI";

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        final unallocated = ref.watch(unallocatedBalanceProvider);

        return StatefulBuilder(
          builder: (context, setModalState) {
            String? amountError;
            final amountText = amountController.text.trim();
            final enteredAmount = CurrencyInputFormatter.parse(amountText);

            if (enteredAmount > 0) {
              if (unallocated <= 0) {
                amountError = "No unallocated funds available.";
              } else if (enteredAmount > unallocated) {
                amountError = "Exceeds available ${formatPeso(unallocated)}";
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 20.w,
                right: 20.w,
                top: 20.h,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12.h,
                children: [
                  WidgetText(
                    text: "Create Envelope",
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  WidgetText(
                    text: "Available: ${formatPeso(unallocated)}",
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                  WidgetTextField(
                    controller: nameController,
                    iconData: Ionicons.pricetag_outline,
                    hintText: 'Envelope Name (e.g. Food)',
                  ),
                  WidgetTextField(
                    controller: amountController,
                    hintText: 'Budget Amount (e.g. 500)',
                    prefixText: "₱ ",
                    inputFormatters: [CurrencyInputFormatter()],
                    keyboardType: TextInputType.number,
                    iconData: Ionicons.cash_outline,
                    onChanged: (val) => setModalState(() {}),
                    maxValue: 999999999,
                  ),
                  if (amountError != null)
                    WidgetText(
                      text: amountError,
                      textColor: Colors.red,
                      fontSize: 10.sp,
                    ),
                  const WidgetText(
                    text: "Category",
                    fontWeight: FontWeight.bold,
                  ),
                  Row(
                    children: ["AI", "Needs", "Wants"].map((cat) {
                      bool isSelected = selectedCategory == cat;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              setModalState(() => selectedCategory = cat),
                          child: Container(
                            margin: EdgeInsets.symmetric(horizontal: 4.w),
                            padding: EdgeInsets.symmetric(vertical: 10.h),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            alignment: Alignment.center,
                            child: WidgetText(
                              text: cat == "AI" ? "🪄 AI" : cat,
                              textColor: isSelected ? Colors.white : null,
                              fontSize: 12.sp,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  Row(
                    children: [
                      Checkbox(
                        value: isBill,
                        onChanged: (val) => setModalState(() => isBill = val!),
                      ),
                      const WidgetText(text: "Is this a Monthly Bill?"),
                    ],
                  ),
                  WidgetButton(
                    text: 'Save Envelope',
                    onPressed:
                        (amountError != null || nameController.text.isEmpty)
                        ? null
                        : () async {
                            final name = nameController.text.trim();
                            final amount = CurrencyInputFormatter.parse(
                              amountController.text,
                            );

                            final service = ref.read(envelopeServiceProvider);
                            if (service != null) {
                              await service.addEnvelope(
                                name: name,
                                amount: amount,
                                type: isBill ? 'bill' : 'spending',
                                category: selectedCategory,
                                dueDate: isBill ? DateTime.now() : null,
                              );
                              nameController.clear();
                              amountController.clear();
                              if (context.mounted) Navigator.pop(context);
                            }
                          },
                  ),
                ],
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
    final unallocated = ref.watch(unallocatedBalanceProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "My Envelopes",
          fontWeight: FontWeight.bold,
        ),
        actions: [
          IconButton(
            onPressed: () => context.navigateTo(const NotificationsScreen()),
            icon: const Icon(Ionicons.notifications_outline),
          ),
        ],
      ),
      body: envelopesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text("Error: $err")),
        data: (envelopes) {
          double totalBalance = envelopes.fold(
            0,
            (sum, env) => sum + env.remainingAmount,
          );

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
                spacing: 8.h,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTotalBalanceCard(totalBalance, unallocated),
                  SizedBox(height: 8.h),
                  ..._buildGroupedEnvelopes(envelopes),
                  _buildAddEnvelopeCTA(),
                  _buildAITip(ref),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildGroupedEnvelopes(List<EnvelopeModel> envelopes) {
    final needs = envelopes
        .where(
          (e) =>
              e.category == 'Needs' || e.category == 'Need' || e.type == 'bill',
        )
        .toList();
    final wants = envelopes
        .where((e) => e.category == 'Wants' || e.category == 'Want')
        .toList();
    final other = envelopes
        .where(
          (e) =>
              e.category != 'Needs' &&
              e.category != 'Need' &&
              e.category != 'Wants' &&
              e.category != 'Want' &&
              e.type != 'bill',
        )
        .toList();

    final widgets = <Widget>[];

    if (needs.isNotEmpty) {
      widgets.add(
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            WidgetText(
              text: "Needs",
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
            ),
            Row(
              children: [
                Icon(Icons.touch_app_outlined, size: 12.sp, color: Colors.grey),
                SizedBox(width: 3.w),
                WidgetText(
                  text: "Hold to adjust",
                  fontSize: 10.sp,
                  textColor: Colors.grey,
                ),
              ],
            ),
          ],
        ),
      );
      widgets.addAll(needs.map((e) => _buildEnvelopeItem(e)));
    }
    if (wants.isNotEmpty) {
      widgets.add(SizedBox(height: 4.h));
      widgets.add(
        WidgetText(text: "Wants", fontSize: 14.sp, fontWeight: FontWeight.bold),
      );
      widgets.addAll(wants.map((e) => _buildEnvelopeItem(e)));
    }
    if (other.isNotEmpty) {
      widgets.add(SizedBox(height: 4.h));
      widgets.add(
        WidgetText(text: "Other", fontSize: 14.sp, fontWeight: FontWeight.bold),
      );
      widgets.addAll(other.map((e) => _buildEnvelopeItem(e)));
    }

    return widgets;
  }

  Widget _buildTotalBalanceCard(double totalAvailable, double unallocated) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.black,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WidgetText(text: "Total Available", textColor: Colors.white70),
          SizedBox(height: 8.h),
          WidgetText(
            text: "${formatPeso(totalAvailable)}",
            textColor: Colors.white,
            fontSize: 26.sp,
            fontWeight: FontWeight.bold,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: "${formatPeso(unallocated)} Unallocated",
                fontSize: 12.sp,
                textColor: unallocated < 0
                    ? Colors.redAccent
                    : Colors.greenAccent,
              ),
              ElevatedButton(
                onPressed: () => _showDepositModal(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text("+ Deposit"),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showDepositModal() {
    final userData = ref.read(userDataProvider).value;
    final currentIncome = userData?.monthlyIncome ?? 0.0;
    final currentSavings = userData?.totalSavings ?? 0.0;
    final incomePerPeriod = userData?.incomePerPeriod ?? 0.0;
    final payFrequency = userData?.payFrequency ?? PayFrequency.monthly;

    final controller = TextEditingController(
      text: incomePerPeriod > 0 ? incomePerPeriod.toStringAsFixed(2) : '',
    );
    final unallocated = ref.watch(unallocatedBalanceProvider);
    bool isFromSavings = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            left: 20.w,
            right: 20.w,
            top: 20.h,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12.h,
            children: [
              const WidgetText(text: "Add Funds", fontWeight: FontWeight.bold),

              if (incomePerPeriod > 0) ...[
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 8.h,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Ionicons.calendar_outline,
                        size: 14.sp,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: WidgetText(
                          text:
                              "Expected ${payFrequency.label.toLowerCase()} income: ${formatPeso(incomePerPeriod)}",
                          fontSize: 11.sp,
                          textColor: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Source toggle
              Container(
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: WidgetButton(
                        text: "New Income",
                        color: !isFromSavings
                            ? AppColors.primary
                            : Colors.transparent,
                        textColor: !isFromSavings
                            ? Colors.white
                            : AppColors.primary,
                        onPressed: () =>
                            setModalState(() => isFromSavings = false),
                      ),
                    ),
                    Expanded(
                      child: WidgetButton(
                        text: "From Savings",
                        color: isFromSavings
                            ? AppColors.primary
                            : Colors.transparent,
                        textColor: isFromSavings
                            ? Colors.white
                            : AppColors.primary,
                        onPressed: () =>
                            setModalState(() => isFromSavings = true),
                      ),
                    ),
                  ],
                ),
              ),

              WidgetText(
                text: isFromSavings
                    ? "Savings vault: ${formatPeso(currentSavings)}"
                    : "Current balance: ${formatPeso(unallocated)}",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),

              WidgetTextField(
                controller: controller,
                hintText: "Enter amount",
                prefixText: "₱ ",
                inputFormatters: [CurrencyInputFormatter()],
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
                maxValue: 999999999,
              ),

              WidgetButton(
                text: isFromSavings ? "Withdraw from Savings" : "Add to Funds",
                onPressed: () async {
                  final amount = CurrencyInputFormatter.parse(controller.text);
                  final uid = FirebaseAuth.instance.currentUser?.uid;
                  if (uid == null || amount <= 0) return;

                  if (isFromSavings) {
                    if (amount > currentSavings) {
                      WidgetSnackbar.showError(
                        context: context,
                        message: "Insufficient savings balance.",
                      );
                      return;
                    }
                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(uid)
                        .update({
                          'totalSavings': currentSavings - amount,
                          'monthlyIncome': currentIncome + amount,
                        });
                    await ActivityLogService.log(
                      type: ActivityType.savingsDeposited,
                      description:
                          'Withdrew \u20B1${amount.toStringAsFixed(2)} from savings to income',
                      metadata: {'amount': amount},
                    );
                  } else {
                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(uid)
                        .update({'monthlyIncome': currentIncome + amount});
                    await ActivityLogService.log(
                      type: ActivityType.incomeDeposited,
                      description:
                          'Deposited \u20B1${amount.toStringAsFixed(2)} income',
                      metadata: {'amount': amount},
                    );
                  }
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEnvelopeItem(EnvelopeModel envelope) {
    double spentAmount = envelope.budgetAmount - envelope.remainingAmount;
    double progress = envelope.budgetAmount > 0
        ? (spentAmount / envelope.budgetAmount)
        : 0;
    Color progressColor = _getProgressColor(progress);
    final bool isNotAllocated = envelope.budgetAmount <= 0;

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
        padding: EdgeInsets.all(12.w),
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
          spacing: 8.h,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                WidgetText(text: envelope.name, fontWeight: FontWeight.bold),
                WidgetText(
                  text: isNotAllocated
                      ? "UNALLOCATED"
                      : "${formatPeso(spentAmount)} / ${formatPeso(envelope.budgetAmount)}",
                  textColor: isNotAllocated ? Colors.grey : progressColor,
                  fontSize: 10.sp,
                  fontWeight: isNotAllocated
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8.h,
                backgroundColor: progressColor.withValues(alpha: 0.1),
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: WidgetText(
                text: "${formatPeso(envelope.remainingAmount)} left",
                fontSize: 10.sp,
                textColor: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddEnvelopeCTA() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? Colors.grey : Colors.black;
    return DottedBorder(
      options: RoundedRectDottedBorderOptions(
        radius: Radius.circular(16.r),
        dashPattern: const [6, 4],
        color: color,
      ),
      child: InkWell(
        onTap: () => _showCreateEnvelopeModal(),
        borderRadius: BorderRadius.circular(16.r),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: 12.h),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Ionicons.add, color: color),
              SizedBox(width: 8.w),
              WidgetText(
                text: "Add New Envelope",
                textColor: color,
                fontSize: 14.sp,
              ),
            ],
          ),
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
