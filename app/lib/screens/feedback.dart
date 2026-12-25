import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'safety.dart';

/// Who came, who to see again, and whether to meet again.
class FeedbackFlow extends StatefulWidget {
  const FeedbackFlow({super.key, required this.group});

  final Group group;

  @override
  State<FeedbackFlow> createState() => _FeedbackFlowState();
}

class _FeedbackFlowState extends State<FeedbackFlow> with Acting {
  final _draft = FeedbackDraft();
  final _note = TextEditingController();
  int _step = 0;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final state = AppScope.read(context);
    _draft.note = _note.text;
    // Someone marked absent after being chosen is no longer a "see again".
    _draft.seeAgain.retainAll(_draft.came);
    if (await act(() => state.backend.saveFeedback(widget.group.id, _draft)) && mounted) {
      setState(() => _step = 3);
      await state.refresh();
    }
  }

  Widget _people(List<Member> people, Set<String> chosen, {required List<Member> all}) => CardGrid(
        columns: 2,
        gap: 14,
        children: [
          for (final m in people)
            _PersonCard(
              member: m,
              index: all.indexOf(m),
              chosen: chosen.contains(m.id),
              onTap: () => setState(() => chosen.contains(m.id) ? chosen.remove(m.id) : chosen.add(m.id)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final g = widget.group;
    final me = AppScope.of(context).me?.id;
    final others = [for (final m in g.members) if (m.id != me) m];
    final came = [for (final m in others) if (_draft.came.contains(m.id)) m];
    void next() => setState(() => _step++);
    return PopScope(
      canPop: _step == 0 || _step == 3,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step--);
      },
      child: switch (_step) {
        0 => ScreenFrame(
            key: const ValueKey(0),
            back: true,
            step: (1, 3, l.countOf(1, 3)),
            // An empty answer marks everyone absent, so it has to be meant.
            actions: [AppButton(_draft.came.isEmpty ? l.nobodyCame : l.continueLabel, onPressed: next)],
            children: [
              ScreenTitle(l.whoCame(l.day(g.startsAt))),
              _people(others, _draft.came, all: others),
            ],
          ),
        1 => ScreenFrame(
            key: const ValueKey(1),
            back: true,
            step: (2, 3, l.countOf(2, 3)),
            actions: [
              AppButton(_draft.seeAgain.intersection(_draft.came).isEmpty ? l.nobodyThisTime : l.continueLabel,
                  onPressed: next),
            ],
            children: [
              ScreenTitle(l.whoAgain, size: 38),
              SupportText(l.whoAgainBody),
              _people(came, _draft.seeAgain, all: others),
            ],
          ),
        2 => ScreenFrame(
            key: const ValueKey(2),
            back: true,
            step: (3, 3, l.countOf(3, 3)),
            actions: [?errorLine, AppButton(l.send, busy: busy, onPressed: _send)],
            children: [
              ScreenTitle(l.sameGroup, size: 38),
              RadioCard(
                title: l.yesSameTime,
                body: l.nextSame(l.localeName == 'fr' ? l.dayTitle(g.startsAt) : l.day(g.startsAt), l.time(g.startsAt)),
                chosen: _draft.again,
                onTap: () => setState(() => _draft.again = true),
              ),
              RadioCard(
                title: l.notThisTime,
                body: l.nobodyKnows,
                chosen: !_draft.again,
                onTap: () => setState(() => _draft.again = false),
              ),
              LabeledField(label: l.noteLabel, controller: _note, lines: 3, maxLength: 1000),
            ],
          ),
        _ => StateScreen(
            key: const ValueKey(3),
            scene: Scene.full,
            title: l.feedbackSent,
            body: _draft.again ? l.feedbackDoneBody : l.nobodyKnows,
            actions: [
              AppButton(l.done, onPressed: () => Navigator.pop(context)),
              AppButton(l.reportProblem,
                  kind: ButtonKind.text, onPressed: () => open(context, ReportScreen(group: g))),
            ],
          ),
      },
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.member, required this.index, required this.chosen, required this.onTap});

  final Member member;
  final int index;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Picked(
      chosen: chosen,
      onTap: onTap,
      radius: AppRadius.picture,
      fill: chosen ? c.chosenPaper : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 176),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 12,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Avatar(name: member.firstName, index: index, size: 56), CheckMark(on: chosen)],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(member.firstName,
                      style: AppText.title.copyWith(color: chosen ? AppColors.ink : c.text))),
                Text(member.university,
                    style: AppText.support.copyWith(color: chosen ? AppColors.inkSoft : c.textSecondary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
