import 'package:flutter/material.dart';

/// Lays cards out in as many columns as fit: one on a phone held upright, two or three
/// on a phone held sideways, a tablet or a desktop window. Cards keep their own bottom
/// margin, so only the gap between columns is added here.
class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final double minItemWidth;
  final int maxColumns;
  final double gap;

  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 340,
    this.maxColumns = 3,
    this.gap = 12,
  });

  static int columnsFor(double width,
          {double minItemWidth = 340, int maxColumns = 3, double gap = 12}) =>
      ((width + gap) / (minItemWidth + gap)).floor().clamp(1, maxColumns);

  /// One row of [items] in [columns] equal columns; short last rows keep the same widths.
  static Widget row(List<Widget> items, int columns, {double gap = 12}) {
    if (columns == 1 && items.length == 1) return items.first;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < columns; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: i < items.length ? items[i] : const SizedBox()),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final columns = columnsFor(c.maxWidth,
          minItemWidth: minItemWidth, maxColumns: maxColumns, gap: gap);
      if (columns == 1) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i += columns)
            row(children.sublist(i, (i + columns).clamp(0, children.length)),
                columns,
                gap: gap),
        ],
      );
    });
  }
}
