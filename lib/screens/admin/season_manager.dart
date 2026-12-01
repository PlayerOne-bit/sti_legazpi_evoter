import 'package:flutter/material.dart';
import '../../widgets/responsive_grid.dart';
import '../../widgets/anim.dart';
import '../../data/mock.dart';
import '../../theme.dart';
import '../../widgets/admin/election_card.dart';
import '../../widgets/admin/election_form.dart';
import 'candidate_manager.dart';
import 'season_voters_screen.dart';
import 'party_lists_screen.dart';
import 'winner_screen.dart';

class SeasonManagerPage extends StatelessWidget {
  const SeasonManagerPage({super.key});

  Future<void> _delete(BuildContext context, Election e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${e.club} ${e.schoolYear}?'),
        content: const Text(
            'This season has not started, so nothing is lost except its schedule, positions, and candidates.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete season')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final err = await state.deleteElection(e.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(err ?? 'Season deleted.')));
  }

  Future<void> _candidates(BuildContext context, Election e) async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SeasonCandidatesScreen(election: e)));
    await state.refreshAdmin();
  }

  Future<void> _voters(BuildContext context, Election e) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SeasonVotersScreen(
            electionId: e.id, club: e.club, schoolYear: e.schoolYear)));
    await state.refreshAdmin();
  }

  void _parties(BuildContext context, Election e) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PartyListsScreen(
              electionId: e.id, club: e.club, schoolYear: e.schoolYear)));

  void _close(BuildContext context, Election e) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => WinnerScreen(election: e)));

  Widget _heading(String t) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final open = state.elections
            .where((e) => e.status == ElectionStatus.open)
            .toList();
        final ended = state.pendingTally;
        final upcoming = state.elections
            .where((e) => e.status == ElectionStatus.upcoming)
            .toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate));
        final list = StaggerListView(
          // Bottom room for the floating button, so it never covers the last card.
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
          children: [
            if (open.isNotEmpty) _heading('Open now'),
            if (open.isNotEmpty)
              ResponsiveGrid(children: [
                for (final e in open)
                  ElectionCard(
                    election: e,
                    onCandidates: () => _candidates(context, e),
                    onVoters: () => _voters(context, e),
                    onParties: () => _parties(context, e),
                    onClose: () => _close(context, e),
                  ),
              ]),
            if (ended.isNotEmpty) _heading('Voting ended, tally pending'),
            if (ended.isNotEmpty)
              ResponsiveGrid(children: [
                for (final e in ended)
                  ElectionCard(
                    election: e,
                    onCandidates: () => _candidates(context, e),
                    onVoters: () => _voters(context, e),
                    onParties: () => _parties(context, e),
                    onClose: () => _close(context, e),
                  ),
              ]),
            if (upcoming.isNotEmpty) _heading('Upcoming'),
            if (upcoming.isNotEmpty)
              ResponsiveGrid(children: [
                for (final e in upcoming)
                  ElectionCard(
                    election: e,
                    onCandidates: () => _candidates(context, e),
                    onVoters: () => _voters(context, e),
                    onParties: () => _parties(context, e),
                    onEdit: () => showElectionForm(context, existing: e),
                    onDelete: () => _delete(context, e),
                  ),
              ]),
            if (open.isEmpty && ended.isEmpty && upcoming.isEmpty)
              Padding(
                padding: EdgeInsets.all(28),
                child: Center(
                  child: Text(
                      'No seasons yet. Tap Create voting season to schedule a vote.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C.muted)),
                ),
              ),
          ],
        );
        return Stack(
          children: [
            Positioned.fill(child: list),
            Positioned(
              right: 20,
              bottom: 20,
              child: SafeArea(
                child: FloatingActionButton.extended(
                  heroTag: 'create-season',
                  onPressed: () => showElectionForm(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create voting season'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
