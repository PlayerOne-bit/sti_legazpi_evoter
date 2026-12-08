import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/api.dart';
import '../../data/excel_io.dart';
import '../../data/mock.dart';
import '../../theme.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/anim.dart';
import '../../widgets/brand_app_bar.dart';
import '../../widgets/centered_body.dart';
import 'student_manager.dart';

enum _Show { all, notVoted, voted, candidates }

enum _Sort { name, grade, recentVote }

class SeasonVotersScreen extends StatefulWidget {
  final int electionId;
  final String club;
  final String schoolYear;
  const SeasonVotersScreen(
      {super.key,
      required this.electionId,
      required this.club,
      required this.schoolYear});

  @override
  State<SeasonVotersScreen> createState() => _SeasonVotersScreenState();
}

class _SeasonVotersScreenState extends State<SeasonVotersScreen> {
  SeasonVoters? _data;
  String? _error;
  bool _loading = true;
  bool _exporting = false;
  _Show _show = _Show.all;
  String _q = '';
  int? _gradeId;
  String? _section;
  _Sort _sort = _Sort.name;
  final _search = TextEditingController();
  final Set<int> _revealed = {};
  final Map<int, String> _newPasswords = {};
  final Set<int> _sending = {};
  MailJob? _job;
  Timer? _poll;
  Timer? _countdown;
  Timer? _dataPoll;
  DateTime _now = Api.now;

  @override
  void initState() {
    super.initState();
    _load();
    _checkJob();
    _dataPoll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && !_loading) _load(clearNewPasswords: false);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _countdown?.cancel();
    _dataPoll?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _checkJob() async {
    try {
      final j = await state.emailAllStatus(widget.electionId);
      if (!mounted || (j.total == 0 && !j.running && j.nextAvailableAt == null))
        return;
      setState(() => _job = j);
      _syncCountdown();
      if (j.running) _startPolling();
    } on ApiException {
      return;
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) async {
      try {
        final j = await state.emailAllStatus(widget.electionId);
        if (!mounted) return;
        setState(() => _job = j);
        _syncCountdown();
        if (!j.running) {
          _poll?.cancel();
          _load();
        }
      } on ApiException {
        return;
      }
    });
  }

  void _syncCountdown() {
    if (_job?.nextAvailableAt == null) {
      _countdown?.cancel();
      _countdown = null;
      return;
    }
    if (_countdown?.isActive == true) return;
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _now = Api.now);
      if (!_now.isBefore(_job!.nextAvailableAt!)) {
        timer.cancel();
        _countdown = null;
      }
    });
  }

  Future<void> _emailOne(SeasonVoter v) async {
    if (v.email == null) {
      _toast('No school email for ${v.studentNum}. '
          'The student number must look like 02000XXXXXX or 2000XXXXXX.');
      return;
    }
    if (v.passwordSentAt != null) {
      final again = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Email ${v.fullName} again?'),
          content: Text('The password was already sent to ${v.email} on '
              '${fmtDate(v.passwordSentAt!.toLocal())}.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Send again')),
          ],
        ),
      );
      if (again != true) return;
    }
    setState(() => _sending.add(v.studentId));
    try {
      final to =
          await state.emailSeasonPassword(widget.electionId, v.studentId);
      if (!mounted) return;
      _toast('Password sent to $to');
      await _load();
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _sending.remove(v.studentId));
    }
  }

  Future<void> _emailAll(SeasonVoters d) async {
    final pending = d.items.where((v) => v.isActive && !v.hasVoted).toList();
    final unsent = pending.where((v) => v.passwordSentAt == null).length;
    final noEmail = pending.where((v) => v.email == null).length;
    var onlyUnsent = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Widget option(bool value, String title, String subtitle) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                    onlyUnsent == value
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: onlyUnsent == value ? C.blue : C.muted),
                title: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(subtitle),
                onTap: () => setLocal(() => onlyUnsent = value),
              );
          final skipNote = noEmail == 1
              ? '1 student has no school email'
              : '$noEmail students have no school email';
          return AlertDialog(
            title: const Text('Email season passwords'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Each student gets their password at '
                      'lastname.XXXXXX@legazpi.sti.edu.ph.',
                      style: TextStyle(color: C.muted)),
                  const SizedBox(height: 8),
                  option(true, 'Not emailed yet ($unsent)',
                      'Skips students who already got this password.'),
                  option(
                      false,
                      'Everyone who has not voted (${pending.length})',
                      'Sends again to students who were already emailed.'),
                  if (noEmail > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                        '$skipNote (number is not 02000XXXXXX or 2000XXXXXX). '
                        'They will be skipped.',
                        style: TextStyle(color: C.danger, fontSize: 13)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Send')),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    try {
      final job = await state.emailAllSeasonPasswords(widget.electionId,
          onlyUnsent: onlyUnsent);
      if (!mounted) return;
      setState(() => _job = job);
      _syncCountdown();
      _startPolling();
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Widget _emailProgressCard(SeasonVoters d) {
    final eligible = d.items.where((v) => v.email != null).length;
    final sent = d.items
        .where((v) => v.email != null && v.passwordSentAt != null)
        .length;
    final remaining = eligible - sent;
    final ratio = eligible == 0 ? 0.0 : sent / eligible;
    final next = _job?.nextAvailableAt;
    final wait = next == null ? null : next.difference(_now);
    String countdown(Duration duration) {
      final seconds = duration.inSeconds.clamp(0, 999999);
      final hours = seconds ~/ 3600;
      final minutes = (seconds % 3600) ~/ 60;
      final secs = seconds % 60;
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.mark_email_read_outlined, color: C.blue),
            const SizedBox(width: 9),
            Expanded(
                child: Text('Season password emails',
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('$sent / $eligible',
                style: TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                color: C.blue,
                backgroundColor: C.tint),
          ),
          const SizedBox(height: 7),
          Text(
              '$remaining remaining${eligible < d.items.length ? ' · ${d.items.length - eligible} without a school email' : ''}',
              style: TextStyle(color: C.muted, fontSize: 12.5)),
          if (next != null && remaining > 0) ...[
            const SizedBox(height: 9),
            Row(children: [
              Icon(Icons.schedule,
                  size: 17,
                  color: wait != null && wait.inSeconds > 0 ? C.danger : C.ok),
              const SizedBox(width: 7),
              Expanded(
                  child: Text(
                wait != null && wait.inSeconds > 0
                    ? 'Next batch available in ${countdown(wait)}'
                    : 'Next batch is available now. Send all to continue with remaining students.',
                style: TextStyle(
                    fontSize: 12.5,
                    color: wait != null && wait.inSeconds > 0 ? C.danger : C.ok,
                    fontWeight: FontWeight.w600),
              )),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _jobCard(MailJob j) {
    final ratio = j.total == 0 ? 1.0 : j.done / j.total;
    final title = j.running
        ? 'Sending passwords... ${j.done} of ${j.total}'
        : j.total == 0
            ? 'Nobody to email.'
            : 'Emailed ${j.sent} of ${j.total} students';
    final extra = [
      if (j.skipped > 0) '${j.skipped} skipped (no school email)',
      if (j.failed > 0) '${j.failed} failed',
    ].join('  ·  ');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                  j.running
                      ? Icons.outgoing_mail
                      : j.failed > 0
                          ? Icons.error_outline
                          : Icons.mark_email_read_outlined,
                  color: j.running
                      ? C.blue
                      : j.failed > 0
                          ? C.danger
                          : C.ok),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
              if (!j.running)
                IconButton(
                  tooltip: 'Dismiss',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _job = null),
                )
              else
                const SizedBox(height: 40),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                color: j.failed > 0 && !j.running ? C.danger : C.blue,
                backgroundColor: C.tint,
              ),
            ),
          ),
          if (extra.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(extra, style: TextStyle(color: C.muted, fontSize: 12.5)),
          ],
          if (j.lastError != null) ...[
            const SizedBox(height: 4),
            Text(j.lastError!,
                style: TextStyle(color: C.danger, fontSize: 12.5)),
          ],
        ],
      ),
    );
  }

  Future<void> _load({bool clearNewPasswords = true}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await state.fetchSeasonVoters(widget.electionId);
      if (!mounted) return;
      setState(() {
        _data = d;
        if (clearNewPasswords) _newPasswords.clear();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _export() async {
    setState(() => _exporting = true);
    final msg = await ExcelIo.saveVoters(
        widget.electionId, '${widget.club}-${widget.schoolYear}-voters.xlsx');
    if (!mounted) return;
    setState(() => _exporting = false);
    _toast(msg);
  }

  Future<void> _reset(SeasonVoter v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New password for ${v.fullName}?'),
        content:
            const Text('The current season password stops working right away.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Make new password')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final pw =
          await state.resetSeasonPassword(widget.electionId, v.studentId);
      if (!mounted) return;
      setState(() {
        _newPasswords[v.studentId] = pw;
        _revealed.add(v.studentId);
      });
      _toast('New password for ${v.fullName}: $pw');
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Widget _header(SeasonVoters d) {
    final notVoted = d.total - d.voted;
    final ratio = d.total == 0 ? 0.0 : d.voted / d.total;
    Widget stat(IconData icon, int value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: Colors.white70),
                const SizedBox(height: 4),
                CountUp(
                    value: value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [C.blue, C.blueDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.club,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                    Text('School year ${widget.schoolYear}',
                        style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: d.closed
                      ? Colors.white.withValues(alpha: 0.18)
                      : C.yellow,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(d.closed ? 'Closed' : 'Active',
                    style: TextStyle(
                        color: d.closed ? Colors.white : C.onYellow,
                        fontSize: 12,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(children: [
            stat(Icons.groups_outlined, d.total, 'On the list'),
            const SizedBox(width: 10),
            stat(Icons.how_to_vote_outlined, d.voted, 'Voted'),
            const SizedBox(width: 10),
            stat(Icons.hourglass_empty_rounded, notVoted, 'Not voted'),
          ]),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ratio),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 10,
                      color: C.yellow,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text('${(ratio * 100).round()}% turnout',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          if (!d.candidatesCanVote && d.candidates > 0) ...[
            Text(
                d.candidates == 1
                    ? '1 candidate is not counted, since candidates cannot vote in this season. Find them under Candidates.'
                    : '${d.candidates} candidates are not counted, since candidates cannot vote in this season. Find them under Candidates.',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 4),
          ],
          Text(
              d.closed
                  ? 'This season is closed. Passwords are no longer shown.'
                  : 'Each student signs in with the password listed here. '
                      'It only works for this season.',
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }

  /// Email progress, the email job and export in one card.
  Widget _passwordsCard(SeasonVoters d) {
    final sending = _job?.running ?? false;
    final export = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
      onPressed: _exporting ? null : _export,
      icon: _exporting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.download),
      label: Text(_exporting
          ? 'Exporting...'
          : d.closed
              ? 'Export voter list'
              : 'Export with passwords'),
    );
    final email = FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
      onPressed: !d.emailReady || sending ? null : () => _emailAll(d),
      icon: const Icon(Icons.forward_to_inbox),
      label: const Text('Email all passwords'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!d.closed) _emailProgressCard(d),
        if (_job != null) ...[
          const SizedBox(height: 10),
          _jobCard(_job!),
        ],
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, c) {
          if (d.closed) return export;
          // Side by side when there is room, stacked on narrow phones.
          if (c.maxWidth < 380) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [email, const SizedBox(height: 8), export],
            );
          }
          return Row(children: [
            Expanded(child: email),
            const SizedBox(width: 10),
            Expanded(child: export),
          ]);
        }),
        if (!d.closed && !d.emailReady)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Email sending is not set up on the server yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: C.muted, fontSize: 12.5)),
          ),
      ],
    );
  }

  bool get _hasFilters =>
      _q.isNotEmpty ||
      _show != _Show.all ||
      _gradeId != null ||
      _section != null;

  void _clearFilters() {
    _search.clear();
    setState(() {
      _q = '';
      _show = _Show.all;
      _gradeId = null;
      _section = null;
    });
  }

  Widget _dropdown<T>({
    required IconData icon,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 4),
      decoration: BoxDecoration(
        color: C.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.line),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 17, color: C.muted),
        const SizedBox(width: 6),
        DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            items: items,
            onChanged: onChanged,
            isDense: true,
            borderRadius: BorderRadius.circular(12),
            style: TextStyle(
                color: C.ink, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }

  Widget _filters(SeasonVoters d, int shown) {
    final grades = <int, String>{
      for (final v in d.items) v.gradeLevelId: v.gradeLevel,
    };
    final sections = {
      for (final v in d.items)
        if (v.section.isNotEmpty &&
            (_gradeId == null || v.gradeLevelId == _gradeId))
          v.section,
    }.toList()
      ..sort(byName);
    final gradeIds = grades.keys.toList()..sort();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    hintText: 'Search name, number or section',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _q.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              setState(() => _q = '');
                            },
                          ),
                  ),
                  onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<_Sort>(
                tooltip: 'Sort',
                initialValue: _sort,
                icon: const Icon(Icons.sort_rounded),
                onSelected: (s) => setState(() => _sort = s),
                itemBuilder: (_) => [
                  for (final (value, label) in [
                    (_Sort.name, 'Name (A to Z)'),
                    (_Sort.grade, 'Grade and section'),
                    (_Sort.recentVote, 'Most recent vote'),
                  ])
                    CheckedPopupMenuItem(
                        value: value,
                        checked: _sort == value,
                        child: Text(label)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final (value, label) in [
                (_Show.all, 'All (${d.total})'),
                (_Show.notVoted, 'Not voted (${d.total - d.voted})'),
                (_Show.voted, 'Voted (${d.voted})'),
                if (d.candidates > 0)
                  (_Show.candidates, 'Candidates (${d.candidates})'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _show == value ||
                      (value == _Show.all &&
                          _show == _Show.candidates &&
                          d.candidates == 0),
                  onSelected: (_) => setState(() => _show = value),
                ),
            ],
          ),
          if (grades.length > 1 || sections.length > 1) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (grades.length > 1)
                  _dropdown<int?>(
                    icon: Icons.school_outlined,
                    value: _gradeId,
                    items: [
                      const DropdownMenuItem(
                          value: null, child: Text('All grades')),
                      for (final id in gradeIds)
                        DropdownMenuItem(value: id, child: Text(grades[id]!)),
                    ],
                    onChanged: (v) => setState(() {
                      _gradeId = v;
                      _section = null;
                    }),
                  ),
                if (sections.length > 1)
                  _dropdown<String?>(
                    icon: Icons.class_outlined,
                    value: sections.contains(_section) ? _section : null,
                    items: [
                      const DropdownMenuItem(
                          value: null, child: Text('All sections')),
                      for (final s in sections)
                        DropdownMenuItem(value: s, child: Text('Sec. $s')),
                    ],
                    onChanged: (v) => setState(() => _section = v),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                    shown == 1
                        ? 'Showing 1 student'
                        : 'Showing $shown students',
                    style: TextStyle(color: C.muted, fontSize: 12.5)),
              ),
              if (_hasFilters)
                TextButton.icon(
                  onPressed: _clearFilters,
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: const Text('Clear filters'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, {bool mono = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: C.surface2,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text,
            style: TextStyle(
                color: C.muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFamily: mono ? 'monospace' : null)),
      );

  Widget _tile(SeasonVoter v, bool closed, bool emailReady) {
    final pw = _newPasswords[v.studentId] ?? v.password;
    final shown = _revealed.contains(v.studentId);
    final notCounted = v.isCandidate && !(_data?.counts(v) ?? true);
    final accent = notCounted
        ? C.blue
        : v.hasVoted
            ? C.ok
            : C.warnFg;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: cardBox(),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(width: 4, color: accent)),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: v.hasVoted ? C.okBg : C.tint,
                  child: v.hasVoted
                      ? Icon(Icons.check, color: C.ok)
                      : Text(v.initials,
                          style: TextStyle(
                              color: C.blue, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(v.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                          ),
                          if (!v.isActive) ...[
                            const SizedBox(width: 6),
                            _Badge('Inactive', C.surface2, C.muted),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(spacing: 5, runSpacing: 4, children: [
                        _pill(v.studentNum, mono: true),
                        _pill(v.gradeLevel),
                        if (v.section.isNotEmpty) _pill('Sec. ${v.section}'),
                        if (v.programCode != null) _pill(v.programCode!),
                      ]),
                      if (!closed)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Row(
                            children: [
                              Icon(
                                  v.passwordSentAt != null
                                      ? Icons.mark_email_read_outlined
                                      : Icons.mail_outline,
                                  size: 14,
                                  color: v.email == null
                                      ? C.danger
                                      : v.passwordSentAt != null
                                          ? C.ok
                                          : C.muted),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  v.email == null
                                      ? 'No school email. Check the student number.'
                                      : v.passwordSentAt != null
                                          ? '${v.email}  ·  sent ${fmtDate(v.passwordSentAt!.toLocal())}'
                                          : v.email!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color:
                                          v.email == null ? C.danger : C.muted,
                                      fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (!closed && pw != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            color: C.surface2,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.key_outlined,
                                  size: 16, color: C.muted),
                              const SizedBox(width: 6),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: Text(
                                  shown ? pw : '•' * pw.length,
                                  key: ValueKey(shown ? pw : 'hidden'),
                                  style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: shown ? 1.2 : 2,
                                      color: C.ink),
                                ),
                              ),
                              const SizedBox(width: 2),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip:
                                    shown ? 'Hide password' : 'Show password',
                                iconSize: 18,
                                icon: Icon(shown
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined),
                                onPressed: () => setState(() => shown
                                    ? _revealed.remove(v.studentId)
                                    : _revealed.add(v.studentId)),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Copy password',
                                iconSize: 18,
                                icon: const Icon(Icons.copy_rounded),
                                onPressed: () async {
                                  await Clipboard.setData(
                                      ClipboardData(text: pw));
                                  if (mounted) _toast('Password copied.');
                                },
                              ),
                              if (emailReady && v.email != null)
                                _sending.contains(v.studentId)
                                    ? const Padding(
                                        padding: EdgeInsets.all(10),
                                        child: SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2)),
                                      )
                                    : IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: v.passwordSentAt != null
                                            ? 'Email password again'
                                            : 'Email password to ${v.email}',
                                        iconSize: 18,
                                        color: v.passwordSentAt != null
                                            ? C.ok
                                            : C.blue,
                                        icon: const Icon(Icons.send_rounded),
                                        onPressed: () => _emailOne(v),
                                      ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (notCounted)
                      _Badge('Candidate', C.tint, C.blue)
                    else if (v.hasVoted)
                      _Badge('Voted', C.okBg, C.ok)
                    else
                      _Badge('Not voted', C.warnBg, C.warnFg),
                    if (v.isCandidate && !notCounted)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: _Badge('Candidate', C.tint, C.blue),
                      ),
                    if (v.votedAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(fmtDate(v.votedAt!.toLocal()),
                            style: TextStyle(color: C.muted, fontSize: 11)),
                      ),
                  ],
                ),
                if (!closed)
                  PopupMenuButton<String>(
                    tooltip: 'Options',
                    onSelected: (value) =>
                        value == 'email' ? _emailOne(v) : _reset(v),
                    itemBuilder: (_) => [
                      if (emailReady)
                        PopupMenuItem(
                          value: 'email',
                          enabled: v.email != null,
                          child: const ListTile(
                            dense: true,
                            leading: Icon(Icons.send_rounded),
                            title: Text('Email password'),
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'reset',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.lock_reset),
                          title: Text('Make new password'),
                        ),
                      ),
                    ],
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<SeasonVoter> _visible(SeasonVoters d) {
    final list = d.items.where((v) {
      if (_show == _Show.candidates && d.candidates > 0) {
        if (!v.isCandidate) return false;
      } else {
        // Candidates who cannot vote are only under Candidates.
        if (!d.counts(v)) return false;
        if (_show == _Show.voted && !v.hasVoted) return false;
        if (_show == _Show.notVoted && v.hasVoted) return false;
      }
      if (_gradeId != null && v.gradeLevelId != _gradeId) return false;
      if (_section != null && v.section != _section) return false;
      if (_q.isEmpty) return true;
      return v.fullName.toLowerCase().contains(_q) ||
          v.studentNum.toLowerCase().contains(_q) ||
          v.section.toLowerCase().contains(_q);
    }).toList();
    switch (_sort) {
      case _Sort.name:
        list.sort((a, b) => byName(a.fullName, b.fullName));
      case _Sort.grade:
        list.sort((a, b) {
          final g = a.gradeLevelId.compareTo(b.gradeLevelId);
          if (g != 0) return g;
          final s = byName(a.section, b.section);
          return s != 0 ? s : byName(a.fullName, b.fullName);
        });
      case _Sort.recentVote:
        list.sort((a, b) {
          final av = a.votedAt, bv = b.votedAt;
          if (av != null && bv != null) return bv.compareTo(av);
          if (av != null) return -1;
          if (bv != null) return 1;
          return byName(a.fullName, b.fullName);
        });
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final list = d == null ? const <SeasonVoter>[] : _visible(d);

    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Voters'),
        subtitle: '${widget.club}  ·  ${widget.schoolYear}',
        actions: [
          IconButton(
            tooltip: 'Student Manager',
            icon: const Icon(Icons.people_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => StudentManagerPage(
                        standalone: true,
                        initialGradeLevelIds: state.elections
                                .where((e) => e.id == widget.electionId)
                                .map((e) => e.levelIds)
                                .firstOrNull ??
                            const <int>{},
                        initialProgramIds: state.elections
                                .where((e) => e.id == widget.electionId)
                                .map((e) => e.programIds)
                                .firstOrNull ??
                            const <int>{},
                        initialSections: state.elections
                                .where((e) => e.id == widget.electionId)
                                .map((e) => e.sections)
                                .firstOrNull ??
                            const <String>{},
                      )),
            ),
          ),
          IconButton(
            tooltip: 'Export voter list with passwords',
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.download),
            onPressed: _exporting || d == null ? null : _export,
          ),
        ],
      ),
      body: CenteredBody(
        maxWidth: 1100,
        child: _loading && d == null
            ? const SkeletonLoader(rows: 5, padding: EdgeInsets.all(20))
            : _error != null && d == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: C.danger)),
                    ),
                  )
                : LayoutBuilder(builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 860;
                    final summary = wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 3, child: _header(d!)),
                              const SizedBox(width: 14),
                              Expanded(flex: 2, child: _passwordsCard(d)),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _header(d!),
                              const SizedBox(height: 12),
                              _passwordsCard(d),
                            ],
                          );
                    return RefreshIndicator(
                      onRefresh: _load,
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate([
                                FadeSlideIn(child: summary),
                                const SizedBox(height: 16),
                                FadeSlideIn(
                                    index: 1, child: _filters(d, list.length)),
                                if (list.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      d.total == 0
                                          ? 'No students are on this season\'s voter list. '
                                              'Active students of the allowed grade levels are added automatically.'
                                          : 'No students match these filters.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: C.muted),
                                    ),
                                  ),
                              ]),
                            ),
                          ),
                          // Built lazily so large voter lists scroll smoothly.
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                            sliver: SliverList.builder(
                              itemCount: list.length,
                              itemBuilder: (_, i) =>
                                  _tile(list[i], d.closed, d.emailReady),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const _Badge(this.text, this.bg, this.fg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(text,
          style:
              TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}
