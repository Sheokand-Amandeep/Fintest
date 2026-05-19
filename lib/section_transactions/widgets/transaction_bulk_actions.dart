import 'package:flutter/material.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

class TransactionBulkActions {
  static Future<void> showDeleteDialog({
    required BuildContext context,
    required List<int> ids,
    required TransactionController controller,
    required VoidCallback onSuccess,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Delete Transactions"),
        content: Text("Are you sure you want to delete ${ids.length} transactions?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      for (var id in ids) {
        await controller.deleteTransaction(id);
      }
      onSuccess();
    }
  }

  static Future<void> showToggleActiveDialog({
    required BuildContext context,
    required List<int> ids,
    required bool targetState,
    required TransactionController controller,
    required VoidCallback onSuccess,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(targetState ? "Show Transactions" : "Hide Transactions"),
        content: Text("Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} transactions?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(targetState ? "Show" : "Hide"),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.toggleActive(ids, targetState);
      onSuccess();
    }
  }

  static PreferredSizeWidget buildAppBar({
    required BuildContext context,
    required Set<int> selectedIds,
    required AuthController authController,
    required TransactionController transactionController,
    required VoidCallback onClearSelection,
    required VoidCallback onSuccess,
  }) {
    return AppBar(
      title: Text("${selectedIds.length} selected"),
      actions: [
        if (authController.can(AppPermission.dbTransactionToggleActive)) ...[
          IconButton(
            icon: const Icon(Icons.visibility_off_outlined),
            tooltip: "Hide",
            onPressed: () => showToggleActiveDialog(
              context: context,
              ids: selectedIds.toList(),
              targetState: false,
              controller: transactionController,
              onSuccess: onSuccess,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.visibility_outlined),
            tooltip: "Show",
            onPressed: () => showToggleActiveDialog(
              context: context,
              ids: selectedIds.toList(),
              targetState: true,
              controller: transactionController,
              onSuccess: onSuccess,
            ),
          ),
        ],
        if (authController.can(AppPermission.dbTransactionDelete))
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => showDeleteDialog(
              context: context,
              ids: selectedIds.toList(),
              controller: transactionController,
              onSuccess: onSuccess,
            ),
          ),
        IconButton(
          icon: const Icon(Icons.close),
          onPressed: onClearSelection,
        ),
      ],
    );
  }
}
