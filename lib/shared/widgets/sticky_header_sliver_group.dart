import 'package:flutter/material.dart';

class StickyHeaderSliverGroup extends StatelessWidget {
  static const double defaultHeight = 43.0;

  final Widget header;
  final List<Widget> slivers;
  final bool pinned;
  final double height;

  const StickyHeaderSliverGroup({
    super.key,
    required this.header,
    required this.slivers,
    this.pinned = true,
    this.height = defaultHeight,
  });

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverPersistentHeader(
          pinned: pinned,
          delegate: _StickyHeaderDelegate(child: header, height: height),
        ),
        ...slivers,
      ],
    );
  }
}

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  const _StickyHeaderDelegate({required this.child, required this.height});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: overlapsContent ? 2 : 0,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return child != oldDelegate.child || height != oldDelegate.height;
  }
}
