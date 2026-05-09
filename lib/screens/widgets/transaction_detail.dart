import 'package:flutter/material.dart';
import '../../tables/category/category_controller.dart';
import '../../tables/category/category_balance_scope.dart';
import '../../tables/category/category_detail.dart';
import '../../tables/type/type_model.dart';
import '../../core/settings_controller.dart';
import '../../core/utils.dart';

class TransactionDetailDialog extends StatelessWidget {
  final Map<String, dynamic> tx;
  final SettingsController settingsController;
  final VoidCallback onRefresh;

  const TransactionDetailDialog({
    super.key,
    required this.tx,
    required this.settingsController,
    required this.onRefresh,
  });

  Color _getTransactionColor(Map<String, dynamic> tx) {
    final fromBehaviour = tx['fromCategoryBehaviour'];
    final fromIsMyAccount = tx['fromCategoryIsMyAccount'] == 1;
    final toBehaviour = tx['toCategoryBehaviour'];
    final toIsMyAccount = tx['toCategoryIsMyAccount'] == 1;

    if (toBehaviour == 'Debtor') return Colors.red;
    if (fromBehaviour == 'Creditor') return Colors.green;
    if (fromBehaviour == 'General' &&
        fromIsMyAccount &&
        toBehaviour == 'General' &&
        !toIsMyAccount) {
      return Colors.red;
    }
    if (fromBehaviour == 'General' &&
        !fromIsMyAccount &&
        toBehaviour == 'General' &&
        toIsMyAccount) {
      return Colors.green;
    }
    return Colors.grey;
  }

  Future<void> _navigateToCategory(BuildContext context, int categoryId) async {
    final category = await CategoryController().getCategoryById(categoryId);
    if (category != null && context.mounted) {
      final transactionDate = DateTime.tryParse(tx['date']?.toString() ?? '');
      final isGeneral = category.type?.behaviour == TypeBehaviour.general;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CategoryDetail(
            category: category,
            settingsController: settingsController,
            balanceScope: !isGeneral && transactionDate != null
                ? CategoryBalanceScope.month(transactionDate)
                : const CategoryBalanceScope.allTime(),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getTransactionColor(tx);
    final amount = (tx['amount'] as num).toDouble();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Details",
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 10),
            Center(
              child: Text(
                "₹${CurrencyFormatter.format(amount)}",
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 20),
            _buildDetailRow(
              Icons.calendar_today,
              // "Date",
              tx['date']?.split('T')[0] ?? "N/A",
            ),
            const SizedBox(height: 16),
            _buildLinkRow(
              context,
              Icons.outbox,
              "From",
              tx['fromCategoryName'] ?? "N/A",
              tx['fromCategoryId'],
            ),
            const SizedBox(height: 16),
            _buildLinkRow(
              context,
              Icons.inbox,
              "To",
              tx['toCategoryName'] ?? "N/A",
              tx['toCategoryId'],
            ),
            const SizedBox(height: 16),
            _buildDetailRow(
              Icons.notes,
              // "Notes",
              tx['description'] ?? "No Notes",
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 12),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildLinkRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
    int? categoryId,
  ) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        Text(" "),
        GestureDetector(
          onTap: categoryId != null
              ? () => _navigateToCategory(context, categoryId)
              : null,
          child: Text(
            value,
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: categoryId != null ? Colors.blue : null,
              decoration: categoryId != null ? TextDecoration.underline : null,
            ),
          ),
        ),
      ],
    );
  }
}
