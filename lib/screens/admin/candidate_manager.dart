import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/responsive_grid.dart';
import '../../widgets/anim.dart';
import '../../widgets/brand_app_bar.dart';
import '../../data/api.dart';
import '../../data/candidate_images.dart';
import '../../data/mock.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/client/candidate_card.dart';
import '../../widgets/admin/form_dialog.dart';
import '../../widgets/admin/party_widgets.dart';
import '../../theme.dart';
import '../../widgets/skeleton_loader.dart';

class SeasonCandidatesScreen extends StatefulWidget {
  final Election election;
  const SeasonCandidatesScreen({super.key, required this.election});

  @override
  State<SeasonCandidatesScreen> createState() => _SeasonCandidatesScreenState();
}

class _SeasonCandidatesScreenState extends State<SeasonCandidatesScreen> {
  static const _positionTypesKey = 'admin_saved_position_types_v1';
  int? _busyId;
  bool _loading = true;
  Timer? _candidateRefresh;
  final Set<String> _createdPartyNames = {};
  final Set<int> _collapsedPositions = {};

  @override
  void initState() {
    super.initState();
    _reload();
    _candidateRefresh = Timer.periodic(const Duration(seconds: 10), (_) async {
      await state.loadAdminCandidates(widget.election.id);
      await state.loadPartyLists(notify: false);
    });
  }

  @override
  void dispose() {
    _candidateRefresh?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    await state.loadAdminCandidates(widget.election.id);
    if (mounted) setState(() => _loading = false);
  }

  Election get _election {
    for (final e in state.elections) {
      if (e.id == widget.election.id) return e;
    }
    return widget.election;
  }

  List<Candidate> _candidatesFor(int positionId) =>
      state.adminCandidates.where((c) => c.positionId == positionId).toList();

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _addPartyList() async {
    final name = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add party list'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Party list name'),
            onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, name.text.trim()),
              child: const Text('Add party list')),
        ],
      ),
    );
    name.dispose();
    if (value == null || value.trim().isEmpty) return;
    try {
      await state.ensurePartyList(value);
      if (mounted) setState(() => _createdPartyNames.add(value.trim()));
      _snack('${value.trim()} is ready to use.');
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _photo(Candidate c, int electionId) async {
    setState(() => _busyId = c.id);
    final err = await CandidateImages.pickAndUpload(context, c.id);
    if (err == null) await state.loadAdminCandidates(electionId);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (err != null) _snack(err);
  }

  Future<void> _removePhoto(Candidate c, int electionId) async {
    setState(() => _busyId = c.id);
    final err = await CandidateImages.remove(c.id);
    if (err == null) await state.loadAdminCandidates(electionId);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (err != null) _snack(err);
  }

  Candidate? _partyHolder(int positionId, String party, {int? ignoreId}) {
    if (isIndependent(party)) return null;
    final key = party.trim().toLowerCase();
    for (final c in state.adminCandidates) {
      if (c.id != ignoreId &&
          c.positionId == positionId &&
          !isIndependent(c.partyList) &&
          c.partyList.trim().toLowerCase() == key) return c;
    }
    return null;
  }

  String _rankTitle(Position p) => '${p.displayOrder} - ${p.title}';

  Future<List<Map<String, dynamic>>> _readPositionTypes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_positionTypesKey);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw) as List;
      return [
        for (final item in decoded)
          if (item is Map)
            {
              'name': item['name']?.toString() ?? '',
              'positions': (item['positions'] as List? ?? const [])
                  .map((x) => x.toString())
                  .toList(),
            }
      ];
    } on Object {
      return [];
    }
  }

  Future<void> _savePositionType() async {
    final titles = [...state.adminPositions]
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    if (titles.isEmpty) {
      _snack('Add at least one position before saving a position type.');
      return;
    }
    final name = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save position type'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name this set'),
            onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, name.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    name.dispose();
    if (value == null || value.isEmpty) return;
    final templates = await _readPositionTypes();
    final preset = {
      'name': value,
      'positions': [for (final p in titles) p.title],
    };
    final index = templates.indexWhere(
        (x) => x['name'].toString().toLowerCase() == value.toLowerCase());
    if (index < 0) {
      templates.add(preset);
    } else {
      templates[index] = preset;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_positionTypesKey, jsonEncode(templates));
    _snack('Saved position type "$value" on this device.');
  }

  Future<void> _applyPositionType(
      int electionId, Map<String, dynamic> preset) async {
    final titles = (preset['positions'] as List).cast<String>();
    final existing =
        state.adminPositions.map((p) => p.title.trim().toLowerCase()).toSet();
    var rank = state.adminPositions.length;
    for (final title in titles) {
      final clean = title.trim();
      if (clean.isEmpty || existing.contains(clean.toLowerCase())) continue;
      final error = await state.addPosition(electionId, clean, ++rank);
      if (error != null) {
        _snack(error);
        return;
      }
      existing.add(clean.toLowerCase());
    }
    _snack('Loaded position type "${preset['name']}".');
  }

  Future<void> _managePositionTypes(int electionId) async {
    var templates = await _readPositionTypes();
    if (!mounted) return;
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Saved position types'),
          content: SizedBox(
            width: 480,
            child: templates.isEmpty
                ? Text('No saved sets yet.', style: TextStyle(color: C.muted))
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (var i = 0; i < templates.length; i++)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(templates[i]['name']),
                          subtitle: Text(
                              (templates[i]['positions'] as List).join(' · ')),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Load into this season',
                                icon: const Icon(Icons.download_outlined),
                                onPressed: () =>
                                    Navigator.pop(ctx, templates[i]),
                              ),
                              IconButton(
                                tooltip: 'Delete saved type',
                                icon:
                                    Icon(Icons.delete_outline, color: C.danger),
                                onPressed: () async {
                                  templates.removeAt(i);
                                  final prefs =
                                      await SharedPreferences.getInstance();
                                  await prefs.setString(
                                      _positionTypesKey, jsonEncode(templates));
                                  setS(() {});
                                },
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
            FilledButton.icon(
              onPressed: () async {
                await _savePositionType();
                templates = await _readPositionTypes();
                if (ctx.mounted) setS(() {});
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save current positions'),
            ),
          ],
        ),
      ),
    );
    if (selected != null) await _applyPositionType(electionId, selected);
  }

  Future<void> _positionDialog(int electionId, {Position? existing}) async {
    final titleCtl = TextEditingController(text: existing?.title ?? '');
    int maxSelections = (existing?.maxSelections ?? 2).clamp(2, 12).toInt();
    final maxCtl = TextEditingController(text: '$maxSelections');
    bool allowMultiple = existing?.allowMultipleVotes ?? false;
    final count = state.adminPositions.length;
    final maxRank = existing == null ? count + 1 : count;
    int rank = existing?.displayOrder ?? maxRank;
    String? error;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add position' : 'Edit position'),
          scrollable: true,
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: DropdownButtonFormField<int>(
                        initialValue: rank,
                        decoration: const InputDecoration(labelText: 'Rank'),
                        items: [
                          for (var i = 1; i <= maxRank; i++)
                            DropdownMenuItem(value: i, child: Text('$i')),
                        ],
                        onChanged: saving ? null : (v) => setS(() => rank = v!),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: titleCtl,
                        autofocus: true,
                        enabled: !saving,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                            labelText: 'Position title',
                            hintText: 'For example President'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Allow multiple selections'),
                  value: allowMultiple,
                  onChanged:
                      saving ? null : (v) => setS(() => allowMultiple = v),
                ),
                if (allowMultiple)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const Expanded(
                            child: Text('Maximum candidates to select')),
                        Text('$maxSelections',
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                      Slider(
                        value: maxSelections.toDouble(),
                        min: 2,
                        max: 12,
                        divisions: 10,
                        label: '$maxSelections',
                        onChanged: saving
                            ? null
                            : (value) => setS(() {
                                  maxSelections = value.round();
                                  maxCtl.text = '$maxSelections';
                                  error = null;
                                }),
                      ),
                      TextField(
                        controller: maxCtl,
                        enabled: !saving,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: InputDecoration(
                          labelText: 'Enter a limit from 2 to 12',
                          errorText: error?.startsWith('Maximum') == true
                              ? error
                              : null,
                        ),
                        onChanged: (value) => setS(() {
                          final parsed = int.tryParse(value);
                          if (parsed == null || parsed < 2 || parsed > 12) {
                            error = 'Maximum selections must be from 2 to 12.';
                          } else {
                            maxSelections = parsed;
                            error = null;
                          }
                        }),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                Text(
                    'Rank 1 is shown first on the ballot. Other positions move down to make room.',
                    style: TextStyle(color: C.muted, fontSize: 12)),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(error!, style: TextStyle(color: C.danger)),
                  ),
              ],
            ),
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
                      if (titleCtl.text.trim().isEmpty) {
                        setS(() => error = 'Enter a position title.');
                        return;
                      }
                      final parsedMax = int.tryParse(maxCtl.text);
                      if (allowMultiple &&
                          (parsedMax == null ||
                              parsedMax < 2 ||
                              parsedMax > 12)) {
                        setS(() =>
                            error = 'Maximum selections must be from 2 to 12.');
                        return;
                      }
                      setS(() {
                        saving = true;
                        error = null;
                      });
                      final err = existing == null
                          ? await state.addPosition(
                              electionId, titleCtl.text, rank,
                              allowMultipleVotes: allowMultiple,
                              maxSelections: maxSelections)
                          : await state.updatePosition(
                              electionId, existing.id, titleCtl.text, rank,
                              allowMultipleVotes: allowMultiple,
                              maxSelections: maxSelections);
                      if (!ctx.mounted) return;
                      if (err != null) {
                        setS(() {
                          saving = false;
                          error = err;
                        });
                        return;
                      }
                      Navigator.pop(ctx);
                    },
              child: Text(saving
                  ? 'Saving...'
                  : existing == null
                      ? 'Add position'
                      : 'Save'),
            ),
          ],
        ),
      ),
    );
    titleCtl.dispose();
    maxCtl.dispose();
  }

  Future<void> _deletePosition(int electionId, Position p) async {
    final n = _candidatesFor(p.id).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${_rankTitle(p)}?'),
        content: Text(n == 0
            ? 'The positions below it move up one rank.'
            : 'Its $n candidate${n == 1 ? '' : 's'} will be removed too. '
                'The positions below it move up one rank.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete position'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await state.deletePosition(electionId, p.id);
    _snack(err ?? '${p.title} was deleted.');
  }

  /// Adds a candidate, with an optional photo chosen before saving.
  /// On a window or a phone held sideways the photo sits to the left of the fields;
  /// on a phone held upright it sits above them.
  Future<void> _candidateForm(BuildContext context, int electionId,
      {required int positionId, String partyList = independent}) async {
    final search = TextEditingController();
    final motto = TextEditingController();
    final taken = {for (final c in state.adminCandidates) c.studentNum};

    Student? picked;
    List<Student> results = [];
    bool searching = false;
    String? error;
    bool saving = false;
    Timer? debounce;
    int ticket = 0;
    Uint8List? photo; // chosen in this form, uploaded on save
    bool pickingPhoto = false;
    String? notice;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void onSearch(String text) {
            debounce?.cancel();
            if (text.trim().isEmpty) {
              setS(() {
                results = [];
                searching = false;
              });
              return;
            }
            setS(() => searching = true);
            debounce = Timer(const Duration(milliseconds: 300), () async {
              final mine = ++ticket;
              try {
                final r = await state.searchStudents(text,
                    limit: 6, electionId: electionId);
                if (mine != ticket || !ctx.mounted) return;
                setS(() {
                  results = r;
                  searching = false;
                });
              } on ApiException catch (e) {
                if (mine != ticket || !ctx.mounted) return;
                setS(() {
                  results = [];
                  searching = false;
                  error = e.message;
                });
              }
            });
          }

          Future<void> choosePhoto() async {
            setS(() => pickingPhoto = true);
            final (bytes, err) = await CandidateImages.pickAndCrop(ctx);
            if (!ctx.mounted) return;
            setS(() {
              pickingPhoto = false;
              if (bytes != null) photo = bytes;
              if (err != null) error = err;
            });
          }

          final hasPhoto = photo != null;

          Widget photoPanel(bool wide) {
            final name = picked?.fullName ?? '';
            final color = picked == null ? C.surface2 : colorFor(picked!.id);
            final placeholder = Container(
              color: color,
              alignment: Alignment.center,
              child: name.isEmpty
                  ? Icon(Icons.add_a_photo_outlined, size: 40, color: C.muted)
                  : Text(personInitials(name),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 44,
                          fontWeight: FontWeight.w800)),
            );
            final Widget image = photo != null
                ? Image.memory(photo!, fit: BoxFit.cover)
                : placeholder;
            final side = wide ? 220.0 : 160.0;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message: hasPhoto ? 'Change photo' : 'Add photo',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: saving || pickingPhoto ? null : choosePhoto,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: side,
                        height: side,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            image,
                            if (pickingPhoto)
                              const ColoredBox(
                                color: Colors.black38,
                                child:
                                    Center(child: CircularProgressIndicator()),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: saving || pickingPhoto ? null : choosePhoto,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(hasPhoto ? 'Change photo' : 'Add photo'),
                    ),
                    if (hasPhoto)
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: C.danger),
                        onPressed: saving || pickingPhoto
                            ? null
                            : () => setS(() => photo = null),
                        icon: const Icon(Icons.hide_image_outlined, size: 18),
                        label: const Text('Remove'),
                      ),
                  ],
                ),
                Text('Optional. Cropped to a square, up to 2 MB.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C.muted, fontSize: 12)),
              ],
            );
          }

          Widget studentCard(String name, String subtitle, Color color,
                  {VoidCallback? onClear}) =>
              Container(
                padding: const EdgeInsets.all(10),
                decoration: cardBox(),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: color,
                      child: Text(personInitials(name),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text(subtitle,
                              style: TextStyle(color: C.muted, fontSize: 13)),
                        ],
                      ),
                    ),
                    if (onClear != null)
                      IconButton(
                        tooltip: 'Choose another student',
                        icon: const Icon(Icons.close),
                        onPressed: saving ? null : onClear,
                      ),
                  ],
                ),
              );

          final fields = <Widget>[
            if (picked != null)
              studentCard(
                picked!.fullName,
                '${picked!.studentNum}, ${state.gradeName(picked!.gradeLevelId)}',
                colorFor(picked!.id),
                onClear: () => setS(() {
                  picked = null;
                  search.clear();
                  results = [];
                }),
              )
            else ...[
              TextField(
                controller: search,
                enabled: !saving,
                autofocus: true,
                onChanged: onSearch,
                decoration: InputDecoration(
                  labelText: 'Search student',
                  helperText: 'Type a name or student number.',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : null,
                ),
              ),
              if (results.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  constraints: const BoxConstraints(maxHeight: 220),
                  decoration: cardBox(),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final s in results)
                        ListTile(
                          dense: true,
                          enabled: !taken.contains(s.studentNum),
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: colorFor(s.id),
                            child: Text(s.initials,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800)),
                          ),
                          title: Text(s.fullName),
                          subtitle: Text(
                              '${s.studentNum}, ${taken.contains(s.studentNum) ? 'Already a candidate' : state.gradeName(s.gradeLevelId)}'),
                          onTap: () => setS(() {
                            picked = s;
                            error = null;
                          }),
                        ),
                    ],
                  ),
                )
              else if (!searching && search.text.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('No matching students.',
                      style: TextStyle(color: C.muted)),
                ),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.how_to_vote_outlined, color: C.blue),
              title: Text(state.adminPositions
                  .firstWhere((p) => p.id == positionId,
                      orElse: () => Position(positionId, 'Position', 1))
                  .title),
              subtitle: Text('Position selected on the Candidates screen',
                  style: TextStyle(color: C.muted, fontSize: 12)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: motto,
              enabled: !saving,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Motto'),
            ),
          ];

          Future<void> save() async {
            if (picked == null) {
              setS(() => error = 'Search and choose a student.');
              return;
            }
            final holder = isIndependent(partyList)
                ? null
                : _partyHolder(positionId, partyList);
            if (holder != null) {
              setS(() => error =
                  '$partyList already has ${holder.name} for this position.');
              return;
            }
            setS(() {
              saving = true;
              error = null;
            });
            final err = await state.addCandidateFor(
              electionId: electionId,
              studentId: picked!.id,
              positionId: positionId,
              partyList: isIndependent(partyList) ? '' : partyList.trim(),
              motto: motto.text,
            );
            if (err != null) {
              if (!ctx.mounted) return;
              setS(() {
                saving = false;
                error = err;
              });
              return;
            }
            await state.loadAdminCandidates(electionId);
            // Upload the photo once the candidate exists.
            final id = state.adminCandidates
                .where((c) => c.studentNum == picked!.studentNum)
                .firstOrNull
                ?.id;
            String? photoErr;
            if (id != null && photo != null) {
              photoErr = await CandidateImages.uploadBytes(
                  '/api/admin/candidates/$id/image', photo!);
              await state.loadAdminCandidates(electionId);
            }
            if (photoErr != null) {
              notice =
                  'The candidate was saved, but the photo was not: $photoErr';
            }
            if (ctx.mounted) Navigator.pop(ctx);
          }

          return FormDialog(
            title: const Text('Add candidate'),
            wideWidth: 760,
            builder: (wide) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 220, child: photoPanel(true)),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: fields,
                        ),
                      ),
                    ],
                  )
                else ...[
                  photoPanel(false),
                  const SizedBox(height: 16),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: fields,
                  ),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(error!, style: TextStyle(color: C.danger)),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving || pickingPhoto ? null : save,
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save candidate'),
              ),
            ],
          );
        },
      ),
    );

    debounce?.cancel();
    search.dispose();
    motto.dispose();
    if (notice != null) _snack(notice!);
  }

  Future<void> _remove(Candidate c, int electionId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove candidate'),
        content:
            Text('Are you sure you want to remove ${c.name} from this season?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: C.danger),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final err = await state.removeCandidate(c.id, electionId);
    if (err != null) _snack(err);
  }

  Widget _header(Election e, bool editable) {
    final total = state.adminCandidates.length;
    final positions = state.adminPositions.length;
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
          Text(e.club,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
          Text('School year ${e.schoolYear}',
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 14),
          Row(
            children: [
              _HeaderStat(value: '$total', label: 'Candidates'),
              const SizedBox(width: 10),
              _HeaderStat(value: '$positions', label: 'Positions'),
              const SizedBox(width: 10),
              _HeaderStat(
                  value:
                      '${state.adminPositions.where((p) => _candidatesFor(p.id).isEmpty).length}',
                  label: 'Still empty'),
            ],
          ),
          if (!editable) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_outline, color: C.yellow, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Voting has started, so candidates are locked.',
                        style: TextStyle(color: Colors.white, fontSize: 13)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _positionSection(Position p, Election e, bool editable) {
    final list = _candidatesFor(p.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() {
                  if (!_collapsedPositions.add(p.id))
                    _collapsedPositions.remove(p.id);
                }),
                child: Row(children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: C.blue, borderRadius: BorderRadius.circular(9)),
                    child: Text('${p.displayOrder}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 10),
                  Text(p.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 5),
                  AnimatedRotation(
                    turns: _collapsedPositions.contains(p.id) ? 0 : 0.5,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.expand_more),
                  ),
                ]),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                    color: list.isEmpty ? C.warnBg : C.tint,
                    borderRadius: BorderRadius.circular(20)),
                child: Text(
                    list.isEmpty
                        ? 'Empty'
                        : '${list.length} candidate${list.length == 1 ? '' : 's'}',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: list.isEmpty ? C.warnFg : C.blue)),
              ),
              if (editable) ...[
                PopupMenuButton<String>(
                  tooltip: 'Position options',
                  onSelected: (v) => v == 'edit'
                      ? _positionDialog(e.id, existing: p)
                      : _deletePosition(e.id, p),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                            dense: true,
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Rename or change rank'))),
                    PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                            dense: true,
                            leading:
                                Icon(Icons.delete_outline, color: C.danger),
                            title: Text('Delete position',
                                style: TextStyle(color: C.danger)))),
                  ],
                ),
              ] else
                const SizedBox(width: 6),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOutCubic,
            child: _collapsedPositions.contains(p.id)
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 6),
                      for (final partyName in _partyNames(list))
                        _partySection(partyName, list, p, e, editable),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  List<String> _partyNames(List<Candidate> candidates) {
    final names = <String>{
      independent,
      ..._createdPartyNames,
      ...candidates
          .map((c) => partyLabel(c.partyList))
          .where((name) => !isIndependent(name)),
    };
    return names.toList()
      ..sort((a, b) {
        if (isIndependent(a)) return isIndependent(b) ? 0 : -1;
        if (isIndependent(b)) return 1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });
  }

  Widget _partySection(String name, List<Candidate> candidates, Position p,
      Election e, bool editable) {
    final party = state.partyLists
        .where((x) => x.name.trim().toLowerCase() == name.toLowerCase())
        .firstOrNull;
    final color = partyColor(party?.id, party?.color);
    final members = candidates
        .where((c) => isIndependent(name)
            ? isIndependent(c.partyList)
            : c.partyList.trim().toLowerCase() == name.toLowerCase())
        .toList();
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isIndependent(name) ? 0.08 : 0.30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PartyLogo(
                  name: name,
                  logoUrl: party?.logoUrl,
                  color: color,
                  radius: 23),
              const SizedBox(width: 10),
              Expanded(
                child: Text(name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              Text('${members.length}', style: TextStyle(color: C.muted)),
              if (editable && party != null)
                IconButton(
                  tooltip: 'Edit party list image and color',
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    await showPartyEditor(context, party.id);
                    await state.loadPartyLists();
                  },
                  icon: const Icon(Icons.palette_outlined),
                ),
            ],
          ),
          if (editable)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InkWell(
                onTap: () => _candidateForm(context, e.id,
                    positionId: p.id, partyList: name),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: C.tint.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.blue.withValues(alpha: 0.3)),
                  ),
                  child: Column(children: [
                    Icon(Icons.add_circle_outline, color: C.blue),
                    SizedBox(height: 3),
                    Text('Nominate',
                        style: TextStyle(
                            color: C.blue, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          if (members.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
              child: Text(
                  editable
                      ? 'No candidates in this party list yet.'
                      : 'No candidates.',
                  style: TextStyle(color: C.muted, fontSize: 12.5)),
            )
          else
            ResponsiveGrid(minItemWidth: 320, children: [
              for (final c in members) _candidateTile(c, e, editable)
            ]),
        ],
      ),
    );
  }

  Widget _candidateTile(Candidate c, Election e, bool editable) {
    return InkWell(
      onTap: () => showCandidateCard(context, c,
          position: state.adminPositions
              .where((position) => position.id == c.positionId)
              .firstOrNull
              ?.title),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8, right: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: C.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              alignment: Alignment.topRight,
              children: [
                SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: c.imageUrl == null
                        ? Container(
                            color: c.color,
                            alignment: Alignment.center,
                            child: Text(c.initials,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 42,
                                    fontWeight: FontWeight.w800)))
                        : Image.network(c.imageUrl!,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            errorBuilder: (_, __, ___) => Container(
                                color: c.color,
                                alignment: Alignment.center,
                                child: Text(c.initials,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 42,
                                        fontWeight: FontWeight.w800)))),
                  ),
                ),
                if (editable)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Material(
                      color: C.surface.withValues(alpha: 0.92),
                      shape: const CircleBorder(),
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Edit candidate image',
                        onPressed:
                            _busyId == null ? () => _photo(c, e.id) : null,
                        icon: _busyId == c.id
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.edit_outlined, size: 17),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(c.name,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            if (c.motto.trim().isNotEmpty)
              Text('“${c.motto}”',
                  style: TextStyle(
                      color: c.color,
                      fontSize: 12,
                      fontStyle: FontStyle.italic)),
            if (c.section.trim().isNotEmpty)
              Text(
                  [c.gradeLevel, 'Section ${c.section}']
                      .where((x) => x.trim().isNotEmpty)
                      .join(' · '),
                  style: TextStyle(color: C.muted, fontSize: 12)),
            if (editable)
              PopupMenuButton<String>(
                tooltip: 'Options',
                onSelected: (v) {
                  switch (v) {
                    case 'photo':
                      _photo(c, e.id);
                    case 'clear':
                      _removePhoto(c, e.id);
                    case 'remove':
                      _remove(c, e.id);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                      value: 'photo',
                      child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.photo_camera_outlined),
                          title: Text(c.imageUrl == null
                              ? 'Add photo'
                              : 'Change photo'))),
                  if (c.imageUrl != null)
                    const PopupMenuItem(
                        value: 'clear',
                        child: ListTile(
                            dense: true,
                            leading: Icon(Icons.hide_image_outlined),
                            title: Text('Remove photo'))),
                  PopupMenuItem(
                      value: 'remove',
                      child: ListTile(
                          dense: true,
                          leading: Icon(Icons.person_remove_outlined,
                              color: C.danger),
                          title: Text('Remove candidate',
                              style: TextStyle(color: C.danger)))),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final e = _election;
        final editable = e.status == ElectionStatus.upcoming;
        final ready = !_loading && state.adminCandElectionId == e.id;
        return Scaffold(
          appBar: BrandAppBar(
            title: const Text('Candidates',
                style: TextStyle(fontWeight: FontWeight.w800)),
            actions: [],
          ),
          body: CenteredBody(
            maxWidth: 1100,
            child: StaggerListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
              children: [
                _header(e, editable),
                const SizedBox(height: 18),
                if (!ready && state.adminCandidatesError != null)
                  Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(state.adminCandidatesError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: C.danger)),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry')),
                  ]))
                else if (!ready)
                  const SkeletonLoader(rows: 4, padding: EdgeInsets.zero)
                else ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Text('Positions',
                                style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w800)),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text('ranked as shown on the ballot',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: C.muted, fontSize: 12))),
                          ]),
                          if (editable) ...[
                            const SizedBox(height: 8),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              OutlinedButton.icon(
                                onPressed: () => _managePositionTypes(e.id),
                                icon: const Icon(
                                    Icons.library_add_check_outlined),
                                label: const Text('Position types'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () => _positionDialog(e.id),
                                icon: const Icon(Icons.add),
                                label: const Text('Add position'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _addPartyList,
                                icon: const Icon(Icons.groups_2_outlined),
                                label: const Text('Add party list'),
                              ),
                            ]),
                          ],
                        ]),
                  ),
                  if (state.adminPositions.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                          editable
                              ? 'No positions yet. Add a position to start organizing candidates.'
                              : 'This season has no positions.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: C.muted)),
                    ),
                  for (final p in state.adminPositions)
                    _positionSection(p, e, editable),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HeaderStat extends StatelessWidget {
  final String value;
  final String label;
  const _HeaderStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800)),
            Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
