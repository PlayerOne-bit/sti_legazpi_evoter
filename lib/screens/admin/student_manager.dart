import 'package:flutter/material.dart';
import '../../widgets/responsive_grid.dart';
import '../../widgets/anim.dart';
import '../../data/admin_accounts.dart';
import '../../data/api.dart';
import '../../data/excel_io.dart';
import '../../data/mock.dart';
import '../../theme.dart';
import '../../widgets/admin/student_card.dart';
import '../../widgets/admin/student_form.dart';

enum _ExcelAction { importFile, template }

enum _Status { active, inactive, all }

enum _Level {
  jhs('Junior High'),
  shs('Senior High'),
  tertiary('Tertiary');

  const _Level(this.label);
  final String label;
}

class StudentManagerPage extends StatefulWidget {
  final bool standalone;
  final Set<int>? initialGradeLevelIds;
  final Set<int>? initialProgramIds;
  final Set<String>? initialSections;
  const StudentManagerPage(
      {super.key,
      this.standalone = false,
      this.initialGradeLevelIds,
      this.initialProgramIds,
      this.initialSections});

  @override
  State<StudentManagerPage> createState() => _StudentManagerPageState();
}

class _StudentManagerPageState extends State<StudentManagerPage> {
  String q = '';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool busy = false;
  _Status status = _Status.active;
  String? schoolYear;
  _Level? level;
  final Set<int> gradeLevelIds = {};
  final Set<int> programIds = {};

  /// Lower-case section names.
  final Set<String> sections = {};

  /// Limit the list to the audience of the season this page was opened from.
  bool _seasonScope = false;
  bool _showFilters = false;
  int _studentPage = 1;
  static const _studentPageSize = 100;

  bool get _fromSeason =>
      (widget.initialGradeLevelIds?.isNotEmpty ?? false) ||
      (widget.initialProgramIds?.isNotEmpty ?? false) ||
      (widget.initialSections?.isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _seasonScope = _fromSeason;
    state.loadStudents();
    _checkSuper();
  }

  /// Only the super admin may edit students; others still add, deactivate and delete.
  bool _isSuper = false;

  Future<void> _checkSuper() async {
    try {
      final me = await AdminApi.account();
      if (mounted) setState(() => _isSuper = me.isSuper);
    } on ApiException catch (_) {}
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Asks how Grade 11 and 12 strands in the file are saved. Null means cancelled.
  Future<bool?> _askShsTrack() {
    var modern = false;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Import students'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Grade 11 and 12 track'),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Traditional')),
                    ButtonSegment(value: true, label: Text('Modern')),
                  ],
                  selected: {modern},
                  onSelectionChanged: (v) => setS(() => modern = v.first),
                ),
                const SizedBox(height: 12),
                Text(
                  modern
                      ? 'Strands become modern tracks: ABM, ASSH, BE, STEM and HUMSS '
                          'are saved as ACAD (Academic Track); MAWD and ICT as TECH '
                          '(Technical-Professional Track).'
                      : 'Strands are saved as written in the PROGRAM column '
                          '(ABM, ASSH, BE, STEM, HUMSS, MAWD, ICT).',
                  style: const TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                const Text('Grade 7 to 10 students are saved as JHS.',
                    style: TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, modern),
                child: const Text('Choose file')),
          ],
        ),
      ),
    );
  }

  Future<void> _excel(_ExcelAction action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      switch (action) {
        case _ExcelAction.importFile:
          final modern = await _askShsTrack();
          if (modern == null) return;
          final result = await ExcelIo.pickAndImport(modernShs: modern);
          if (result != null) {
            await state.refreshAdmin();
            if (mounted) await showImportResult(context, result);
          }
        case _ExcelAction.template:
          _toast(await ExcelIo.saveTemplate());
      }
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _setActive(Student s, bool active) async {
    if (!active) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Mark ${s.fullName} inactive?'),
          content: const Text(
              'Use this for students who graduated, were expelled, shifted or transferred. '
              'They are taken off the voter list of upcoming and open seasons and can no '
              'longer sign in. Votes already cast are kept.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Mark inactive')),
          ],
        ),
      );
      if (ok != true) return;
    }
    final err = await state.setStudentActive(s.id, active);
    _toast(err ??
        (active
            ? '${s.fullName} is active again.'
            : '${s.fullName} is now inactive.'));
  }

  Future<void> _delete(Student s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${s.fullName}?'),
        content: const Text(
            'This removes the student for good. To keep their record, mark them inactive instead.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete student')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await state.deleteStudent(s.id);
    _toast(err ?? '${s.fullName} was deleted.');
  }

  Widget _dropdown<T>({
    required T? value,
    required String allLabel,
    required List<(T, String)> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: value == null ? C.surface2 : C.tint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: value == null ? C.line : C.blue),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T?>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          icon:
              Icon(Icons.expand_more, color: value == null ? C.muted : C.blue),
          style: TextStyle(
              color: value == null ? C.ink : C.blue,
              fontWeight: FontWeight.w700,
              fontSize: 13),
          items: [
            DropdownMenuItem<T?>(value: null, child: Text(allLabel)),
            for (final (v, label) in items)
              DropdownMenuItem<T?>(value: v, child: Text(label)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }

  _Level _levelOf(int gradeId) {
    final grade = state.gradeLevels.where((g) => g.id == gradeId).firstOrNull;
    if (grade == null) return _Level.jhs;
    if (grade.tertiary) return _Level.tertiary;
    final n =
        int.tryParse(RegExp(r'\d+').firstMatch(grade.name)?.group(0) ?? '') ??
            0;
    return n >= 11 ? _Level.shs : _Level.jhs;
  }

  bool _inSeason(Student s) {
    if (!_seasonScope) return true;
    final grades = widget.initialGradeLevelIds ?? const <int>{};
    if (grades.isNotEmpty && !grades.contains(s.gradeLevelId)) return false;
    final programs = widget.initialProgramIds ?? const <int>{};
    if (programs.isNotEmpty &&
        (s.programId == null || !programs.contains(s.programId))) {
      return false;
    }
    final seasonSections = widget.initialSections ?? const <String>{};
    if (seasonSections.isNotEmpty &&
        !seasonSections.any(
            (section) => section.toLowerCase() == s.section.toLowerCase())) {
      return false;
    }
    return true;
  }

  void _update(VoidCallback change) => setState(() {
        change();
        _studentPage = 1;
      });

  void _clearFilters() => _update(() {
        schoolYear = null;
        level = null;
        gradeLevelIds.clear();
        programIds.clear();
        sections.clear();
      });

  Future<void> _pickSections(List<String> options) async {
    final selected = {...sections};
    final search = TextEditingController();
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final term = search.text.trim().toLowerCase();
          final shown =
              options.where((s) => s.toLowerCase().contains(term)).toList();
          return AlertDialog(
            title: const Text('Filter by section'),
            content: SizedBox(
              width: 380,
              height: 420,
              child: Column(
                children: [
                  TextField(
                    controller: search,
                    autofocus: true,
                    decoration: const InputDecoration(
                        hintText: 'Search sections',
                        prefixIcon: Icon(Icons.search)),
                    onChanged: (_) => setS(() {}),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: shown.isEmpty
                        ? Center(
                            child: Text('No sections match.',
                                style: TextStyle(color: C.muted)))
                        : ListView(children: [
                            for (final s in shown)
                              CheckboxListTile(
                                dense: true,
                                title: Text(s),
                                value: selected.contains(s.toLowerCase()),
                                onChanged: (v) => setS(() => v == true
                                    ? selected.add(s.toLowerCase())
                                    : selected.remove(s.toLowerCase())),
                              ),
                          ]),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, <String>{}),
                  child: const Text('Clear')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, selected),
                  child: Text(selected.isEmpty
                      ? 'Apply'
                      : 'Apply (${selected.length})')),
            ],
          );
        },
      ),
    );
    search.dispose();
    if (result != null) {
      _update(() => sections
        ..clear()
        ..addAll(result));
    }
  }

  Widget _filterLabel(String text) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text(text,
            style: TextStyle(
                color: C.muted, fontSize: 12, fontWeight: FontWeight.w800)),
      );

  /// School level, then grade, then strand or course, then section. Each step only
  /// offers values that exist among the students left by the steps before it.
  Widget _filterPanel({
    required Set<_Level> levels,
    required List<GradeLevel> gradeOptions,
    required Map<int, String> programOptions,
    required List<String> sectionOptions,
  }) {
    final programLabel =
        level == _Level.shs ? 'STRAND / TRACK' : 'COURSE / PROGRAM';
    final programNames = {for (final p in state.programs) p.id: p.name};
    final programEntries = programOptions.entries.toList()
      ..sort((a, b) => byName(a.value, b.value));
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: cardBox(),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _filterLabel('SCHOOL LEVEL'),
            Wrap(spacing: 8, runSpacing: 6, children: [
              ChoiceChip(
                label: const Text('All levels'),
                selected: level == null,
                onSelected: (_) => _update(() {
                  level = null;
                  gradeLevelIds.clear();
                  programIds.clear();
                }),
              ),
              for (final l in _Level.values)
                if (levels.contains(l))
                  ChoiceChip(
                    label: Text(l.label),
                    selected: level == l,
                    onSelected: (_) => _update(() {
                      level = l;
                      gradeLevelIds.clear();
                      programIds.clear();
                    }),
                  ),
            ]),
            if (level != null && gradeOptions.length > 1) ...[
              _filterLabel(
                  level == _Level.tertiary ? 'YEAR LEVEL' : 'GRADE LEVEL'),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final g in gradeOptions)
                  FilterChip(
                    label: Text(g.name),
                    selected: gradeLevelIds.contains(g.id),
                    onSelected: (v) => _update(() => v
                        ? gradeLevelIds.add(g.id)
                        : gradeLevelIds.remove(g.id)),
                  ),
              ]),
            ],
            if (level != null &&
                level != _Level.jhs &&
                programEntries.isNotEmpty) ...[
              _filterLabel(programLabel),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final p in programEntries)
                  Tooltip(
                    message: programNames[p.key] ?? p.value,
                    child: FilterChip(
                      label: Text(p.value),
                      selected: programIds.contains(p.key),
                      onSelected: (v) => _update(() =>
                          v ? programIds.add(p.key) : programIds.remove(p.key)),
                    ),
                  ),
              ]),
            ],
            if (level == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    'Pick a school level to filter by grade, strand or course.',
                    style: TextStyle(color: C.muted, fontSize: 12)),
              ),
            if (sectionOptions.isNotEmpty) ...[
              _filterLabel('SECTION'),
              if (sectionOptions.length <= 12)
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final s in sectionOptions)
                    FilterChip(
                      label: Text(s),
                      selected: sections.contains(s.toLowerCase()),
                      onSelected: (v) => _update(() => v
                          ? sections.add(s.toLowerCase())
                          : sections.remove(s.toLowerCase())),
                    ),
                ])
              else
                OutlinedButton.icon(
                  onPressed: () => _pickSections(sectionOptions),
                  icon: const Icon(Icons.class_outlined, size: 18),
                  label: Text(sections.isEmpty
                      ? 'Choose sections (${sectionOptions.length})'
                      : '${sections.length} section${sections.length == 1 ? '' : 's'} selected'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final term = q.trim().toLowerCase();
        final years = {
          currentSchoolYear(),
          ...state.studentSchoolYears,
        }.toList()
          ..sort((a, b) => b.compareTo(a));
        final active = state.students.where((s) => s.isActive).length;
        final inactive = state.students.length - active;

        // Each filter step narrows the options offered by the next one. Selections
        // that no longer have a matching option are ignored, so nothing filters invisibly.
        final base = state.students.where((s) {
          if (status == _Status.active && !s.isActive) return false;
          if (status == _Status.inactive && s.isActive) return false;
          if (schoolYear != null && s.schoolYear != schoolYear) return false;
          return _inSeason(s);
        }).toList();
        final levels = {for (final s in base) _levelOf(s.gradeLevelId)};
        final activeLevel = levels.contains(level) ? level : null;
        final byLevel = activeLevel == null
            ? base
            : base
                .where((s) => _levelOf(s.gradeLevelId) == activeLevel)
                .toList();
        final gradeOptions = activeLevel == null
            ? const <GradeLevel>[]
            : state.gradeLevels
                .where((g) => byLevel.any((s) => s.gradeLevelId == g.id))
                .toList();
        final grades = gradeLevelIds
            .where((id) => gradeOptions.any((g) => g.id == id))
            .toSet();
        final byGrade = grades.isEmpty
            ? byLevel
            : byLevel.where((s) => grades.contains(s.gradeLevelId)).toList();
        final programOptions = activeLevel == null || activeLevel == _Level.jhs
            ? const <int, String>{}
            : {
                for (final s in byGrade)
                  if (s.programId != null)
                    s.programId!: s.programCode ??
                        state.programs
                            .where((p) => p.id == s.programId)
                            .map((p) => p.code)
                            .firstOrNull ??
                        'Program ${s.programId}',
              };
        final programs = programIds.where(programOptions.containsKey).toSet();
        final byProgram = programs.isEmpty
            ? byGrade
            : byGrade.where((s) => programs.contains(s.programId)).toList();
        final sectionByKey = <String, String>{
          for (final s in byProgram)
            if (s.section.trim().isNotEmpty)
              s.section.trim().toLowerCase(): s.section.trim(),
        };
        final sectionOptions = sectionByKey.values.toList()..sort(byName);
        final pickedSections = sections.where(sectionByKey.containsKey).toSet();
        final bySection = pickedSections.isEmpty
            ? byProgram
            : byProgram
                .where((s) =>
                    pickedSections.contains(s.section.trim().toLowerCase()))
                .toList();
        final filteredStudents = bySection.where((s) {
          if (term.isEmpty) return true;
          return s.fullName.toLowerCase().contains(term) ||
              s.studentNum.toLowerCase().contains(term) ||
              (s.programCode ?? '').toLowerCase().contains(term) ||
              s.section.toLowerCase().contains(term);
        }).toList();
        final filterCount = (activeLevel == null ? 0 : 1) +
            grades.length +
            programs.length +
            pickedSections.length;
        final hasFilters = filterCount > 0 || schoolYear != null;

        // Removable chips for the filters in use, shown while the panel is closed.
        final activeChips = <Widget>[
          if (activeLevel != null)
            InputChip(
              label: Text(activeLevel.label),
              onDeleted: () => _update(() {
                level = null;
                gradeLevelIds.clear();
                programIds.clear();
              }),
            ),
          for (final g in gradeOptions.where((g) => grades.contains(g.id)))
            InputChip(
              label: Text(g.name),
              onDeleted: () => _update(() => gradeLevelIds.remove(g.id)),
            ),
          for (final id in programs)
            InputChip(
              label: Text(programOptions[id]!),
              onDeleted: () => _update(() => programIds.remove(id)),
            ),
          for (final key in pickedSections)
            InputChip(
              label: Text('Sec. ${sectionByKey[key]}'),
              onDeleted: () => _update(() => sections.remove(key)),
            ),
        ];

        final pageCount = (filteredStudents.length / _studentPageSize)
            .ceil()
            .clamp(1, 1 << 30)
            .toInt();
        final page = _studentPage.clamp(1, pageCount);
        final pageStudents = filteredStudents
            .skip((page - 1) * _studentPageSize)
            .take(_studentPageSize)
            .toList();
        final header = <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Search name, number, section or program',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: q.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _search.clear();
                                _update(() => q = '');
                              },
                            ),
                    ),
                    onChanged: (v) => _update(() => q = v),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: filterCount > 0,
                  label: Text('$filterCount'),
                  backgroundColor: C.blue,
                  child: IconButton(
                    tooltip: _showFilters ? 'Hide filters' : 'Show filters',
                    isSelected: _showFilters,
                    style: IconButton.styleFrom(
                      backgroundColor: _showFilters ? C.tint : null,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: Icon(Icons.tune_rounded,
                        color:
                            filterCount > 0 || _showFilters ? C.blue : C.muted),
                    onPressed: () =>
                        setState(() => _showFilters = !_showFilters),
                  ),
                ),
                if (busy)
                  const SizedBox(
                    width: 48,
                    height: 48,
                    child: Padding(
                      padding: EdgeInsets.all(13),
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  )
                else
                  PopupMenuButton<_ExcelAction>(
                    tooltip: 'Excel',
                    icon: Icon(Icons.table_view, color: C.blue),
                    onSelected: _excel,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: _ExcelAction.importFile,
                          child: Text('Import students (.xls, .xlsx)')),
                      PopupMenuItem(
                          value: _ExcelAction.template,
                          child: Text('Download template')),
                    ],
                  ),
                const SizedBox(width: 4),
                Pressable(
                  child: IconButton.filled(
                    tooltip: 'Add student',
                    style: IconButton.styleFrom(
                      backgroundColor: C.yellow,
                      foregroundColor: C.onYellow,
                      minimumSize: const Size(50, 50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.person_add),
                    onPressed: () => showStudentForm(context),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_Status>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: _Status.active,
                      icon: const Icon(Icons.verified_user_outlined, size: 18),
                      label: Text('Active ($active)')),
                  ButtonSegment(
                      value: _Status.inactive,
                      icon: const Icon(Icons.person_off_outlined, size: 18),
                      label: Text('Inactive ($inactive)')),
                  ButtonSegment(
                      value: _Status.all,
                      label: Text('All (${state.students.length})')),
                ],
                selected: {status},
                onSelectionChanged: (v) => _update(() => status = v.first),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                if (_fromSeason) ...[
                  Tooltip(
                    message: _seasonScope
                        ? 'Showing only students in this season\'s audience. Tap to show all students.'
                        : 'Tap to show only students in this season\'s audience.',
                    child: FilterChip(
                      avatar: Icon(Icons.how_to_vote_outlined,
                          size: 18, color: _seasonScope ? C.blue : C.muted),
                      showCheckmark: false,
                      label: const Text('Season audience'),
                      selected: _seasonScope,
                      onSelected: (v) => _update(() => _seasonScope = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                _dropdown<String>(
                  value: schoolYear,
                  allLabel: 'All school years',
                  items: [for (final y in years) (y, 'S.Y. $y')],
                  onChanged: (v) => _update(() => schoolYear = v),
                ),
                if (!_showFilters)
                  for (final chip in activeChips) ...[
                    const SizedBox(width: 6),
                    chip,
                  ],
                if (hasFilters) ...[
                  const SizedBox(width: 4),
                  TextButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                    label: const Text('Clear'),
                  ),
                ],
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _showFilters
                ? _filterPanel(
                    levels: levels,
                    gradeOptions: gradeOptions,
                    programOptions: programOptions,
                    sectionOptions: sectionOptions,
                  )
                : const SizedBox(width: double.infinity),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    '${filteredStudents.length} student${filteredStudents.length == 1 ? '' : 's'}'
                    '${_seasonScope ? ' in this season\'s audience' : ''}',
                    style: TextStyle(
                        color: C.muted, fontWeight: FontWeight.w600))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: C.tint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.key_outlined, size: 16, color: C.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        'Students sign in with a season password. Find each '
                        'student\'s password in the season\'s Voters list.',
                        style: TextStyle(color: C.ink, fontSize: 12.5)),
                  ),
                ],
              ),
            ),
          ),
        ];

        final empty = Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            state.students.isEmpty
                ? 'No students yet. Add one or import from Excel.'
                : 'No students match these filters.',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.muted),
          ),
        );
        Widget card(Student s) => StudentCard(
              student: s,
              onToggleActive: () => _setActive(s, !s.isActive),
              onDelete: s.canDelete ? () => _delete(s) : null,
              onEdit:
                  _isSuper ? () => showStudentForm(context, existing: s) : null,
            );

        Widget pagination() => Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      filteredStudents.isEmpty
                          ? 'No students to show'
                          : 'Showing ${(page - 1) * _studentPageSize + 1}–${(page * _studentPageSize).clamp(1, filteredStudents.length)} of ${filteredStudents.length}',
                      style: TextStyle(color: C.muted, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    tooltip: 'First page',
                    onPressed: page <= 1
                        ? null
                        : () => setState(() => _studentPage = 1),
                    icon: const Icon(Icons.first_page),
                  ),
                  IconButton(
                    tooltip: 'Previous page',
                    onPressed: page <= 1
                        ? null
                        : () => setState(() => _studentPage = page - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('$page / $pageCount',
                      style: TextStyle(color: C.muted, fontSize: 12)),
                  IconButton(
                    tooltip: 'Next page',
                    onPressed: page >= pageCount
                        ? null
                        : () => setState(() => _studentPage = page + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                  IconButton(
                    tooltip: 'Last page',
                    onPressed: page >= pageCount
                        ? null
                        : () => setState(() => _studentPage = pageCount),
                    icon: const Icon(Icons.last_page),
                  ),
                ],
              ),
            );

        // On short screens (a phone held sideways) the search and filters scroll away with
        // the list, so the students get the whole height instead of a thin strip.
        // Students stay in a single-column list at every window size.
        // Rows are built lazily, since a school can have thousands of students.
        return LayoutBuilder(builder: (context, box) {
          const columns = 1;
          final rows = (pageStudents.length + columns - 1) ~/ columns;
          Widget rowAt(int r) {
            final start = r * columns;
            final end = (start + columns).clamp(0, pageStudents.length);
            return ResponsiveGrid.row(
                [for (final s in pageStudents.sublist(start, end)) card(s)],
                columns);
          }

          final key = ValueKey('$status-$schoolYear-$_seasonScope-$activeLevel-'
              '${grades.join(',')}-${programs.join(',')}-${pickedSections.join(',')}-$columns');
          if (MediaQuery.sizeOf(context).height < 560) {
            return CustomScrollView(
              key: key,
              slivers: [
                SliverList.list(
                    children: [...header, const SizedBox(height: 10)]),
                if (filteredStudents.isEmpty)
                  SliverToBoxAdapter(child: empty)
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    sliver: SliverList.builder(
                        itemCount: rows, itemBuilder: (_, r) => rowAt(r)),
                  ),
                SliverToBoxAdapter(child: pagination()),
              ],
            );
          }

          return Column(
            children: [
              ...header,
              Expanded(
                child: filteredStudents.isEmpty
                    ? Center(child: empty)
                    : ListView.builder(
                        key: key,
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                        itemCount: rows,
                        itemBuilder: (_, r) => rowAt(r),
                      ),
              ),
              pagination(),
            ],
          );
        });
      },
    );
    if (!widget.standalone) return content;
    return Scaffold(
      appBar:
          AppBar(title: const Text('Students'), leading: const BackButton()),
      body: content,
    );
  }
}
