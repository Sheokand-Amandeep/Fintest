import 'package:flutter_test/flutter_test.dart';
import 'package:fintracker/ui/utils/transaction_utils.dart';

void main() {
  group('TransactionUtils.evaluateMathExpression', () {
    test('evaluates simple addition and subtraction', () {
      expect(TransactionUtils.evaluateMathExpression('100 + 50'), equals(150.0));
      expect(TransactionUtils.evaluateMathExpression('200 - 45'), equals(155.0));
    });

    test('evaluates multiplication and division with operator precedence', () {
      expect(TransactionUtils.evaluateMathExpression('10 + 5 * 2'), equals(20.0));
      expect(TransactionUtils.evaluateMathExpression('(10 + 5) * 2'), equals(30.0));
      expect(TransactionUtils.evaluateMathExpression('100 / 4'), equals(25.0));
    });

    test('evaluates percentages', () {
      expect(TransactionUtils.evaluateMathExpression('50%'), equals(0.5));
    });

    test('handles decimals and whitespace', () {
      expect(TransactionUtils.evaluateMathExpression('  12.50 + 7.50 '), equals(20.0));
    });

    test('returns null for invalid inputs', () {
      expect(TransactionUtils.evaluateMathExpression(''), isNull);
      expect(TransactionUtils.evaluateMathExpression('abc'), isNull);
      expect(TransactionUtils.evaluateMathExpression('10 +* 5'), isNull);
      expect(TransactionUtils.evaluateMathExpression('10 / 0'), isNull);
    });
  });
}
