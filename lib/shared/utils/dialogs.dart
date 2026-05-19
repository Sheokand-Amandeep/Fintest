import 'package:flutter/material.dart';

Future<void> showBulkOperationDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  required Future<void> Function(BuildContext dialogContext) onConfirm,
  String cancelLabel = "Cancel",
  bool destructive = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => onConfirm(dialogContext),
          child: Text(
            confirmLabel,
            style: destructive ? const TextStyle(color: Colors.red) : null,
          ),
        ),
      ],
    ),
  );
}

Future<void> showInfoDialog({
  required BuildContext context,
  required String title,
  required String message,
  String buttonLabel = "OK",
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(buttonLabel),
        ),
      ],
    ),
  );
}
