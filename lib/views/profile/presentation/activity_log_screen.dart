import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

/// Filter categories that group related activity types.
enum ActivityFilter {
  all,
  income,
  expense,
  transfer,
  envelope,
  wallet,
  goals,
}

extension ActivityFilterLabel on ActivityFilter {
  String get label {
    switch (this) {
      case ActivityFilter.all:
        return 'All';
      case ActivityFilter.income:
        return 'Income';
      case ActivityFilter.expense:
        return 'Expense';
      case ActivityFilter.transfer:
        return 'Transfer';
      case ActivityFilter.envelope:
        return 'Envelope';
      case ActivityFilter.wallet:
        return 'Wallet';
      case ActivityFilter.goals:
        return 'Goals';
    }
  }

  /// Activity types that belong to this filter category.
  List<String> get types {
    switch (this) {
      case ActivityFilter.all:
        return [];
      case ActivityFilter.income:
        return ['incomeDeposited'];
      case ActivityFilter.expense:
        return ['expenseLogged', 'billPaid'];
      case ActivityFilter.transfer:
        return ['budgetAdjusted', 'walletTransfer'];
      case ActivityFilter.envelope:
        return ['envelopeCreated', 'envelopeDeleted', 'categoryChanged'];
      case ActivityFilter.wallet:
        return ['walletCreated', 'walletDeleted'];
      case ActivityFilter.goals:
        return ['goalCreated', 'goalAllocated', 'savingsDeposited'];
    }
  }
}

class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  final _searchController = TextEditingController();
  ActivityFilter _selectedFilter = ActivityFilter.all;
  DateTimeRange? _dateRange;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
      case 'walletCreated':
        return Ionicons.add_circle_outline;
      case 'walletDeleted':
        return Ionicons.trash_outline;
      case 'walletTransfer':
        return Ionicons.swap_horizontal_outline;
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
      case 'walletCreated':
        return Colors.green;
      case 'walletDeleted':
        return Colors.red;
      case 'walletTransfer':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  /// Applies local filtering (search text, category, date range) on the docs.
  List<QueryDocumentSnapshot> _applyFilters(
      List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final type = data['type'] as String? ?? '';
      final description = data['description'] as String? ?? '';
      final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

      // Filter by category
      if (_selectedFilter != ActivityFilter.all) {
        if (!_selectedFilter.types.contains(type)) return false;
      }

      // Filter by search query
      if (_searchQuery.isNotEmpty) {
        if (!description
            .toLowerCase()
            .contains(_searchQuery.toLowerCase())) {
          return false;
        }
      }

      // Filter by date range
      if (_dateRange != null && createdAt != null) {
        final start = _dateRange!.start;
        final end = _dateRange!.end
            .add(const Duration(hours: 23, minutes: 59, seconds: 59));
        if (createdAt.isBefore(start) || createdAt.isAfter(end)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _dateRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.primary,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.grey.shade600 : AppColors.grey;

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Activity Log",
          fontWeight: FontWeight.bold,
        ),
      ),
      body: Column(
        children: [
          // Search bar and date filter
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 14.sp,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search activities...',
                      hintStyle: TextStyle(
                          color: borderColor, fontSize: 14.sp),
                      prefixIcon: Icon(Ionicons.search_outline,
                          size: 18.sp, color: borderColor),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Ionicons.close_circle,
                                  size: 18.sp, color: borderColor),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.w, vertical: 10.h),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: borderColor),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: const BorderSide(
                            color: AppColors.primary, width: 1.5),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    onChanged: (value) {
                      setState(() => _searchQuery = value.trim());
                    },
                  ),
                ),
                SizedBox(width: 8.w),
                // Date range picker button
                InkWell(
                  onTap: _pickDateRange,
                  borderRadius: BorderRadius.circular(12.r),
                  child: Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _dateRange != null
                            ? AppColors.primary
                            : borderColor,
                      ),
                      borderRadius: BorderRadius.circular(12.r),
                      color: _dateRange != null
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : null,
                    ),
                    child: Icon(
                      Ionicons.calendar_outline,
                      size: 20.sp,
                      color: _dateRange != null
                          ? AppColors.primary
                          : borderColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Date range indicator (if selected)
          if (_dateRange != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Row(
                children: [
                  Expanded(
                    child: WidgetText(
                      text:
                          '${formatDate(_dateRange!.start)} – ${formatDate(_dateRange!.end)}',
                      fontSize: 12.sp,
                      textColor: AppColors.primary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _dateRange = null),
                    child: Icon(Ionicons.close_circle_outline,
                        size: 16.sp, color: AppColors.primary),
                  ),
                ],
              ),
            ),

          // Filter chips
          SizedBox(height: 8.h),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: ActivityFilter.values.map((filter) {
                final isSelected = _selectedFilter == filter;

                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedFilter = filter);
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: 14.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color:
                            isSelected ? AppColors.primary : borderColor,
                      ),
                    ),
                    child: WidgetText(
                      text: filter.label,
                      fontSize: 12.sp,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                      textColor: isSelected ? Colors.white : null,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          SizedBox(height: 8.h),

          // Activity list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('activityLog')
                  .orderBy('createdAt', descending: true)
                  .limit(200)
                  .snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final allDocs = snap.data?.docs ?? [];
                final docs = _applyFilters(allDocs);

                if (allDocs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Ionicons.time_outline,
                            size: 48.sp, color: Colors.grey),
                        SizedBox(height: 12.h),
                        const WidgetText(
                          text: "No activity yet",
                          textColor: Colors.grey,
                        ),
                      ],
                    ),
                  );
                }

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Ionicons.filter_outline,
                            size: 48.sp, color: Colors.grey),
                        SizedBox(height: 12.h),
                        const WidgetText(
                          text: "No results match your filters",
                          textColor: Colors.grey,
                        ),
                        SizedBox(height: 8.h),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _selectedFilter = ActivityFilter.all;
                              _dateRange = null;
                              _searchController.clear();
                              _searchQuery = '';
                            });
                          },
                          child: const Text('Clear filters'),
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
                    final description =
                        data['description'] as String? ?? '';
                    final createdAt =
                        (data['createdAt'] as Timestamp?)?.toDate();
                    final color = _colorFor(type);

                    return Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color:
                              Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(8.w),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(_iconFor(type),
                                color: color, size: 18.sp),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                WidgetText(
                                    text: description, fontSize: 13.sp),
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
          ),
        ],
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
