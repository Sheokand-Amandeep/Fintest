import 'package:flutter/material.dart';
import 'category_model.dart';
import '../type/type_model.dart';
import '../../core/utils.dart';

class CategoryCard extends StatelessWidget {
  final CategoryModel category;
  final double balance;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const CategoryCard({
    super.key,
    required this.category,
    required this.balance,
    required this.onTap,
    required this.onLongPress,
  });

  Color _getCategoryColor(TypeModel? type) {
    if (type == null) return Colors.grey.withValues(alpha: 0.1);

    switch (type.behaviour) {
      case TypeBehaviour.creditor:
        return Colors.green.withValues(alpha: 0.1);
      case TypeBehaviour.debtor:
        return Colors.red.withValues(alpha: 0.1);
      case TypeBehaviour.general:
        return type.isMyAccount == true
            ? Colors.purple.withValues(alpha: 0.1)
            : Colors.blue.withValues(alpha: 0.1);
      default:
        return Colors.grey.withValues(alpha: 0.1);
    }
  }

  IconData _getCategoryIcon(TypeModel? type) {
    if (type == null) return Icons.help_outline;

    switch (type.behaviour) {
      case TypeBehaviour.creditor:
        return Icons.add_circle_outline;
      case TypeBehaviour.debtor:
        return Icons.remove_circle_outline;
      case TypeBehaviour.general:
        return type.isMyAccount == true
            ? Icons.account_balance_wallet_outlined
            : Icons.person_outline;
      default:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = category.type;
    final color = _getCategoryColor(type);
    final icon = _getCategoryIcon(type);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.withValues(alpha: 0.1), width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Theme.of(context).primaryColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name ?? "",
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                "₹${CurrencyFormatter.format(balance)}",
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: balance >= -0.005 ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
