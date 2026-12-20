import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';

Future<DateTime?> showMotionAwareDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  return showDialog<DateTime>(
    context: context,
    animationStyle: AppMotion.reducedMotionOverride(context),
    builder: (_) => DatePickerDialog(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}

Future<TimeOfDay?> showMotionAwareTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) {
  return showDialog<TimeOfDay>(
    context: context,
    animationStyle: AppMotion.reducedMotionOverride(context),
    builder: (_) => TimePickerDialog(initialTime: initialTime),
  );
}
