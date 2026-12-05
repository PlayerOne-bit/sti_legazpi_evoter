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
  final programSearch = TextEditingController();
  String programGroup = 'Traditional';
  bool specificAudience = existing != null &&
      (levels.length != state.gradeLevels.length ||
          programIds.isNotEmpty ||
          sections.isNotEmpty);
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
        final selectedBands = [
          'Junior High School',
          'Senior High School',
          'Tertiary',
        ]
            .where((band) => levels.any((id) {
                  final grade = state.gradeLevels.where((g) => g.id == id);
                  return grade.isNotEmpty && _band(grade.first.name) == band;
                }))
            .toList();
        const traditional = {
          'ABM',
          'ASSH',
          'BE',
          'STEM',
          'HUMSS',
          'MAWD',
          'ICT'
        };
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
        final hasShs = levels.any((id) => id == 5 || id == 6);
        final hasTertiary = levels.any((id) => id >= 7);
        final availablePrograms = state.programs
            .where((program) {
              final code = program.code.toUpperCase();
              final isTraditional = traditional.contains(code);
              final isModern = code == 'ACAD' || code == 'TECH';
              final shsMatch = hasShs &&
                  (programGroup == 'Traditional' ? isTraditional : isModern);
              final tertiaryMatch =
                  hasTertiary && !basicEdPrograms.contains(code);
              return (shsMatch || tertiaryMatch) &&
                  state.students.any((student) =>
                      student.isActive &&
                      student.programId == program.id &&
                      levels.contains(student.gradeLevelId));
            })
            .where((program) =>
                programSearch.text.trim().isEmpty ||
                program.code
                    .toLowerCase()
                    .contains(programSearch.text.trim().toLowerCase()) ||
                program.name
                    .toLowerCase()
                    .contains(programSearch.text.trim().toLowerCase()))
            .toList();
        final availableSections = state.students
            .where((student) =>
                student.isActive &&
                levels.contains(student.gradeLevelId) &&
                (programIds.isEmpty ||
                    (student.programId != null &&
                        programIds.contains(student.programId))) &&
                student.section.trim().isNotEmpty &&
                (sectionSearch.text.trim().isEmpty ||
                    student.section
                        .toLowerCase()
                        .contains(sectionSearch.text.trim().toLowerCase())))
            .map((student) => student.section.trim())
            .toSet()
            .toList()
          ..sort();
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
                _AudienceCard(
                  enabled: !locked,
                  specific: specificAudience,
                  levels: levels,
                  programs: programIds,
                  sections: sections,
                  grades: state.gradeLevels,
                  selectedBands: selectedBands.toSet(),
                  hasShs: hasShs,
                  availablePrograms: availablePrograms,
                  availableSections: availableSections,
                  programGroup: programGroup,
                  programSearch: programSearch,
                  sectionSearch: sectionSearch,
                  onSearchChanged: (_) => setS(() {}),
                  onSpecificChanged: (specific) => setS(() {
                    if (!specific) {
                      specificAudience = false;
                      levels = {...state.gradeLevels.map((grade) => grade.id)};
                      programIds.clear();
                      sections.clear();
                    } else if (!specificAudience) {
                      specificAudience = true;
                      levels.clear();
                    }
                  }),
                  onBandChanged: (band, selected) => setS(() {
                    specificAudience = true;
                    for (final grade in state.gradeLevels
                        .where((grade) => _band(grade.name) == band)) {
                      if (selected) {
                        levels.add(grade.id);
                      } else {
                        levels.remove(grade.id);
                      }
                    }
                    programIds.removeWhere((id) => !state.students.any(
                        (student) =>
                            student.programId == id &&
                            levels.contains(student.gradeLevelId)));
                    sections.clear();
                  }),
                  onGradeChanged: (gradeId, selected) => setS(() {
                    if (selected) {
                      levels.add(gradeId);
                    } else {
                      levels.remove(gradeId);
                    }
                    sections.clear();
                  }),
                  onProgramGroupChanged: (value) => setS(() {
                    programGroup = value;
                    programIds.clear();
                  }),
                  onProgramToggle: (id, selected) => setS(() {
                    if (selected) {
                      programIds.add(id);
                    } else {
                      programIds.remove(id);
                    }
                    sections.clear();
                  }),
                  onSectionToggle: (section, selected) => setS(() {
                    if (selected) {
                      sections.add(section);
                    } else {
                      sections.removeWhere((value) =>
                          value.toLowerCase() == section.toLowerCase());
                    }
                  }),
                  onClearRefinements: () => setS(() {
                    programIds.clear();
                    sections.clear();
                  }),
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
  clubCtl.dispose();
  sectionSearch.dispose();
  programSearch.dispose();
}

String _band(String name) {
  if (name.toLowerCase().startsWith('tertiary')) return 'Tertiary';
  final grade = int.tryParse(RegExp(r'\d+').firstMatch(name)?.group(0) ?? '');
  return (grade ?? 0) >= 11 ? 'Senior High School' : 'Junior High School';
}

class _AudienceCard extends StatelessWidget {
  const _AudienceCard({
    required this.enabled,
    required this.specific,
    required this.levels,
    required this.programs,
    required this.sections,
    required this.grades,
    required this.selectedBands,
    required this.hasShs,
    required this.availablePrograms,
    required this.availableSections,
    required this.programGroup,
    required this.programSearch,
    required this.sectionSearch,
    required this.onSearchChanged,
    required this.onSpecificChanged,
    required this.onBandChanged,
    required this.onGradeChanged,
    required this.onProgramGroupChanged,
    required this.onProgramToggle,
    required this.onSectionToggle,
    required this.onClearRefinements,
  });

  final bool enabled, specific, hasShs;
  final Set<int> levels, programs;
  final Set<String> sections, selectedBands;
  final List<GradeLevel> grades;
  final List<Program> availablePrograms;
  final List<String> availableSections;
  final String programGroup;
  final TextEditingController programSearch, sectionSearch;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<bool> onSpecificChanged;
  final void Function(String, bool) onBandChanged;
  final void Function(int, bool) onGradeChanged;
  final ValueChanged<String> onProgramGroupChanged;
  final void Function(int, bool) onProgramToggle;
  final void Function(String, bool) onSectionToggle;
  final VoidCallback onClearRefinements;

  @override
  Widget build(BuildContext context) {
    final refinementCount = programs.length + sections.length;
    final summary = !specific
        ? 'All students in this school year'
        : '${levels.length} grade levels'
            '${refinementCount > 0 ? ' · $refinementCount extra filters' : ''}';
    const bands = ['Junior High School', 'Senior High School', 'Tertiary'];
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.surface2,
        border: Border.all(color: C.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.groups_outlined, color: C.blue),
          const SizedBox(width: 8),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Who can vote?',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                Text(summary, style: TextStyle(color: C.muted, fontSize: 12)),
              ])),
          if (refinementCount > 0 && enabled)
            TextButton(
                onPressed: onClearRefinements, child: const Text('Clear')),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('All students')),
            ButtonSegment(value: true, label: Text('Choose levels')),
          ],
          selected: {specific},
          onSelectionChanged:
              enabled ? (v) => onSpecificChanged(v.first) : null,
        ),
        if (specific) ...[
          const SizedBox(height: 12),
          Text('1 · School level',
              style: TextStyle(
                  color: C.muted, fontSize: 12, fontWeight: FontWeight.w700)),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final band in bands)
              FilterChip(
                visualDensity: VisualDensity.compact,
                label: Text(band),
                selected: selectedBands.contains(band) &&
                    grades
                        .where((g) => _band(g.name) == band)
                        .every((g) => levels.contains(g.id)),
                onSelected: enabled ? (v) => onBandChanged(band, v) : null,
              ),
          ]),
          for (final band in bands)
            if (selectedBands.contains(band)) ...[
              const SizedBox(height: 5),
              Text('2 · ${band == 'Tertiary' ? 'College year' : 'Grade'}',
                  style: TextStyle(color: C.muted, fontSize: 11)),
              Wrap(spacing: 6, runSpacing: 3, children: [
                for (final grade in grades.where((g) => _band(g.name) == band))
                  FilterChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(grade.name),
                    selected: levels.contains(grade.id),
                    onSelected:
                        enabled ? (v) => onGradeChanged(grade.id, v) : null,
                  ),
              ]),
            ],
          if (levels.isNotEmpty)
            Theme(
              data:
                  Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text(
                    '3 · Optional filters${refinementCount > 0 ? ' ($refinementCount selected)' : ''}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                subtitle: Text('Strand, course or section',
                    style: TextStyle(color: C.muted, fontSize: 11)),
                children: [
                  if (hasShs)
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                            value: 'Traditional', label: Text('Traditional')),
                        ButtonSegment(value: 'Modern', label: Text('Modern')),
                      ],
                      selected: {programGroup},
                      onSelectionChanged: enabled
                          ? (v) => onProgramGroupChanged(v.first)
                          : null,
                    ),
                  if (availablePrograms.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: programSearch,
                      enabled: enabled,
                      decoration: const InputDecoration(
                          labelText: 'Search strands or courses',
                          prefixIcon: Icon(Icons.search),
                          isDense: true),
                      onChanged: onSearchChanged,
                    ),
                    Wrap(spacing: 6, runSpacing: 3, children: [
                      for (final p in availablePrograms.take(10))
                        FilterChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(p.code),
                          tooltip: p.name,
                          selected: programs.contains(p.id),
                          onSelected:
                              enabled ? (v) => onProgramToggle(p.id, v) : null,
                        ),
                    ]),
                  ],
                  if (sections.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Selected sections',
                          style: TextStyle(
                              color: C.muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ),
                    Wrap(spacing: 6, runSpacing: 3, children: [
                      for (final section in sections)
                        InputChip(
                          label: Text(section),
                          onDeleted: enabled
                              ? () => onSectionToggle(section, false)
                              : null,
                        ),
                    ]),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    controller: sectionSearch,
                    enabled: enabled,
                    decoration: const InputDecoration(
                        labelText: 'Search available sections',
                        prefixIcon: Icon(Icons.search),
                        isDense: true),
                    onChanged: onSearchChanged,
                  ),
                  if (availableSections.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('No matching active student sections.',
                            style: TextStyle(color: C.muted, fontSize: 11)),
                      ),
                    )
                  else
                    Wrap(spacing: 6, runSpacing: 3, children: [
                      for (final section in availableSections.take(10))
                        FilterChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(section),
                          selected: sections.any(
                              (s) => s.toLowerCase() == section.toLowerCase()),
                          onSelected: enabled
                              ? (v) => onSectionToggle(section, v)
                              : null,
                        ),
                    ]),
                ],
              ),
            ),
        ],
      ]),
    );
  }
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
