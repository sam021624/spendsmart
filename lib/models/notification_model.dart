import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum NotificationType {
  announcement,
  thresholdAlert,
  recurringExpenseConfirmation,
  recurringExpenseFailure,
  aiPrediction,
  billReminder;

  /// Converts the enum to the Firestore string representation.
  String toFirestoreString() {
    switch (this) {
      case NotificationType.announcement:
        return 'announcement';
      case NotificationType.thresholdAlert:
        return 'threshold_alert';
      case NotificationType.recurringExpenseConfirmation:
        return 'recurring_confirmation';
      case NotificationType.recurringExpenseFailure:
        return 'recurring_failure';
      case NotificationType.aiPrediction:
        return 'ai_prediction';
      case NotificationType.billReminder:
        return 'bill_reminder';
    }
  }

  /// Parses a Firestore string into a NotificationType.
  /// Defaults to [announcement] if the string is unrecognized or null.
  static NotificationType fromFirestoreString(String? value) {
    switch (value) {
      case 'announcement':
        return NotificationType.announcement;
      case 'threshold_alert':
        return NotificationType.thresholdAlert;
      case 'recurring_confirmation':
        return NotificationType.recurringExpenseConfirmation;
      case 'recurring_failure':
        return NotificationType.recurringExpenseFailure;
      case 'ai_prediction':
        return NotificationType.aiPrediction;
      case 'bill_reminder':
        return NotificationType.billReminder;
      default:
        return NotificationType.announcement;
    }
  }
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final DateTime createdAt;
  final bool isRead;
  final String? envelopeId;
  final int? thresholdLevel;
  final double? projectedOverspend;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.isRead = false,
    this.envelopeId,
    this.thresholdLevel,
    this.projectedOverspend,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'body': body,
      'type': type.toFirestoreString(),
      'createdAt': createdAt.toIso8601String(),
      'isRead': isRead,
      if (envelopeId != null) 'envelopeId': envelopeId,
      if (thresholdLevel != null) 'thresholdLevel': thresholdLevel,
      if (projectedOverspend != null) 'projectedOverspend': projectedOverspend,
    };
  }

  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    DateTime parsedDate;
    if (map['createdAt'] is Timestamp) {
      parsedDate = (map['createdAt'] as Timestamp).toDate();
    } else if (map['createdAt'] is String) {
      parsedDate = DateTime.parse(map['createdAt']);
    } else {
      parsedDate = DateTime.now();
    }

    return NotificationModel(
      id: id,
      title: map['title'] ?? '',
      body: map['body'] ?? '',
      type: NotificationType.fromFirestoreString(map['type']),
      createdAt: parsedDate,
      isRead: map['isRead'] ?? false,
      envelopeId: map['envelopeId'],
      thresholdLevel: (map['thresholdLevel'] as num?)?.toInt(),
      projectedOverspend: (map['projectedOverspend'] as num?)?.toDouble(),
    );
  }

  /// Returns the appropriate icon based on the notification type.
  IconData get icon {
    switch (type) {
      case NotificationType.announcement:
        return Icons.campaign;
      case NotificationType.thresholdAlert:
        return Icons.warning;
      case NotificationType.recurringExpenseConfirmation:
        return Icons.repeat;
      case NotificationType.recurringExpenseFailure:
        return Icons.error_outline;
      case NotificationType.aiPrediction:
        return Icons.lightbulb;
      case NotificationType.billReminder:
        return Icons.calendar_today;
    }
  }
}
