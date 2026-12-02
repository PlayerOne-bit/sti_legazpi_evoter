import 'package:flutter/material.dart';

import '../data/api.dart';
import '../theme.dart';
import 'season_preview.dart';

/// "Get password" on the student sign-in screen. The student enters their student number
/// and picks an ongoing or upcoming season; the server checks their account and emails that
/// season's password to their school address (made from their last name and number).
Future<void> showGetPasswordDialog(BuildContext context,
    {String studentNum = ''}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _GetPasswordDialog(studentNum: studentNum),
  );
}

class _GetPasswordDialog extends StatefulWidget {
  final String studentNum;
  const _GetPasswordDialog({required this.studentNum});

  @override
  State<_GetPasswordDialog> createState() => _GetPasswordDialogState();
}

class _GetPasswordDialogState extends State<_GetPasswordDialog> {
  late final _number = TextEditingController(text: widget.studentNum.trim());
  List<PublicSeason> _ongoing = [];
  List<PublicSeason> _upcoming = [];
  bool _loading = true;
  String? _loadError;
  int? _seasonId;
  bool _sending = false;
  String? _error;
  String? _sentTo;

  @override
  void initState() {
    super.initState();
    _number.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final j = await Api.get('/api/seasons/public');
      Api.syncFrom(j['serverTime'] as String);
      if (!mounted) return;
      setState(() {
        _ongoing = [
          for (final s in j['ongoing'] as List)
            PublicSeason.fromJson(s as Map<String, dynamic>)
        ];
        _upcoming = [
          for (final s in j['upcoming'] as List)
            PublicSeason.fromJson(s as Map<String, dynamic>)
        ];
        final all = [..._ongoing, ..._upcoming];
        if (all.length == 1) _seasonId = all.first.id;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = 'Cannot load the seasons. Check your connection.';
        });
      }
    }
  }

  bool get _canSend =>
      !_sending && _seasonId != null && _number.text.trim().isNotEmpty;

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final j = await Api.post('/api/auth/student/password-email', {
        'studentNum': _number.text.trim(),
        'electionId': _seasonId,
      });
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sentTo = j['email'] as String;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.status == 429 && !e.message.contains('sent')
            ? 'Too many requests. Wait a few minutes and try again.'
            : e.message;
      });
    }
  }

  Widget _season(PublicSeason s, bool open) {
    final picked = _seasonId == s.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _sending ? null : () => setState(() => _seasonId = s.id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          decoration: BoxDecoration(
            color: picked ? C.tint : C.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: picked ? C.blue : C.line, width: picked ? 2 : 1),
          ),
          child: Row(
            children: [
              Icon(
                  picked
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: picked ? C.blue : C.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${s.club} · ${s.schoolYear}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        open
                            ? 'Voting open until ${fmtDate(s.end.toLocal())}'
                            : 'Opens ${fmtDate(s.start.toLocal())}',
                        style: TextStyle(color: C.muted, fontSize: 12.5)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: open ? C.okBg : C.surface2,
                    borderRadius: BorderRadius.circular(20)),
                child: Text(open ? 'Open' : 'Upcoming',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: open ? C.ok : C.muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final short = size.height < 520;

    if (_sentTo != null) {
      return AlertDialog(
        icon: Icon(Icons.mark_email_read_outlined, color: C.ok, size: 36),
        title: const Text('Password sent'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Text(
              'We sent your season password to $_sentTo. It can take a few '
              'minutes to arrive, so check your spam folder too.',
              textAlign: TextAlign.center),
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to sign in')),
        ],
      );
    }

    final none = !_loading && _ongoing.isEmpty && _upcoming.isEmpty;
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(
          horizontal: 16, vertical: short ? 8 : 24),
      title: const Text('Get your password'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  'Enter your student number and pick the season. We will email '
                  'that season\'s password to your school email.',
                  style: TextStyle(color: C.muted)),
              const SizedBox(height: 14),
              TextField(
                controller: _number,
                enabled: !_sending,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Student number',
                  prefixIcon: Icon(Icons.school),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Season',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_loadError != null)
                Row(
                  children: [
                    Expanded(
                        child: Text(_loadError!,
                            style: TextStyle(color: C.danger))),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                )
              else if (none)
                Text('There is no ongoing or upcoming season right now.',
                    style: TextStyle(color: C.muted))
              else ...[
                for (final s in _ongoing) _season(s, true),
                for (final s in _upcoming) _season(s, false),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: C.danger)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _canSend ? _send : null,
          icon: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.forward_to_inbox),
          label: Text(_sending ? 'Sending...' : 'Send my password'),
        ),
      ],
    );
  }
}
