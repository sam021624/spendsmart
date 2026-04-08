import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class ActivityLogScreen extends StatelessWidget {
  const ActivityLogScreen({super.key});

  IconData _iconFor(String type) {
    switch (type) {
      case 'envelopeCreated':
        return Ionicons.add_circle_outline;
      case 'envelopeDeleted':
        return Ionicons.trash_outline;
      case 'budgetAdjusted':
        return Ionicons.swap_horizontal_outline;
      case 'expenseLogged':
        return Ionicons.arrow_down_circle_outline;
      case 'billPaid':
        return Ionicons.checkmark_circle_outline;
      case 'incomeDeposited':
        return Ionicons.cash_outline;
      case 'goalCreated':
        return Ionicons.flag_outline;
      case 'goalAllocated':
        return Ionicons.trending_up_outline;
      case 'savingsDeposited':
        return Ionicons.wallet_outline;
      case 'categoryChanged':
        return Ionicons.pricetag_outline;
      default:
        return Ionicons.ellipse_outline;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'envelopeCreated':
        return Colors.green;
      case 'envelopeDeleted':
        return Colors.red;
      case 'budgetAdjusted':
        return Colors.blue;
      case 'expenseLogged':
        return Colors.orange;
      case 'billPaid':
        return Colors.teal;
      case 'incomeDeposited':
        return Colors.green;
      case 'goalCreated':
        return Colors.purple;
      case 'goalAllocated':
        return Colors.indigo;
      case 'savingsDeposited':
        return Colors.cyan;
      case 'categoryChanged':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox();

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Activity Log",
          fontWeight: FontWeight.bold,
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('activityLog')
            .orderBy('createdAt', descending: true)
            .limit(100)
            .snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Ionicons.time_outline, size: 48.sp, color: Colors.grey),
                  SizedBox(height: 12.h),
                  const WidgetText(
                    text: "No activity yet",
                    textColor: Colors.grey,
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: EdgeInsets.all(16.w),
            itemCount: docs.length,
            separatorBuilder: (_, __) => SizedBox(height: 8.h),
            itemBuilder: (context, i) {
              final data = docs[i].data() as Map<String, dynamic>;
              final type = data['type'] as String? ?? '';
              final description = data['description'] as String? ?? '';
              final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
              final color = _colorFor(type);

              return Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  spacing: 12.w,
                  children: [
                    Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(_iconFor(type), color: color, size: 18.sp),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          WidgetText(text: description, fontSize: 13.sp),
                          if (createdAt != null)
                            WidgetText(
                              text: _formatRelative(createdAt),
                              fontSize: 11.sp,
                              textColor: Colors.grey,
                            ),
                        ],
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

  String _formatRelative(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return formatDate(dt);
  }
}
