import 'dart:math' as math;
import 'package:flutter/material.dart';

/// True on a desktop window, a tablet, or a phone held sideways: forms then lay
/// their fields out in two columns so they fit without long scrolling.
bool isWideForm(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width >= 720 || (s.width > s.height && s.width >= 560);
}

/// An [AlertDialog] for admin forms. It is narrow on a phone held upright, and wide
/// with tighter padding on windows and sideways phones, where height is short.
class FormDialog extends StatelessWidget {
  final Widget title;
  final Widget Function(bool wide) builder;
  final List<Widget> actions;
  final double narrowWidth;
  final double wideWidth;

  const FormDialog({
    super.key,
    required this.title,
    required this.builder,
    required this.actions,
    this.narrowWidth = 420,
    this.wideWidth = 780,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = isWideForm(context);
    final short = size.height < 520;
    final horizontalInset = wide ? 24.0 : 16.0;
    final width = wide
        ? math.min(wideWidth, size.width - 2 * horizontalInset - 48)
        : math.min(narrowWidth, size.width - 2 * horizontalInset - 48);
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(
          horizontal: horizontalInset, vertical: short ? 8 : 24),
      titlePadding: EdgeInsets.fromLTRB(24, short ? 14 : 22, 24, 0),
      contentPadding: EdgeInsets.fromLTRB(24, short ? 10 : 16, 24, 0),
      actionsPadding:
          EdgeInsets.fromLTRB(24, short ? 6 : 14, 24, short ? 10 : 18),
      title: title,
      content: SizedBox(
        width: width,
        child: SingleChildScrollView(child: builder(wide)),
      ),
      actions: actions,
    );
  }
}

/// Two columns of form fields when [wide], one column otherwise.
class FormColumns extends StatelessWidget {
  final bool wide;
  final List<Widget> left;
  final List<Widget> right;
  final double gap;

  const FormColumns({
    super.key,
    required this.wide,
    required this.left,
    required this.right,
    this.gap = 24,
  });

  @override
  Widget build(BuildContext context) {
    Widget column(List<Widget> children) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
    if (!wide) {
      return column([
        ...left,
        if (right.isNotEmpty) const SizedBox(height: 12),
        ...right
      ]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: column(left)),
        SizedBox(width: gap),
        Expanded(child: column(right)),
      ],
    );
  }
}
