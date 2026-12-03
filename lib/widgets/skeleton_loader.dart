import 'package:flutter/material.dart';
import '../theme.dart';

class SkeletonLoader extends StatelessWidget {
  final int rows;
  final EdgeInsets padding;
  const SkeletonLoader(
      {super.key, this.rows = 4, this.padding = const EdgeInsets.all(20)});

  Widget _bar(double width, double height) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
            color: C.line.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(8)),
      );

  @override
  Widget build(BuildContext context) => ListView.separated(
        padding: padding,
        itemCount: rows,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: C.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line)),
          child: Row(children: [
            Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: C.line.withValues(alpha: .55),
                    shape: BoxShape.circle)),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  _bar(i.isEven ? 190 : 150, 14),
                  const SizedBox(height: 9),
                  _bar(i.isEven ? 260 : 220, 10),
                ])),
          ]),
        ),
      );
}
