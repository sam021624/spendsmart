import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/payment_transaction_model.dart';

class PaymentHistoryScreen extends StatelessWidget {
  const PaymentHistoryScreen({super.key});

  Stream<List<PaymentTransactionModel>> _stream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return Stream.value([]);
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('paymentTransactions')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => PaymentTransactionModel.fromMap(d.data()))
              .toList(),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Payment History",
          fontWeight: FontWeight.bold,
        ),
      ),
      body: StreamBuilder<List<PaymentTransactionModel>>(
        stream: _stream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final transactions = snapshot.data ?? [];
          if (transactions.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Ionicons.receipt_outline,
                    size: 48.sp,
                    color: Colors.grey.shade300,
                  ),
                  SizedBox(height: 12.h),
                  WidgetText(
                    text: "No payment history yet",
                    textColor: Colors.grey,
                    fontSize: 13.sp,
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: EdgeInsets.all(16.w),
            itemCount: transactions.length,
            separatorBuilder: (_, __) => SizedBox(height: 8.h),
            itemBuilder: (context, index) =>
                _buildTile(context, transactions[index]),
          );
        },
      ),
    );
  }

  Widget _buildTile(BuildContext context, PaymentTransactionModel tx) {
    final isPaid = tx.status == PaymentStatus.paid;
    final statusColor = isPaid ? Colors.green : Colors.orange;
    final statusLabel = isPaid ? "Paid" : "Pending";

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6.h,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: tx.planName,
                fontWeight: FontWeight.bold,
                fontSize: 13.sp,
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: WidgetText(
                  text: statusLabel,
                  fontSize: 10.sp,
                  textColor: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          WidgetText(
            text: formatPeso(tx.amount),
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            textColor: AppColors.primary,
          ),
          Row(
            children: [
              Icon(Ionicons.calendar_outline, size: 12.sp, color: Colors.grey),
              SizedBox(width: 4.w),
              WidgetText(
                text: formatDate(tx.createdAt),
                fontSize: 11.sp,
                textColor: Colors.grey,
              ),
              if (tx.paidAt != null) ...[
                SizedBox(width: 8.w),
                Icon(
                  Ionicons.checkmark_circle_outline,
                  size: 12.sp,
                  color: Colors.green,
                ),
                SizedBox(width: 4.w),
                WidgetText(
                  text: "Paid ${formatDate(tx.paidAt!)}",
                  fontSize: 11.sp,
                  textColor: Colors.green,
                ),
              ],
            ],
          ),
          if (tx.subscriptionExpiry != null)
            Row(
              children: [
                Icon(Ionicons.time_outline, size: 12.sp, color: Colors.grey),
                SizedBox(width: 4.w),
                WidgetText(
                  text: "Valid until ${formatDate(tx.subscriptionExpiry!)}",
                  fontSize: 11.sp,
                  textColor: Colors.grey,
                ),
              ],
            ),
          const Divider(height: 1),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: tx.txId));
              WidgetSnackbar.showSuccess(
                context: context,
                message: "Transaction ID copied!",
              );
            },
            child: Row(
              children: [
                Icon(
                  Ionicons.copy_outline,
                  size: 12.sp,
                  color: AppColors.primary,
                ),
                SizedBox(width: 6.w),
                WidgetText(
                  text: tx.txId,
                  fontSize: 11.sp,
                  textColor: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
                SizedBox(width: 4.w),
                WidgetText(
                  text: "(tap to copy)",
                  fontSize: 10.sp,
                  textColor: Colors.grey,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
