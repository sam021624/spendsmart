import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/core/helper/date_formatter.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/services/goal_service.dart';

class GoalModals {
  static void showCreateGoalModal(BuildContext context, WidgetRef ref) {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final dateController = TextEditingController();

    DateTime? selectedDate;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            left: 24.w,
            right: 24.w,
            top: 24.h,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const WidgetText(
                text: "Set a New Goal",
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              const SizedBox(height: 20),

              WidgetTextField(
                controller: titleController,
                hintText: "Goal Title (e.g. Dream House)",
                iconData: Ionicons.trophy_outline,
              ),
              const SizedBox(height: 12),

              WidgetTextField(
                controller: amountController,
                hintText: "How much do you need?",
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
              ),
              const SizedBox(height: 12),

              GestureDetector(
                onTap: () async {
                  DateTime? pickedDate = await showDatePicker(
                    context: context,
                    initialDate: selectedDate ?? DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2035),
                  );

                  if (pickedDate != null) {
                    setModalState(() {
                      selectedDate = pickedDate;
                      dateController.text = formatDate(pickedDate);
                    });
                  }
                },
                child: AbsorbPointer(
                  child: WidgetTextField(
                    controller: dateController,
                    hintText: "Target Date",
                    iconData: Ionicons.calendar_outline,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              WidgetButton(
                text: "Create Goal",
                onPressed: () async {
                  final title = titleController.text.trim();
                  final target = double.tryParse(amountController.text) ?? 0;
                  final dateDisplay = dateController.text;

                  if (title.isNotEmpty &&
                      target > 0 &&
                      dateDisplay.isNotEmpty) {
                    await ref
                        .read(goalServiceProvider)
                        ?.createGoal(
                          title: title,
                          target: target,
                          deadline: dateDisplay,
                          iconCode: Ionicons.star.codePoint,
                          color: Colors.indigo,
                        );
                    if (context.mounted) Navigator.pop(context);
                  }
                },
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  static void showEditGoalModal(
    BuildContext context,
    WidgetRef ref,
    GoalModel goal,
  ) {
    final titleController = TextEditingController(text: goal.title);
    final targetController = TextEditingController(
      text: goal.targetAmount.toString(),
    );

    final dateController = TextEditingController(text: goal.deadline);
    DateTime selectedDate = DateTime.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            left: 24.w,
            right: 24.w,
            top: 24.h,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const WidgetText(
                text: "Edit Savings Goal",
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              const SizedBox(height: 20),

              WidgetTextField(
                controller: titleController,
                hintText: "Goal Title",
                iconData: Ionicons.pencil_outline,
              ),
              const SizedBox(height: 12),
              WidgetTextField(
                controller: targetController,
                hintText: "Target Amount",
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
              ),
              const SizedBox(height: 12),

              GestureDetector(
                onTap: () async {
                  DateTime? pickedDate = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2035),
                  );

                  if (pickedDate != null) {
                    setModalState(() {
                      selectedDate = pickedDate;
                      dateController.text = formatDate(pickedDate);
                    });
                  }
                },
                child: AbsorbPointer(
                  child: WidgetTextField(
                    controller: dateController,
                    hintText: "Target Date",
                    iconData: Ionicons.calendar_outline,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              WidgetButton(
                text: "Update Goal",
                onPressed: () async {
                  final service = ref.read(goalServiceProvider);
                  if (service != null) {
                    await service.updateGoal(
                      goalId: goal.id,
                      title: titleController.text.trim(),
                      targetAmount:
                          double.tryParse(targetController.text) ??
                          goal.targetAmount,
                      deadline: dateController.text,
                      colorValue: goal.colorValue,
                      iconCode: goal.iconCode,
                    );
                    if (context.mounted) Navigator.pop(context);
                  }
                },
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}
