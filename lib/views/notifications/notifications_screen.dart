import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/notification_model.dart';
import 'package:spendsmart/views/envelope/presentation/envelope_detail_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox();

    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Notifications",
          fontWeight: FontWeight.bold,
        ),
        actions: [
          TextButton(
            onPressed: () => _markAllRead(uid),
            child: WidgetText(
              text: "Mark all read",
              fontSize: 12.sp,
              textColor: Colors.grey,
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: ref.snapshots(),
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
                  Icon(
                    Ionicons.notifications_off_outline,
                    size: 48.sp,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 12.h),
                  const WidgetText(
                    text: "No notifications yet",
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
              final notification =
                  NotificationModel.fromMap(data, docs[i].id);

              return GestureDetector(
                onTap: () => _onNotificationTap(
                  context,
                  uid,
                  docs[i].id,
                  notification,
                ),
                child: _NotificationTile(notification: notification),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _markRead(String uid, String docId) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(docId)
        .update({'isRead': true});
  }

  Future<void> _onNotificationTap(
    BuildContext context,
    String uid,
    String docId,
    NotificationModel notification,
  ) async {
    // Mark notification as read
    await _markRead(uid, docId);

    // Navigate to the relevant bill/envelope for actionable notifications.
    if ((notification.type == NotificationType.thresholdAlert ||
            notification.type == NotificationType.aiPrediction ||
            notification.type == NotificationType.billReminder) &&
        notification.envelopeId != null) {
      final envelopeDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('envelopes')
          .doc(notification.envelopeId)
          .get();

      if (envelopeDoc.exists && context.mounted) {
        final envelope = EnvelopeModel.fromMap({
          ...envelopeDoc.data()!,
          'id': envelopeDoc.id,
        });
        context.navigateTo(EnvelopeDetailScreen(envelope: envelope));
      }
    }
  }

  Future<void> _markAllRead(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .get();
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationModel notification;

  const _NotificationTile({required this.notification});

  @override
  Widget build(BuildContext context) {
    final isRead = notification.isRead;

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: isRead
            ? Theme.of(context).cardColor
            : Theme.of(context)
                .colorScheme
                .primary
                .withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isRead
              ? Colors.grey.withValues(alpha: 0.1)
              : Theme.of(context)
                  .colorScheme
                  .primary
                  .withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12.w,
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: isRead
                  ? Colors.grey.withValues(alpha: 0.1)
                  : Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              notification.icon,
              size: 18.sp,
              color: isRead
                  ? Colors.grey
                  : Theme.of(context).colorScheme.primary,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: notification.title,
                  fontWeight:
                      isRead ? FontWeight.normal : FontWeight.bold,
                  fontSize: 13.sp,
                ),
                SizedBox(height: 2.h),
                WidgetText(
                  text: notification.body,
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 4.h),
                WidgetText(
                  text: _formatDate(notification.createdAt),
                  fontSize: 10.sp,
                  textColor: Colors.grey,
                ),
              ],
            ),
          ),
          if (!isRead)
            Container(
              width: 8.w,
              height: 8.w,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    return "${dt.day}/${dt.month}/${dt.year}";
  }
}
