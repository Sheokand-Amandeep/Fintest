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

  @override
  Widget build(BuildContext context) {
    Color color = AppStyles.getTypeColor(
      category.type?.behaviour, 
      isMyAccount: category.type?.isMyAccount == true
    );
    
    // For Balance view (general behavior), use green for positive and red for negative
    if (category.type?.behaviour == TypeBehaviour.general) {
      color = balance >= 0 ? AppColors.green : AppColors.red;
    }
    
    final shadows = color == AppColors.green 
        ? AppStyles.greenShadow 
        : color == AppColors.red 
            ? AppStyles.redShadow 
            : AppStyles.greyShadow;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0.25),
      child: Hero(
        tag: 'category_row_${category.id}',
        child: Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              boxShadow: shadows,
            ),
            child: Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: Colors.grey.withValues(alpha: 0.05),
                  width: 1,
                ),
              ),
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          category.name ?? "",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 15, // Prominent Font Size
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "₹${CurrencyFormatter.format(balance)}",
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 15, // Prominent Font Size
                              fontWeight: FontWeight.w900,
                              color: color,
                            ),
                          ),
                          if (category.isActive == false)
                            const Icon(
                              Icons.visibility_off_outlined,
                              color: Colors.orange,
                              size: 14,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
