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
  Set<int> programIds = {...?existing?.programIds};
  Set<String> sections = {...?existing?.sections};
  final sectionSearch = TextEditingController();
  String programGroup = 'Traditional';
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
                const SizedBox(height: 8),
                Row(children: [
                  const Expanded(
                      child: Text('Who can vote',
                          style: TextStyle(fontWeight: FontWeight.w700))),
                  if (!locked)
                    TextButton(
                      onPressed: () => setS(() {
                        levels = {...state.gradeLevels.map((g) => g.id)};
                        programIds.clear();
                        sections.clear();
                      }),
                      child: const Text('All students'),
                    ),
                ]),
                Text('Choose a school level, then narrow by grade or class.',
                    style: TextStyle(color: C.muted, fontSize: 12)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final band in const [
                    'Junior High School',
                    'Senior High School',
                    'Tertiary'
                  ])
                    FilterChip(
                      label: Text(band),
                      selected: state.gradeLevels
                          .where((g) => _band(g.name) == band)
                          .every((g) => levels.contains(g.id)),
                      onSelected: locked
                          ? null
                          : (selected) => setS(() {
                                for (final g in state.gradeLevels
                                    .where((g) => _band(g.name) == band)) {
                                  if (selected) {
                                    levels.add(g.id);
                                  } else {
                                    levels.remove(g.id);
                                  }
                                }
                                programIds.clear();
                                sections.clear();
                              }),
                    ),
                ]),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final g in state.gradeLevels)
                    FilterChip(
                      label: Text(g.name),
                      selected: levels.contains(g.id),
                      onSelected: locked
                          ? null
                          : (selected) => setS(() {
                                if (selected) {
                                  levels.add(g.id);
                                } else {
                                  levels.remove(g.id);
                                }
                                sections.clear();
                              }),
                    ),
                ]),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  title: Text(
                    'Optional: narrow by strand, course or section${programIds.isNotEmpty || sections.isNotEmpty ? ' · filtered' : ''}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                      'Only options found in the student list are shown.',
                      style: TextStyle(color: C.muted, fontSize: 11)),
                  children: [
                    if (levels.any((id) => [5, 6].contains(id))) ...[
                      Row(children: [
                        for (final group in const ['Traditional', 'Modern'])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(group),
                              selected: programGroup == group,
                              onSelected: (_) =>
                                  setS(() => programGroup = group),
                            ),
                          ),
                      ]),
                    ],
                    Builder(builder: (_) {
                      const traditional = {
                        'ABM',
                        'ASSH',
                        'BE',
                        'STEM',
                        'HUMSS',
                        'MAWD',
                        'ICT'
                      };
                      final shs = levels.any((id) => [5, 6].contains(id));
                      final tertiary = levels.any((id) => id >= 7);
                      final options = state.programs
                          .where((p) {
                            final code = p.code.toUpperCase();
                            const basicEdPrograms = {
                              'JHS',
                              'ACAD',
                              'TECH',
                              'ABM',
                              'ASSH',
                              'BE',
                              'STEM',
                              'HUMSS',
                              'MAWD',
                              'ICT'
                            };
                            final isTraditional = traditional.contains(code);
                            final isModern = code == 'ACAD' || code == 'TECH';
                            final shsOption = shs &&
                                (programGroup == 'Traditional'
                                    ? isTraditional
                                    : isModern);
                            final tertiaryOption =
                                tertiary && !basicEdPrograms.contains(code);
                            return shsOption || tertiaryOption;
                          })
                          .where((p) => state.students.any((s) =>
                              s.isActive &&
                              s.programId == p.id &&
                              levels.contains(s.gradeLevelId)))
                          .toList();
                      if (options.isEmpty) return const SizedBox.shrink();
                      return Wrap(spacing: 8, runSpacing: 4, children: [
                        for (final p in options)
                          FilterChip(
                            label: Text(p.code),
                            tooltip: p.name,
                            selected: programIds.contains(p.id),
                            onSelected: locked
                                ? null
                                : (selected) => setS(() {
                                      if (selected) {
                                        programIds.add(p.id);
                                      } else {
                                        programIds.remove(p.id);
                                      }
                                      sections.clear();
                                    }),
                          ),
                      ]);
                    }),
                    const SizedBox(height: 8),
                    TextField(
                      controller: sectionSearch,
                      enabled: !locked,
                      decoration: const InputDecoration(
                        labelText: 'Find a section',
                        hintText: 'Search available sections',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (_) => setS(() {}),
                    ),
                    Builder(builder: (_) {
                      final available = state.students
                          .where((s) =>
                              s.isActive &&
                              levels.contains(s.gradeLevelId) &&
                              (programIds.isEmpty ||
                                  (s.programId != null &&
                                      programIds.contains(s.programId))) &&
                              s.section.trim().isNotEmpty &&
                              (sectionSearch.text.trim().isEmpty ||
                                  s.section.toLowerCase().contains(
                                      sectionSearch.text.trim().toLowerCase())))
                          .map((s) => s.section.trim())
                          .toSet()
                          .toList()
                        ..sort();
                      return Wrap(spacing: 8, runSpacing: 4, children: [
                        if (sections.isNotEmpty)
                          ActionChip(
                              label: const Text('Clear section filter'),
                              onPressed: locked
                                  ? null
                                  : () => setS(() => sections.clear())),
                        for (final section in available)
                          FilterChip(
                            label: Text(section),
                            selected: sections.any((s) =>
                                s.toLowerCase() == section.toLowerCase()),
                            onSelected: locked
                                ? null
                                : (selected) => setS(() {
                                      if (selected) {
                                        sections.add(section);
                                      } else {
                                        sections.removeWhere((s) =>
                                            s.toLowerCase() ==
                                            section.toLowerCase());
                                      }
                                    }),
                          ),
                      ]);
                    }),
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
                        programIds: programIds,
                        sections: sections,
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

String _band(String name) {
  if (name.toLowerCase().startsWith('tertiary')) return 'Tertiary';
  final grade = int.tryParse(RegExp(r'\d+').firstMatch(name)?.group(0) ?? '');
  return (grade ?? 0) >= 11 ? 'Senior High School' : 'Junior High School';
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
