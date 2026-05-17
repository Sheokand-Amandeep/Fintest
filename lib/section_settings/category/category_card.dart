import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

class CategoryCard extends StatelessWidget {
  final CategoryModel category;
  final double balance;
  final AuthController authController;
  final bool isPnlView;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isSelected;

  const CategoryCard({
    super.key,
    required this.category,
    required this.balance,
    required this.authController,
    required this.isPnlView,
    required this.onTap,
    this.onLongPress,
    this.isSelected = false,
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
                  color: isSelected
                      ? Theme.of(context).primaryColor
                      : Colors.grey.withValues(alpha: 0.05),
                  width: isSelected ? 2 : 1,
                ),
              ),
              color: isSelected
                  ? Theme.of(context).primaryColor.withValues(alpha: 0.05)
                  : null,
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      if (isSelected)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.check_circle,
                            color: Theme.of(context).primaryColor,
                            size: 20,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          category.name ?? "",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.1,
                              ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isPnlView
                              ? authController
                                  .can(AppPermission.getCategoryBalanceByBehaviour)
                              : authController
                                  .can(AppPermission.getCategoryBalances))
                            Text(
                              CurrencyFormatter.format(balance),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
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

