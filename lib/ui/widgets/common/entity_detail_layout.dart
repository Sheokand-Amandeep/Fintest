import 'package:material_ui/material_ui.dart';

class QuickStatData {
  final IconData icon;
  final String label;
  final String value;
  final bool isLink;
  final VoidCallback? onTap;
  final String? note;

  const QuickStatData({
    required this.icon,
    required this.label,
    required this.value,
    this.isLink = false,
    this.onTap,
    this.note,
  });
}

class EntityDetailLayout extends StatelessWidget {
  static const double _cardRadius = 24;
  static const double _descriptionRadius = 16;
  static const EdgeInsets _horizontalPadding = EdgeInsets.symmetric(
    horizontal: 16,
  );

  final String title;
  final List<QuickStatData> stats;
  final String? description;
  final String listTitle;
  final Widget? listHeader;
  final List<Widget> actionButtons;
  final Widget sliverList;
  final Widget? bottomWidget;

  const EntityDetailLayout({
    super.key,
    required this.title,
    required this.stats,
    this.description,
    required this.listTitle,
    this.listHeader,
    this.actionButtons = const [],
    required this.sliverList,
    this.bottomWidget,
  });

  Widget _buildQuickStat(BuildContext context, QuickStatData stat) {
    final colorScheme = Theme.of(context).colorScheme;
    Widget content = Column(
      children: [
        Icon(
          stat.icon,
          size: 20,
          color: colorScheme.onSurface.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 8),
        Text(
          stat.value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: stat.isLink ? colorScheme.primary : null,
            decoration: stat.isLink ? TextDecoration.underline : null,
            decorationColor: stat.isLink ? colorScheme.primary : null,
          ),
        ),
        Text(
          stat.label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        if (stat.note != null) ...[
          const SizedBox(height: 2),
          Text(
            stat.note!,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurface.withValues(alpha: 0.4),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );

    if (stat.onTap != null) {
      return InkWell(
        onTap: stat.onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          child: content,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          title: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          elevation: 0,
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: _horizontalPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                if (stats.isNotEmpty) ...[
                  Card(
                    elevation: 8,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(_cardRadius),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: stats.asMap().entries.expand((entry) {
                          int idx = entry.key;
                          QuickStatData stat = entry.value;
                          List<Widget> children = [
                            Expanded(child: _buildQuickStat(context, stat)),
                          ];
                          if (idx < stats.length - 1) {
                            children.add(
                              Container(
                                width: 1,
                                height: 30,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.1,
                                ),
                              ),
                            );
                          }
                          return children;
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (description != null && description!.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.3,
                        ),
                        borderRadius: BorderRadius.circular(_descriptionRadius),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "DESCRIPTION",
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.5,
                                  ),
                                  letterSpacing: 1,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            description!,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
            child:
                listHeader ??
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        listTitle.toUpperCase(),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.6),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    ...actionButtons,
                  ],
                ),
          ),
        ),
        sliverList,
        if (bottomWidget != null) SliverToBoxAdapter(child: bottomWidget),
      ],
    );
  }
}
