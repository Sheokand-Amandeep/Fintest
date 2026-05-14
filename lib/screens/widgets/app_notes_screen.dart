import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppNotesScreen extends StatefulWidget {
  const AppNotesScreen({super.key});

  @override
  State<AppNotesScreen> createState() => _AppNotesScreenState();
}

class _AppNotesScreenState extends State<AppNotesScreen> {
  static const String _notesKey = 'app_change_notes';

  final TextEditingController _notesController = TextEditingController();
  Timer? _saveTimer;
  bool _isLoading = true;
  late final ValueNotifier<bool> _loadingNotifier;

  @override
  void initState() {
    super.initState();
    _loadingNotifier = ValueNotifier<bool>(true);
    _notesController.addListener(_onNotesChanged);
    _loadNotes();
  }

  void _onNotesChanged() {
    if (_isLoading) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(_persistNotes());
    });
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    _notesController.text = prefs.getString(_notesKey) ?? '';
    if (!mounted) return;
    _isLoading = false;
    _loadingNotifier.value = false;
  }

  Future<void> _persistNotes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notesKey, _notesController.text);
  }

  Future<void> _clearNotes() async {
    if (_notesController.text.isEmpty) return;

    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Notes'),
        content: const Text('Remove all saved app notes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (shouldClear != true) return;

    _saveTimer?.cancel();
    _notesController.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_notesKey);
  }

  @override
  void dispose() {
    _notesController.removeListener(_onNotesChanged);
    _saveTimer?.cancel();
    unawaited(_persistNotes());
    _notesController.dispose();
    _loadingNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<bool>(
      valueListenable: _loadingNotifier,
      builder: (context, loading, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'App Notes',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              IconButton(
                onPressed: _clearNotes,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Clear Notes',
              ),
            ],
          ),
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: TextField(
                      controller: _notesController,
                      autofocus: true,
                      expands: true,
                      maxLines: null,
                      minLines: null,
                      textAlignVertical: TextAlignVertical.top,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 17,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: 'One idea per line',
                        filled: true,
                        fillColor: colorScheme.surface,
                        contentPadding: const EdgeInsets.all(16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: colorScheme.outline.withValues(alpha: 0.3),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: colorScheme.outline.withValues(alpha: 0.25),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: colorScheme.primary,
                            width: 1.5,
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
}
