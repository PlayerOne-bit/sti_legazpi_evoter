import 'package:flutter/material.dart';
import 'form_dialog.dart';
import 'season_range_picker.dart';
import '../../data/mock.dart';
import '../../theme.dart';

Future<void> showElectionForm(BuildContext context,
    {Election? existing}) async {
  final locked = existing != null && existing.status != ElectionStatus.upcoming;

  final clubCtl = TextEditingController(text: existing?.club ?? '');
  String year = existing?.schoolYear ?? state.schoolYears[1];
  final now = DateTime.now();
  DateTime start = existing?.startDate ??
      DateTime(now.year, now.month, now.day, 8).add(const Duration(days: 7));
  DateTime end =
      existing?.endDate ?? start.add(const Duration(days: 2, hours: 9));
  Set<int> levels = {
    ...(existing?.levelIds ?? state.gradeLevels.map((g) => g.id))
  };
  bool candidatesCanVote = existing?.candidatesCanVote ?? false;
  String? error;
  bool getClubError() =>
      error != null &&
      RegExp(r'club|name|already has a season', caseSensitive: false)
          .hasMatch(error!);
  bool saving = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        return FormDialog(
          title: Text(
              existing == null ? 'Create voting season' : 'Edit voting season'),
          builder: (wide) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FormColumns(wide: wide, left: [
                DropdownButtonFormField<String>(
                  initialValue: year,
                  decoration: const InputDecoration(labelText: 'School year'),
                  items: [
                    for (final y in state.schoolYears)
                      DropdownMenuItem(value: y, child: Text(y))
                  ],
                  onChanged: locked ? null : (v) => setS(() => year = v!),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: clubCtl,
                  enabled: !locked,
                  onChanged: (_) {
                    if (error != null) setS(() => error = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Club',
                    errorText: getClubError() ? 'Check this club name.' : null,
                    enabledBorder: getClubError()
                        ? const OutlineInputBorder(
                            borderSide:
                                BorderSide(color: Colors.red, width: 1.5))
                        : null,
                    focusedBorder: getClubError()
                        ? const OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.red, width: 2))
                        : null,
                  ),
                ),
                if (error != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(error!,
                          style: TextStyle(color: C.danger, fontSize: 12))),
                if (!locked) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      for (final c in state.clubs)
                        _DeletableChip(
                          label: c.name,
                          onPressed: () => setS(() => clubCtl.text = c.name),
                          onDelete: saving
                              ? null
                              : () async {
                                  final ok = await showDialog<bool>(
                                    context: ctx,
                                    builder: (d) => AlertDialog(
                                      title: Text('Delete ${c.name}?'),
                                      content: const Text(
                                          'Removes this club from the suggestions. '
                                          'Clubs that already have a season cannot be deleted.'),
                                      actions: [
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(d, false),
                                            child: const Text('Cancel')),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                              backgroundColor: C.danger),
                                          onPressed: () =>
                                              Navigator.pop(d, true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok != true) return;
                                  final err = await state.deleteClub(c.id);
                                  if (ctx.mounted) setS(() => error = err);
                                },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                SeasonDatesTile(
                  start: start,
                  end: end,
                  onTap: () async {
                    final r = await showSeasonRangePicker(
                      ctx,
                      start: start,
                      end: end,
                      others:
                          state.elections.where((e) => e.id != existing?.id),
                      startLocked: locked,
                    );
                    if (r != null) {
                      setS(() {
                        start = r.start;
                        end = r.end;
                        error = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Who can vote',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    if (!locked) ...[
                      TextButton(
                        onPressed: () => setS(() =>
                            levels = {...state.gradeLevels.map((g) => g.id)}),
                        child: const Text('All'),
                      ),
                      TextButton(
                        onPressed: () => setS(() => levels = <int>{}),
                        child: const Text('Clear'),
                      ),
                    ],
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final g in state.gradeLevels)
                      FilterChip(
                        label: Text(g.name),
                        selected: levels.contains(g.id),
                        onSelected: locked
                            ? null
                            : (v) => setS(() {
                                  if (v) {
                                    levels.add(g.id);
                                  } else {
                                    levels.remove(g.id);
                                  }
                                }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Candidates can vote'),
                  subtitle: Text(
                    candidatesCanVote
                        ? 'Students running in this season can also vote.'
                        : 'Students running in this season cannot vote.',
                    style: TextStyle(color: C.muted, fontSize: 12),
                  ),
                  value: candidatesCanVote,
                  onChanged:
                      locked ? null : (v) => setS(() => candidatesCanVote = v),
                ),
              ], right: [
                if (!wide) const Divider(height: 32),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: C.tint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.how_to_reg_outlined, size: 18, color: C.blue),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Add candidates and set positions from Candidates on the season card after saving.',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setS(() {
                        saving = true;
                        error = null;
                      });
                      final err = await state.saveElection(
                        id: existing?.id,
                        schoolYear: year,
                        club: clubCtl.text,
                        start: start,
                        end: end,
                        levels: levels,
                        candidatesCanVote: candidatesCanVote,
                      );
                      if (err != null) {
                        setS(() {
                          saving = false;
                          error = err;
                        });
                        return;
                      }

                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              child: Text(saving
                  ? 'Saving...'
                  : (existing == null ? 'Create season' : 'Save changes')),
            ),
          ],
        );
      },
    ),
  );
}

class _DeletableChip extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final VoidCallback? onDelete;
  const _DeletableChip(
      {required this.label, required this.onPressed, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ActionChip(label: Text(label), onPressed: onPressed),
        Positioned(
          top: -6,
          right: -6,
          child: Tooltip(
            message: 'Delete $label',
            child: Material(
              color: onDelete == null ? C.muted : C.danger,
              shape: const CircleBorder(),
              elevation: 1,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onDelete,
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.close, size: 12, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
