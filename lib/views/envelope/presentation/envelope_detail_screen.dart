import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/views/envelope/widgets/budget_modal.dart';
import 'package:spendsmart/views/envelope/widgets/delete_modal.dart';

class EnvelopeDetailScreen extends ConsumerWidget {
  final EnvelopeModel envelope;

  const EnvelopeDetailScreen({super.key, required this.envelope});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. We only need the transactions stream here.
    // The 'unallocated' math is now handled by the modal itself.
    final transactionsAsync = ref.watch(
      transactionsStreamProvider(envelope.id),
    );

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(text: envelope.name, fontWeight: FontWeight.bold),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                // FIXED: Removed unallocatedBalance parameter.
                // The modal will now fetch the fresh value via ref.watch
                showAdjustBudgetModal(context, ref, envelope);
              } else if (value == 'delete') {
                confirmDeleteEnvelope(context, ref, envelope.id);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Ionicons.create_outline, size: 18),
                    SizedBox(width: 8),
                    Text("Edit Envelope"),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Ionicons.trash_outline, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text("Delete", style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12.h,
          children: [
            _buildHeaderCard(),
            const WidgetText(
              text: "Transaction History",
              fontWeight: FontWeight.bold,
            ),
            Expanded(
              child: transactionsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(
                  child: WidgetText(
                    text: "Error loading transactions",
                    textColor: Colors.red,
                    fontSize: 12.sp,
                  ),
                ),
                data: (transactions) {
                  if (transactions.isEmpty) {
                    return _buildEmptyState();
                  }

                  return ListView.builder(
                    padding: EdgeInsets.only(top: 8.h),
                    itemCount: transactions.length,
                    itemBuilder: (context, index) {
                      final tx = transactions[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: Colors.red.withOpacity(0.1),
                          child: const Icon(
                            Ionicons.arrow_down,
                            color: Colors.red,
                            size: 20,
                          ),
                        ),
                        title: WidgetText(
                          text: tx.productName,
                          fontWeight: FontWeight.w600,
                        ),
                        subtitle: WidgetText(
                          text: DateFormat('MMM d, hh:mm a').format(tx.date),
                          fontSize: 12.sp,
                          textColor: Colors.grey,
                        ),
                        trailing: WidgetText(
                          text: "- ₱${tx.amount.toStringAsFixed(2)}",
                          textColor: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    double progress = envelope.budgetAmount > 0
        ? (envelope.remainingAmount / envelope.budgetAmount)
        : 0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WidgetText(
            text: "Remaining Balance",
            textColor: Colors.white70,
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text: "₱ ${envelope.remainingAmount.toStringAsFixed(2)}",
            textColor: Colors.white,
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
          ),
          SizedBox(height: 16.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: "Budget: ₱${envelope.budgetAmount.toInt()}",
                textColor: Colors.white,
                fontSize: 12.sp,
              ),
              WidgetText(
                text: "${(progress * 100).toInt()}% left",
                textColor: Colors.white,
                fontSize: 12.sp,
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(10.r),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6.h,
              backgroundColor: Colors.white.withOpacity(0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Ionicons.receipt_outline,
            size: 50.sp,
            color: Colors.grey.shade300,
          ),
          SizedBox(height: 8.h),
          const WidgetText(text: "No transactions yet", textColor: Colors.grey),
        ],
      ),
    );
  }
}
