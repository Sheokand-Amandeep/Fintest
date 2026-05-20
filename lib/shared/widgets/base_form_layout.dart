import 'dart:async';

import 'package:flutter/material.dart';

class BaseFormLayout extends StatelessWidget {
  static const EdgeInsets _pagePadding = EdgeInsets.fromLTRB(24, 24, 24, 120);
  static const EdgeInsets _buttonPadding = EdgeInsets.only(
    left: 24,
    right: 24,
    top: 8,
  );

  final String title;
  final Widget child;
  final String saveButtonText;
  final FutureOr<void> Function()? onSave;
  final bool isDirty;
  final List<Widget>? actions;

  const BaseFormLayout({
    super.key,
    required this.title,
    required this.child,
    required this.saveButtonText,
    this.onSave,
    this.isDirty = false,
    this.actions,
  });

  Future<bool> _onWillPop(BuildContext context) async {
    if (!isDirty) return true;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          "Unsaved Changes",
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
        ),
        content: const Text(
          "You have unsaved changes. Do you want to save them before leaving?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: Text("Discard", style: TextStyle(color: Colors.red[700])),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'cancel'),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text("Save"),
          ),
        ],
      ),
    );

    if (result == 'save' && onSave != null) {
      await onSave!();
      return false; // Result handled by onSave
    }
    return result == 'discard';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop(context);
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Outfit',
              fontWeight: FontWeight.bold,
            ),
          ),
          elevation: 0,
          actions: actions,
        ),
        body: SingleChildScrollView(padding: _pagePadding, child: child),
        bottomNavigationBar: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(
            left: _buttonPadding.left,
            right: _buttonPadding.right,
            bottom: MediaQuery.of(context).viewInsets.bottom > 0
                ? MediaQuery.of(context).viewInsets.bottom + 12
                : 24,
            top: _buttonPadding.top,
          ),
          child: SafeArea(
            top: false,
            child: ElevatedButton(
              onPressed: onSave == null ? null : () => onSave!(),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: Text(
                saveButtonText,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
