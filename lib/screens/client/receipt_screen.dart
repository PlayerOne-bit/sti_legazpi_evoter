import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/receipt.dart';
import '../../theme.dart';
import '../../widgets/anim.dart';
import '../../widgets/brand_app_bar.dart';

/// The official receipt shown after a student submits a ballot, and again from the
/// home screen while the season is open.
class ReceiptScreen extends StatelessWidget {
  final VoteReceipt receipt;

  /// True right after voting: the screen then thanks the student and its button
  /// returns to the home screen.
  final bool justVoted;

  const ReceiptScreen({super.key, required this.receipt, this.justVoted = false});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // A phone held sideways or a wide window shows the voter details beside the choices.
    final twoColumns = size.width >= 760;
    final r = receipt;

    final header = Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset('assets/logo.jpg', width: 56, height: 56),
        ),
        const SizedBox(height: 10),
        const Text('STI COLLEGE LEGAZPI',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, letterSpacing: 1.6, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text('Official Ballot Receipt',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: C.blue)),
        const SizedBox(height: 4),
        Text('${r.club} election  ·  S.Y. ${r.schoolYear}',
            textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
        const SizedBox(height: 14),
        _Stamp(),
      ],
    );

    final voter = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Field('Voter', r.voterName),
        _Field('Student number', r.studentNum),
        _Field('Year level', r.gradeLevel),
        _Field('Date and time cast', fmtDate(r.castAt.toLocal())),
        _Field('Reference number', r.reference, mono: true),
      ],
    );

    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('YOUR CHOICES',
            style: TextStyle(
                color: C.muted,
                fontSize: 11,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (var i = 0; i < r.choices.length; i++)
          _ChoiceRow(index: i + 1, choice: r.choices[i]),
        if (r.choices.isEmpty)
          Text('No choices were recorded on this device.',
              style: TextStyle(color: C.muted)),
      ],
    );

    final paper = Container(
      decoration: cardBox(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 6, color: C.yellow),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
            child: header,
          ),
          const _Perforation(),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 10),
            child: twoColumns
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: voter),
                      const SizedBox(width: 28),
                      Expanded(child: choices),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [voter, const SizedBox(height: 18), choices],
                  ),
          ),
          const _Perforation(),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 20),
            child: Text(
              'This receipt confirms that your ballot was recorded. It is kept on this '
              'device only. Your vote is secret: the eVoter server stores ballots '
              'without names, so no one can match this receipt to your ballot.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Ballot receipt'),
        actions: [
          IconButton(
            tooltip: 'Copy reference number',
            icon: const Icon(Icons.copy),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: r.reference));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Reference number copied.')));
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: twoColumns ? 880 : 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (justVoted)
                  FadeSlideIn(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: cardBox(
                          color: C.okBg, border: const Color(0xFFB9E2CD)),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: C.ok),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text('Ballot submitted. Thanks for voting!',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  ),
                FadeSlideIn(index: 1, child: paper),
                const SizedBox(height: 16),
                FadeSlideIn(
                  index: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: C.blue,
                        minimumSize: const Size.fromHeight(50)),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.home_outlined),
                    label: Text(justVoted ? 'Back to home' : 'Done'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.06,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: C.ok, width: 2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified, color: C.ok, size: 18),
            const SizedBox(width: 6),
            Text('VOTE RECORDED',
                style: TextStyle(
                    color: C.ok,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;
  const _Field(this.label, this.value, {this.mono = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: TextStyle(color: C.muted, fontSize: 13)),
          ),
          Expanded(
            child: SelectableText(value,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFamily: mono ? 'monospace' : null,
                    letterSpacing: mono ? 1.2 : null)),
          ),
        ],
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  final int index;
  final ReceiptChoice choice;
  const _ChoiceRow({required this.index, required this.choice});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: C.surface2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: C.blue,
            child: Text('$index',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(choice.position,
                    style: TextStyle(color: C.muted, fontSize: 12)),
                Text(choice.candidate,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                Text(choice.partyList,
                    style: TextStyle(color: C.muted, fontSize: 12.5)),
              ],
            ),
          ),
          Icon(Icons.check, color: C.ok),
        ],
      ),
    );
  }
}

/// A dashed line with half-circle notches at both ends, like a tear-off ticket.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: CustomPaint(
              size: const Size(double.infinity, 1),
              painter: _DashPainter(C.line),
            ),
          ),
          Positioned(left: -12, child: _notch()),
          Positioned(right: -12, child: _notch()),
        ],
      ),
    );
  }

  Widget _notch() => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: C.paper, shape: BoxShape.circle),
      );
}

class _DashPainter extends CustomPainter {
  final Color color;
  _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 0), Offset((x + 5).clamp(0, size.width), 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
