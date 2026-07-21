import 'package:flutter/material.dart';

class CalculatorKeyboard extends StatelessWidget {
  final Function(String) onKeyPressed;
  final VoidCallback onClear;
  final VoidCallback onBackspace;
  final VoidCallback onDone;

  const CalculatorKeyboard({
    super.key,
    required this.onKeyPressed,
    required this.onClear,
    required this.onBackspace,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Define the button layout grid
    final List<List<dynamic>> keys = [
      ['%', '÷','×', '⌫'],       // 'C' can also be added to clear whole number
      ['7', '8', '9', '-'],
      ['4', '5', '6', '+'],
      ['1', '2', '3', '.'],
      ['(', '0', ')', 'Done'],
    ];

    return Container(
      padding: const EdgeInsets.only(top: 8, bottom: 16, left: 16, right: 16),
      decoration: BoxDecoration(
        color: isDark ? colorScheme.surfaceContainer : Colors.grey[100],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: keys.map((row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: Row(
              children: row.map((key) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6.0),
                    child: _buildButton(context, key),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildButton(BuildContext context, dynamic key) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isSpecial = key == 'C' || key == '⌫' || key == 'Done';
    final isOperator = key == '÷' || key == '×' || key == '−' || key == '+' || key == '(' || key == ')' || key == '%';

    // Color logic
    Color buttonColor;
    Color textColor;

    if (isSpecial && key == 'Done') {
      buttonColor = colorScheme.primary;
      textColor = colorScheme.onPrimary;
    } else {
      buttonColor = isDark ? colorScheme.surfaceContainerHigh : Colors.white;
      if (isOperator || isSpecial) {
        textColor = const Color(0xFFFF8C00); // Premium orange accent color matching the image
      } else {
        textColor = colorScheme.onSurface;
      }
    }

    Widget content;
    if (key == '⌫') {
      content = Icon(
        Icons.backspace_outlined,
        color: textColor,
        size: 20,
      );
    } else if (key == 'Done') {
      content = Icon(
        Icons.check_rounded,
        color: textColor,
        size: 24,
      );
    } else {
      content = Text(
        key.toString(),
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 22,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      );
    }

    return Material(
      color: buttonColor,
      borderRadius: BorderRadius.circular(16),
      elevation: isDark ? 0 : 1,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      child: InkWell(
        onTap: () {
          if (key == 'C') {
            onClear();
          } else if (key == '⌫') {
            onBackspace();
          } else if (key == 'Done') {
            onDone();
          } else {
            // Map visual operator to actual math char
            String val = key.toString();
            if (val == '÷') val = '/';
            if (val == '×') val = '*';
            if (val == '−') val = '-';
            if (val == '%') val = '%';
            onKeyPressed(val);
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 54,
          alignment: Alignment.center,
          child: content,
        ),
      ),
    );
  }
}
