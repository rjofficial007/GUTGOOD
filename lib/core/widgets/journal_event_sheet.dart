import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/models/journal/meal_log.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/utils/bottom_sheet_helper.dart';

/// Explicit user confirmation; the suggested time is never stored on dismissal.
Future<({DateTime occurredAt, String? mealId})?> showJournalEventSheet(BuildContext context, {required String title, DateTime? initialTime, List<MealLog> meals = const [], String? initialMealId}) {
  final now = DateTime.now();
  var selectedTime = (initialTime ?? now).toLocal();
  if (selectedTime.isAfter(now) || selectedTime.isBefore(DateTime(now.year - 1, now.month, now.day))) selectedTime = now;
  final choices = {
    for (final meal in meals)
      if ((meal.journalEntryId ?? meal.firestoreId) != null) (meal.journalEntryId ?? meal.firestoreId)!: meal,
  };
  var mealId = choices.containsKey(initialMealId) ? initialMealId : null;
  String? error;
  return BottomSheetHelper.showAdaptiveModalSheet<({DateTime occurredAt, String? mealId})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setState) {
        final usesCupertinoLook = AppVisualStyle.useCupertinoLook;
        final isCupertinoPlatform =
            BottomSheetHelper.usesCupertinoModalRoute(context);
        final colors = context.appColorScheme;
        final confirmButtonColor = colors.textPrimary;
        final confirmButtonTextColor = colors.cardBackground;

        void confirm() {
          if (selectedTime.isAfter(DateTime.now())) {
            setState(() => error = 'Choose a time that has already happened.');
            return;
          }
          Navigator.pop(sheetContext, (occurredAt: selectedTime, mealId: mealId));
        }

        String mealOptionLabel(MealLog meal) {
          final localTime = meal.eventTime.toLocal();
          return '${meal.items.firstOrNull ?? "Meal"} · ${MaterialLocalizations.of(context).formatMediumDate(localTime)} ${TimeOfDay.fromDateTime(localTime).format(context)}';
        }

        Widget pickerRow({
          required String label,
          required String value,
          required VoidCallback onTap,
          IconData? leadingIcon,
        }) {
          if (!usesCupertinoLook) {
            return ListTile(
              title: Text(label),
              subtitle: Text(value),
              trailing: leadingIcon == null ? null : Icon(leadingIcon),
              onTap: onTap,
            );
          }

          return cupertino.CupertinoButton(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.centerLeft,
            onPressed: onTap,
            child: Row(
              children: [
                if (leadingIcon != null) ...[
                  Icon(
                    leadingIcon,
                    size: 20,
                    color: context.appColorScheme.textSecondary,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: context.appColorScheme.textPrimary,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    value,
                    softWrap: true,
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.appColorScheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  AppIcons.chevronRight,
                  size: 14,
                  color: context.appColorScheme.textMuted,
                ),
              ],
            ),
          );
        }

        Future<void> chooseMeal() async {
          final selectedMealId = await cupertino.showCupertinoModalPopup<String>(
            context: context,
            builder: (actionContext) => cupertino.CupertinoActionSheet(
              title: const Text('Related meal (optional)'),
              actions: [
                cupertino.CupertinoActionSheetAction(
                  isDefaultAction: mealId == null,
                  onPressed: () => Navigator.of(actionContext).pop(''),
                  child: const Text('Match by confirmed time'),
                ),
                for (final choice in choices.entries)
                  cupertino.CupertinoActionSheetAction(
                    isDefaultAction: choice.key == mealId,
                    onPressed: () => Navigator.of(actionContext).pop(choice.key),
                    child: Text(mealOptionLabel(choice.value)),
                  ),
              ],
              cancelButton: cupertino.CupertinoActionSheetAction(
                onPressed: () => Navigator.of(actionContext).pop(),
                child: const Text('Cancel'),
              ),
            ),
          );
          if (selectedMealId != null) {
            setState(() => mealId = selectedMealId.isEmpty ? null : selectedMealId);
          }
        }

        return DecoratedBox(
          decoration: usesCupertinoLook
              ? BoxDecoration(
                  color: colors.cardBackground,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                )
              : const BoxDecoration(),
          child: SingleChildScrollView(
            padding: usesCupertinoLook
                ? const EdgeInsets.fromLTRB(20, 12, 20, 20)
                : const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (usesCupertinoLook) ...[
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: context.appColorScheme.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                pickerRow(
                  label: 'Date',
                  value: MaterialLocalizations.of(context).formatMediumDate(selectedTime),
                  leadingIcon: AppIcons.calendar,
                  onTap: () async {
                    final date = isCupertinoPlatform
                        ? await _showCupertinoDatePicker(
                            context,
                            title: 'Select date',
                            mode: cupertino.CupertinoDatePickerMode.date,
                            initialDateTime: selectedTime,
                            minimumDate: DateTime(now.year - 1, now.month, now.day),
                            maximumDate: now,
                          )
                        : await showDatePicker(
                            context: context,
                            initialDate: selectedTime,
                            firstDate: DateTime(now.year - 1, now.month, now.day),
                            lastDate: now,
                          );
                    if (date != null && context.mounted) setState(() => selectedTime = DateTime(date.year, date.month, date.day, selectedTime.hour, selectedTime.minute));
                  },
                ),
                pickerRow(
                  label: 'Time',
                  value: MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(selectedTime)),
                  leadingIcon: AppIcons.clock,
                  onTap: () async {
                    TimeOfDay? time;
                    if (isCupertinoPlatform) {
                      final pickedTime = await _showCupertinoDatePicker(
                        context,
                        title: 'Select time',
                        mode: cupertino.CupertinoDatePickerMode.time,
                        initialDateTime: selectedTime,
                      );
                      time = pickedTime == null
                          ? null
                          : TimeOfDay.fromDateTime(pickedTime);
                    } else {
                      time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(selectedTime),
                      );
                    }
                    final confirmedTime = time;
                    if (confirmedTime != null && context.mounted) {
                      setState(
                        () => selectedTime = DateTime(
                          selectedTime.year,
                          selectedTime.month,
                          selectedTime.day,
                          confirmedTime.hour,
                          confirmedTime.minute,
                        ),
                      );
                    }
                  },
                ),
                if (choices.isNotEmpty) ...[
                  if (isCupertinoPlatform)
                    pickerRow(
                      label: 'Related meal',
                      value: mealId == null ? 'Match by confirmed time' : mealOptionLabel(choices[mealId]!),
                      leadingIcon: AppIcons.clipboardList,
                      onTap: chooseMeal,
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Row(
                        children: [
                          Icon(
                            AppIcons.clipboardList,
                            size: 20,
                            color: context.appColorScheme.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Related meal',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                color: context.appColorScheme.textPrimary,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              initialValue: mealId ?? '',
                              isExpanded: true,
                              alignment: AlignmentDirectional.centerEnd,
                              icon: Icon(
                                AppIcons.chevronRight,
                                size: 14,
                                color: context.appColorScheme.textMuted,
                              ),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: context.appColorScheme.textSecondary,
                              ),
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: '',
                                  child: Text(
                                    'Match by confirmed time',
                                    softWrap: true,
                                  ),
                                ),
                                for (final choice in choices.entries)
                                  DropdownMenuItem(
                                    value: choice.key,
                                    child: Text(
                                      mealOptionLabel(choice.value),
                                      softWrap: true,
                                    ),
                                  ),
                              ],
                              onChanged: (value) => setState(
                                () => mealId = value == '' ? null : value,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(error!, style: AppTextStyles.inheritedStyle
                        .copyWith(
                          color: Theme.of(context).colorScheme.error,
                        )),
                  ),
                const SizedBox(height: 16),
                if (usesCupertinoLook)
                  cupertino.CupertinoButton(
                    color: confirmButtonColor,
                    borderRadius: BorderRadius.circular(14),
                    onPressed: confirm,
                    child: Text(
                      'Confirm time',
                      style: AppTextStyles.inheritedStyle
                          .copyWith(
                            color: confirmButtonTextColor,
                          ),
                    ),
                  )
                else
                  FilledButton(
                    onPressed: confirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: confirmButtonColor,
                      foregroundColor: confirmButtonTextColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Confirm time'),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<DateTime?> _showCupertinoDatePicker(
  BuildContext context, {
  required String title,
  required cupertino.CupertinoDatePickerMode mode,
  required DateTime initialDateTime,
  DateTime? minimumDate,
  DateTime? maximumDate,
}) {
  var selectedDateTime = initialDateTime;

  return cupertino.showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (pickerContext) {
      final theme = Theme.of(pickerContext);
      final height = mode == cupertino.CupertinoDatePickerMode.date ? 320.0 : 260.0;

      return Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          top: false,
          child: cupertino.CupertinoPopupSurface(
            isSurfacePainted: false,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: height,
                child: cupertino.CupertinoTheme(
                  data: cupertino.CupertinoThemeData(
                    brightness: theme.brightness,
                    primaryColor: pickerContext.appColorScheme.success,
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            cupertino.CupertinoButton(
                              onPressed: () => Navigator.pop(pickerContext),
                              child: const Text('Cancel'),
                            ),
                            Expanded(
                              child: Text(
                                title,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            cupertino.CupertinoButton(
                              onPressed: () => Navigator.pop(pickerContext, selectedDateTime),
                              child: const Text('Done'),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: cupertino.CupertinoDatePicker(
                          mode: mode,
                          initialDateTime: initialDateTime,
                          minimumDate: minimumDate,
                          maximumDate: maximumDate,
                          onDateTimeChanged: (value) => selectedDateTime = value,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
