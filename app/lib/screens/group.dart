import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../drawings.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'cards.dart';
import 'chat.dart';
import 'feedback.dart';
import 'safety.dart';

class GroupScreen extends StatefulWidget {
  const GroupScreen({super.key, required this.openWeek});

  final VoidCallback openWeek;

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> with Acting {
  String? _selected;

  Future<void> _do(Future<void> Function() action) async {
    final state = AppScope.read(context);
    await act(action);
    // Also after a failure: the group may have changed meanwhile.
    await state.refresh();
  }

  Future<void> _answer(Group g, {required bool coming}) async {
    final l = L10n.of(context);
    final backend = AppScope.read(context).backend;
    await _do(() => backend.respond(g.id, coming: coming));
    if (!coming && errorCode == null && mounted) toast(context, l.declinedTitle);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    final groups = state.groups;
    if (groups == null) {
      return state.groupsFailed
          ? StateScreen(
              icon: Icons.error_outline_rounded,
              isError: true,
              title: l.groupErrorTitle,
              body: l.offline,
              actions: [AppButton(l.retry, onPressed: state.refresh)],
            )
          : const ScreenFrame(children: [LoadingShapes([40, 330, 150])]);
    }

    final now = state.backend.now();
    bool recent(Group g) => now.difference(g.endsAt.instant) < const Duration(days: 7);
    final active = [
      // Oldest first: feedback on the last meetup, then what comes next.
      for (final g in groups.reversed)
        if (g.status == GroupStatus.completed
            ? g.holdsSeat && !g.gaveFeedback && recent(g)
            : g.status != GroupStatus.cancelled &&
                (g.holdsSeat || g.mySeat == SeatStatus.invited || g.mySeat == SeatStatus.standby))
          g,
    ];
    if (active.isEmpty) return _withoutGroup(state, l, groups, now);

    final g = active.where((g) => g.id == _selected).firstOrNull ?? active.first;
    final switcher = [
      if (active.length > 1)
        ChoiceChips(
          options: [for (final a in active) a.id],
          label: (id) => l.dayTitleAmong(
            active.firstWhere((a) => a.id == id).startsAt, [for (final a in active) a.startsAt]),
          chosen: {g.id},
          onTap: (id) => setState(() => _selected = id),
        ),
    ];
    if (g.status == GroupStatus.completed) return _askFeedback(l, g, switcher);
    if (g.mySeat == SeatStatus.standby) return _standby(l, g, switcher);
    if (g.mySeat == SeatStatus.invited) return _invitation(state, l, g, switcher);
    return _seated(state, l, g, switcher, now);
  }

  Widget _withoutGroup(AppState state, L10n l, List<Group> groups, DateTime now) {
    final week = state.week ?? [];
    final waiting = [for (final s in week) if (s.status == ChoiceStatus.open) l.day(s.startsAt)];
    final last = groups.where((g) => g.startsAt.instant.isAfter(now)).firstOrNull;
    final (scene, title, body, action) = switch (last) {
      _ when waiting.isNotEmpty => (Scene.waiting, l.notedTitle, l.notedBody(l.names(waiting)), null),
      Group(status: GroupStatus.cancelled) =>
        (Scene.alone, l.cancelledTitle(l.day(last.startsAt)), l.cancelledBody, l.seeWeek),
      Group(mySeat: SeatStatus.expired) => (Scene.left, l.expiredTitle, l.expiredBody, l.seeWeek),
      Group() => (Scene.left, l.declinedTitle, l.declinedBody, l.seeWeek),
      _ when week.any((s) => s.status == ChoiceStatus.unmatched) =>
        (Scene.alone, l.noGroupTitle, l.noGroupBody, l.seeWeek),
      _ => (Scene.empty, l.notYetTitle, l.notYetBody, l.pickMyTimes),
    };
    return StateScreen(
      scene: scene,
      mySeat: scene == Scene.waiting ? NameCard(name: l.you, university: state.me!.university, mine: true) : null,
      title: title,
      body: body,
      onRefresh: state.refresh,
      actions: [
        if (action != null) AppButton(action, onPressed: widget.openWeek),
        // Someone may leave a group because of what happened in it.
        if (last != null && waiting.isEmpty)
          AppButton(l.reportProblem,
              kind: ButtonKind.text, onPressed: () => open(context, ReportScreen(group: last))),
      ],
    );
  }

  Widget _askFeedback(L10n l, Group g, List<Widget> switcher) => StateScreen(
        scene: Scene.full,
        top: switcher,
        title: l.howWasIt,
        body: l.howWasItBody,
        actions: [
          AppButton(l.answerNow, onPressed: () => open(context, FeedbackFlow(group: g))),
          AppButton(l.reportProblem,
              kind: ButtonKind.text, onPressed: () => open(context, ReportScreen(group: g))),
        ],
      );

  Widget _standby(L10n l, Group g, List<Widget> switcher) => StateScreen(
        scene: Scene.full,
        top: switcher,
        title: l.standbyTitle,
        body: l.standbyBody(l.day(g.startsAt)),
        actions: [
          ?errorLine,
          AppButton(l.leaveStandby,
              kind: ButtonKind.secondary, busy: busy, onPressed: () => _answer(g, coming: false)),
        ],
      );

  String _when(L10n l, Group g) =>
      '${l.dayTitle(g.startsAt)}, ${l.timeRange(l.time(g.startsAt), l.time(g.endsAt))}';

  Widget _invitation(AppState state, L10n l, Group g, List<Widget> switcher) {
    final deadline = g.respondBy == null ? '' : ' ${l.deadline(g.respondBy!)}.';
    return _TableScreen(
      title: g.returning ? l.againTitle : l.tableTitle(l.day(g.startsAt)),
      top: switcher,
      group: g,
      me: state.me!,
      onRefresh: state.refresh,
      facts: [
        InfoRow(icon: Icons.schedule_rounded, title: _when(l, g), body: '${l.inLanguage(g.language)}.$deadline'),
        InfoRow(icon: Icons.location_on_outlined, title: l.area(g), body: l.addressLater),
        if (g.mutual.isNotEmpty) Text(l.againMutual(l.names(g.mutual)), style: AppText.support),
      ],
      actions: [
        ?errorLine,
        AppButton(l.coming, busy: busy, onPressed: () => _answer(g, coming: true)),
        AppButton(g.returning ? l.notThisTime : l.notComing,
            kind: ButtonKind.text, onPressed: busy ? null : () => _answer(g, coming: false)),
      ],
    );
  }

  Widget _seated(AppState state, L10n l, Group g, List<Widget> switcher, DateTime now) {
    final place = g.place;
    final askAgain = !g.reconfirmed && !now.isBefore(g.reconfirmFrom.instant);
    final today = !now.isBefore(g.startsAt.instant.subtract(const Duration(hours: 6)));
    final tomorrow = !today && !now.isBefore(g.reconfirmFrom.instant);
    final chatOpen = g.status == GroupStatus.confirmed;
    final facts = [
      InfoRow(
        icon: today ? Icons.schedule_rounded : Icons.check_rounded,
        title: today ? l.time(g.startsAt) : _when(l, g),
        body: l.inLanguage(g.language)),
      if (place != null)
        InfoRow(
          icon: Icons.location_on_outlined, title: place.name, body: '${place.address}. ${l.landmark(place)}'),
    ];
    final cannot = AppButton(l.notComingAnymore,
        kind: ButtonKind.text, onPressed: busy ? null : () => _answer(g, coming: false));
    void openChat([String draft = '']) => open(context, ChatScreen(group: g, draft: draft));
    void openCards() => open(context, const CardsScreen());

    if (today) {
      final started = !now.isBefore(g.startsAt.instant.subtract(const Duration(minutes: 30)));
      return ScreenFrame(
        gap: 14,
        align: MainAxisAlignment.end,
        behind: const _TodayTable(),
        trailing: PillButton(l.safety,
            icon: Icons.shield_outlined, onPressed: () => open(context, ReportScreen(group: g))),
        onRefresh: state.refresh,
        actions: [
          ?errorLine,
          AppButton(l.openCards, onPressed: openCards),
          if (now.isBefore(g.startsAt.instant)) cannot,
        ],
        children: [
          ...switcher,
          ScreenTitle(started ? l.nowTitle : l.todayTitle, size: 44),
          SurfaceCard(child: Column(spacing: 16, children: facts)),
          CardGrid(
            columns: chatOpen && place != null ? 3 : 2,
            children: [
              if (place != null)
                _ActionTile(icon: Icons.location_on_outlined, label: l.directions, onTap: () => _directions(place)),
              if (chatOpen) ...[
                _ActionTile(icon: Icons.chat_bubble_outline_rounded, label: l.chat, onTap: openChat),
                _ActionTile(
                  icon: Icons.schedule_rounded,
                  label: l.runningLate,
                  onTap: () => openChat(l.runningLateMessage)),
              ],
            ],
          ),
        ],
      );
    }
    if (tomorrow) {
      return ScreenFrame(
        gap: 16,
        onRefresh: state.refresh,
        actions: [
          ?errorLine,
          if (askAgain)
            AppButton(l.stillComing, busy: busy, onPressed: () => _do(() => state.backend.reconfirm(g.id)))
          else if (chatOpen)
            AppButton(l.openChat, onPressed: openChat),
          cannot,
        ],
        children: [
          ...switcher,
          ScreenTitle(l.tomorrowTitle, size: 48),
          SurfaceCard(child: Column(spacing: 16, children: facts)),
          PaperCard(title: l.iceTitle, question: l.card1, onTap: openCards),
          if (askAgain) Text(l.reconfirmBody(l.time(g.reconfirmBy))),
          if (!chatOpen)
            SupportText(l.chatOpensAtFour)
          else if (askAgain)
            AppButton(l.openChat, kind: ButtonKind.secondary, onPressed: openChat),
        ],
      );
    }
    return _TableScreen(
      title: l.seeYou(l.day(g.startsAt), state.me!.firstName),
      top: switcher,
      group: g,
      me: state.me!,
      onRefresh: state.refresh,
      facts: [...facts, if (!chatOpen) SupportText(l.chatOpensAtFour, small: true)],
      actions: [?errorLine, if (chatOpen) AppButton(l.openChat, onPressed: openChat), cannot],
    );
  }

  void _directions(Place place) {
    final query = Uri.encodeQueryComponent('${place.name}, ${place.address}');
    launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=$query'),
        mode: LaunchMode.externalApplication);
  }
}

/// The group around its table, with the facts and the answer on a sheet below.
/// A small phone or large text puts everything in one list instead.
class _TableScreen extends StatelessWidget {
  const _TableScreen({
    required this.title,
    required this.top,
    required this.group,
    required this.me,
    required this.facts,
    required this.actions,
    required this.onRefresh,
  });

  final String title;
  final List<Widget> top;
  final Group group;
  final Me me;
  final List<Widget> facts;
  final List<Widget> actions;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final screen = MediaQuery.sizeOf(context);
    final details = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: facts);
    if (screen.height < 720 || MediaQuery.textScalerOf(context).scale(10) > 12) {
      return ScreenFrame(
        gap: 24,
        onRefresh: onRefresh,
        actions: actions,
        children: [
          ...top,
          ScreenTitle(title, size: 36),
          GroupTable(group: group, me: me, size: min(320, screen.width - 50)),
          SurfaceCard(child: details),
        ],
      );
    }
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: onRefresh,
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Center(
                child: SizedBox(
                  height: box.maxHeight,
                  width: min(520, box.maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 14,
                          children: [...top, ScreenTitle(title, size: title.length > 20 ? 34 : 40)],
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          // Chairs reach a little past the square of the table.
                          builder: (context, free) => GroupTable(
                            group: group, me: me, size: min(382, min(free.maxWidth - 8, free.maxHeight * 0.93))),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                        decoration: BoxDecoration(
                          color: c.surface,
                          border: Border.all(color: c.divider),
                          borderRadius: const BorderRadius.all(AppRadius.sheet)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [details, const SizedBox(height: 16), ...actions],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The near edge of the table, as when you arrive.
class _TodayTable extends StatelessWidget {
  const _TodayTable();

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    if (screen.height < 720 || MediaQuery.textScalerOf(context).scale(10) > 12) return const SizedBox();
    return Stack(
      children: [
        Positioned(
          top: min(-170, screen.height - 1034),
          left: (screen.width - 400) / 2,
          child: TableArt(
            size: 400,
            taken: const [120, 180, 240],
            things: [
              Placed(Thing.cup, 150, 110, scale: 1.2, turn: 30),
              Placed(Thing.tea, 200, 112, scale: 1.2, turn: 90),
              Placed(Thing.cup, 238, 96, scale: 1.1, turn: 150),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: c.surface,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.card, side: BorderSide(color: c.divider)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 98),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Icon(icon, size: 26, color: c.icon),
                  Text(label, style: AppText.supportStrong.copyWith(height: 1.2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
