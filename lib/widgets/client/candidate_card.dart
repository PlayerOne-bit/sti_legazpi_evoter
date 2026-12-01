import 'package:flutter/material.dart';
import '../anim.dart';
import '../../data/mock.dart';
import '../../theme.dart';

class CandidateCard extends StatelessWidget {
  final Candidate candidate;
  final bool selectable;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onInfo;

  const CandidateCard({
    super.key,
    required this.candidate,
    this.selectable = false,
    this.selected = false,
    this.onTap,
    this.onInfo,
  });

  Widget _initials(Candidate c) => Container(
        color: c.color,
        alignment: Alignment.center,
        child: Text(c.initials,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 40,
                fontWeight: FontWeight.w800)),
      );

  Widget _portrait(Candidate c) {
    final url = c.imageUrl;
    if (url == null) return _initials(c);
    return Image.network(url,
        key: ValueKey(url),
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        loadingBuilder: (_, child, p) => p == null ? child : _initials(c),
        errorBuilder: (_, __, ___) => _initials(c));
  }

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    return Pressable(
        child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? C.tint : C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? C.blue : C.line, width: selected ? 2.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(13)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _portrait(c),
                    if (selectable && selected)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: C.blue,
                          child:
                              Icon(Icons.check, size: 18, color: Colors.white),
                        ),
                      ),
                    if (onInfo != null)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: InkWell(
                          onTap: onInfo,
                          customBorder: const CircleBorder(),
                          child: Padding(
                            padding: EdgeInsets.all(2),
                            child: CircleAvatar(
                              radius: 14,
                              backgroundColor: C.surface,
                              child: Icon(Icons.info_outline,
                                  size: 18, color: C.blue),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                  Text(c.partyList,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: C.muted, fontSize: 12)),
                  if (c.motto.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('“${c.motto}”',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            height: 1.3)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ));
  }
}

/// Shows a candidate in a popup card: a large photo, name, position, party list and motto.
/// On a wide window or a phone held sideways the photo sits beside the details.
/// When [onChoose] is given the card also offers a button to vote for this candidate.
Future<void> showCandidateCard(
  BuildContext context,
  Candidate c, {
  String? position,
  bool selected = false,
  VoidCallback? onChoose,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => _CandidatePopup(
        candidate: c,
        position: position,
        selected: selected,
        onChoose: onChoose),
    transitionBuilder: (_, a, __, child) {
      final t = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: t,
        child: ScaleTransition(
            scale: Tween(begin: 0.94, end: 1.0).animate(t), child: child),
      );
    },
  );
}

class _CandidatePopup extends StatelessWidget {
  final Candidate candidate;
  final String? position;
  final bool selected;
  final VoidCallback? onChoose;
  const _CandidatePopup({
    required this.candidate,
    required this.position,
    required this.selected,
    required this.onChoose,
  });

  Widget _photo() {
    final c = candidate;
    final initials = Container(
      color: c.color,
      alignment: Alignment.center,
      child: Text(c.initials,
          style: const TextStyle(
              color: Colors.white, fontSize: 64, fontWeight: FontWeight.w800)),
    );
    final url = c.imageUrl;
    if (url == null) return initials;
    return Image.network(url,
        key: ValueKey(url),
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        loadingBuilder: (_, child, p) => p == null ? child : initials,
        errorBuilder: (_, __, ___) => initials);
  }

  Widget _details() {
    final c = candidate;
    final independent = isIndependent(c.partyList);
    final noMotto = c.motto.trim().isEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (position != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: C.tint, borderRadius: BorderRadius.circular(20)),
            child: Text(position!.toUpperCase(),
                style: TextStyle(
                    color: C.blue,
                    fontSize: 11,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 10),
        ],
        Text(c.name,
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(independent ? Icons.person_outline : Icons.flag_outlined,
                size: 18, color: C.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(independent ? 'Independent candidate' : c.partyList,
                  style: TextStyle(
                      color: C.muted,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: C.surface2,
            borderRadius: BorderRadius.circular(12),
            border: Border(left: BorderSide(color: C.yellow, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('MOTTO',
                  style: TextStyle(
                      color: C.muted,
                      fontSize: 11,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(noMotto ? 'No motto given.' : '“${c.motto}”',
                  style: TextStyle(
                      fontSize: 16,
                      height: 1.4,
                      fontStyle: noMotto ? FontStyle.normal : FontStyle.italic,
                      color: noMotto ? C.muted : C.ink)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actions(BuildContext context) {
    final close = OutlinedButton(
      onPressed: () => Navigator.pop(context),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
      child: const Text('Close'),
    );
    if (onChoose == null) return SizedBox(width: double.infinity, child: close);
    return Row(
      children: [
        Expanded(child: close),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: C.blue, minimumSize: const Size(0, 48)),
            onPressed: selected
                ? null
                : () {
                    onChoose!();
                    Navigator.pop(context);
                  },
            icon: Icon(selected ? Icons.check_circle : Icons.how_to_vote),
            label: Text(selected ? 'Your choice' : 'Choose'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final side = size.width > size.height && size.width >= 560;
    final closeButton = Positioned(
      top: 8,
      right: 8,
      child: Material(
        color: Colors.black45,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
    );

    final Widget body;
    if (side) {
      // Photo on the left, details on the right, sized to the short screen height.
      final height = (size.height - 48).clamp(240.0, 520.0);
      body = SizedBox(
        width: (size.width - 48).clamp(0.0, 820.0),
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: height * 0.8, child: _photo()),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: SingleChildScrollView(child: _details())),
                    const SizedBox(height: 12),
                    _actions(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      body = ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: (size.width - 32).clamp(0.0, 440.0),
            maxHeight: size.height - 48),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                  height: (size.height * 0.42).clamp(200.0, 380.0),
                  child: _photo()),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _details(),
                    const SizedBox(height: 18),
                    _actions(context),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      child: Center(
        child: Material(
          color: C.surface,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          elevation: 12,
          child: Stack(children: [body, closeButton]),
        ),
      ),
    );
  }
}
