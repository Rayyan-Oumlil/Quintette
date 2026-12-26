import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../drawings.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../notifications.dart';
import '../theme.dart';
import '../widgets.dart';
import 'settings.dart';

class WeekScreen extends StatefulWidget {
  const WeekScreen({super.key, required this.openGroup});

  final VoidCallback openGroup;

  @override
  State<WeekScreen> createState() => _WeekScreenState();
}

class _WeekScreenState extends State<WeekScreen> with Acting {
  /// Null until the person changes something; the saved choice shows meanwhile.
  Set<String>? _slots;
  Set<String>? _activities;
  bool _editing = false;

  Future<void> _save(Set<String> slots, Set<String> activities) async {
    final state = AppScope.read(context);
    if (await act(() => state.backend.saveChoices(slots, activities))) {
      await state.refresh();
      if (mounted) {
        setState(() {
          _slots = null;
          _activities = null;
          _editing = false;
        });
      }
    } else {
      // The slot may have closed in the meantime.
      await state.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    final me = state.me!;
    final week = state.week;

    if (me.suspended) {
      return StateScreen(icon: Icons.pause_circle_outline_rounded, title: l.suspendedTitle, body: l.suspendedBody);
    }
    if (!me.city.open) return _CityWaiting(city: me.city, onRefresh: state.refresh);
    if (week == null) {
      return state.weekFailed
          ? StateScreen(
              icon: Icons.error_outline_rounded,
              isError: true,
              title: l.weekErrorTitle,
              body: l.weekErrorBody,
              actions: [AppButton(l.retry, onPressed: state.refresh)],
            )
          : const ScreenFrame(children: [LoadingShapes([40, 176, 176, 98])]);
    }
    if (me.onBreak) {
      return StateScreen(
        scene: Scene.alone,
        title: l.pausedTitle,
        body: l.pausedNow,
        actions: [
          ?errorLine,
          AppButton(l.comeBack, busy: busy, onPressed: () => act(() async {
                await state.backend.setBreak(false);
                await state.refresh();
              })),
        ],
      );
    }
    if (week.isEmpty) {
      return StateScreen(
        scene: Scene.empty, onRefresh: state.refresh, title: l.weekEmptyTitle, body: l.weekEmptyBody);
    }

    final saved = {for (final s in week) if (s.open && s.status == ChoiceStatus.open) s.id};
    final waiting = [for (final s in week) if (s.status == ChoiceStatus.open) s];
    if (waiting.isNotEmpty && !_editing) {
      return StateScreen(
        scene: Scene.waiting,
        mySeat: NameCard(name: l.you, university: me.university, mine: true),
        title: l.notedTitle,
        body: l.notedBody(l.names([for (final s in waiting) l.day(s.startsAt)])),
        onRefresh: state.refresh,
        actions: [
          if (Notifications.supported) const NotificationsOffer(),
          if (saved.isNotEmpty)
            AppButton(l.changeChoice, kind: ButtonKind.text, onPressed: () => setState(() => _editing = true)),
        ],
      );
    }

    final slots = _slots ?? saved;
    final activities =
        _activities ?? {for (final s in week) if (s.status == ChoiceStatus.open) ...s.activities};
    final chosen = [for (final s in week) if (slots.contains(s.id)) s];
    final anyOpen = week.any((s) => s.open);
    final paused = me.pausedUntil;
    return ScreenFrame(
      gap: 14,
      onRefresh: state.refresh,
      actions: [
        ?errorLine,
        if (anyOpen)
          AppButton(
            chosen.isNotEmpty ? l.saveSpot : (saved.isEmpty ? l.pickTime : l.save),
            busy: busy,
            onPressed: paused != null || (chosen.isEmpty && saved.isEmpty) || (chosen.isNotEmpty && activities.isEmpty)
                ? null
                : () => _save(slots, activities),
          ),
      ],
      children: [
        ScreenTitle(l.weekTitle, size: 38),
        if (paused != null) Notice(title: l.pausedTitle, body: l.pausedUntil(l.date(paused.toLocal()))),
        for (final (i, slot) in week.indexed)
          SlotCard(
            slot: slot,
            title: l.dayTitleAmong(slot.startsAt, [for (final s in week) s.startsAt]),
            things: _tables[i % _tables.length],
            chosen: slots.contains(slot.id),
            onTap: slot.status == ChoiceStatus.matched || slot.status == ChoiceStatus.standby
                ? widget.openGroup
                : slot.open
                    ? () => setState(() => _slots =
                        slots.contains(slot.id) ? slots.difference({slot.id}) : {...slots, slot.id})
                    : null,
          ),
        if (anyOpen) ...[
          Text(l.activityTitle, style: AppText.bodyStrong),
          CardGrid(
            columns: 4,
            gap: 8,
            children: [
              for (final (code, thing, label) in [
                ('coffee', Thing.cup, l.coffee),
                ('board_games', Thing.games, l.games),
                ('study_food', Thing.food, l.food),
                ('walk', Thing.walk, l.walk),
              ])
                PictureTile(
                  thing: thing,
                  label: label,
                  chosen: activities.contains(code),
                  onTap: () => setState(() => _activities =
                      activities.contains(code) ? activities.difference({code}) : {...activities, code}),
                ),
            ],
          ),
        ] else
          SupportText(l.weekEmptyBody),
      ],
    );
  }
}

const _tables = [
  [
    Placed.at(Thing.cup, Offset(200, 100), scale: 1.3, turn: 200),
    Placed.at(Thing.tea, Offset(117.7, 247.5), scale: 1.3, turn: 20),
    Placed.at(Thing.cup, Offset(245, 277.9), scale: 1.3, turn: 20),
    Placed.at(Thing.cards, Offset(200, 200), scale: 1.3, turn: 12),
  ],
  [
    Placed.at(Thing.cookies, Offset(130.7, 160), scale: 1.4),
    Placed.at(Thing.tea, Offset(184.4, 288.6), scale: 1.3, turn: 60),
    Placed.at(Thing.cup, Offset(260.6, 165), scale: 1.3, turn: 60),
  ],
];

/// A time to meet, as a view of its table: evening light after 5 pm, daylight
/// before. A closed one is lower and has no picture.
class SlotCard extends StatelessWidget {
  const SlotCard({
    super.key,
    required this.slot,
    required this.title,
    required this.things,
    required this.chosen,
    required this.onTap,
  });

  final Slot slot;
  final String title;
  final List<Placed> things;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = L10n.of(context);
    final lit = chosen || slot.status == ChoiceStatus.matched;
    final status = switch (slot.status) {
      ChoiceStatus.matched => l.slotMatched,
      ChoiceStatus.standby => l.slotStandby,
      ChoiceStatus.unmatched => l.slotUnmatched,
      _ when slot.open => l.closesAt(l.day(slot.closesAt), l.time(slot.closesAt)),
      _ => l.slotClosed,
    };
    final evening = slot.startsAt.local.hour >= 17;
    final (fill, ink, soft) = evening
        ? const (Color(0xFF10272B), Color(0xFFF2F5F1), Color(0xFFD5DEDB))
        : const (Color(0xFFCDE6E2), Color(0xFF14262B), Color(0xFF36494C));
    final closed = onTap == null;
    final mark = closed
        ? Icon(Icons.lock_outline_rounded, size: 26, color: soft)
        : CheckMark(on: lit, color: soft, fill: AppColors.mine, ink: const Color(0xFF1C1410));
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Large text shrinks rather than cut the day in two.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(title,
              style: AppText.display.copyWith(fontSize: closed ? 28 : 34, height: 1, color: ink))),
        const SizedBox(height: 7),
        Text(l.timeRange(l.time(slot.startsAt), l.time(slot.endsAt)),
            style: AppText.supportStrong.copyWith(fontSize: 16, color: ink)),
        Text(status, style: AppText.support.copyWith(color: soft)),
      ],
    );
    return MergeSemantics(
      child: Semantics(
        button: !closed,
        enabled: !closed,
        selected: lit,
        // The ring stands a little off the card, so it also shows on a light one.
        child: Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(32)),
            border: Border.all(color: lit ? c.action : Colors.transparent, width: 3)),
          padding: const EdgeInsets.all(2),
          child: Material(
            color: fill,
            borderRadius: AppRadius.picture,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Stack(
                children: [
                  if (!closed) ...[
                    Positioned(
                      right: -112, top: -52, child: TableArt(size: 276, things: things, day: !evening)),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            stops: const [0.5, 0.8], colors: [fill, fill.withValues(alpha: 0)])),
                      ),
                    ),
                  ],
                  Container(
                    constraints: BoxConstraints(minHeight: closed ? 114 : 172),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                    child: closed
                        ? Row(spacing: 12, children: [Expanded(child: words), mark])
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            spacing: 10,
                            children: [mark, FractionallySizedBox(widthFactor: 0.68, child: words)],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The honest waitlist of a city where groups have not started.
class _CityWaiting extends StatelessWidget {
  const _CityWaiting({required this.city, required this.onRefresh});

  final City city;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ScreenFrame(
      onRefresh: onRefresh,
      children: [
        ScreenTitle(l.cityTitle(city.name)),
        SupportText(l.cityBody(city.needed)),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              ChairGrid(taken: city.waiting, total: city.needed),
              MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 10,
                  children: [
                    Text('${city.waiting}', style: AppText.display.copyWith(fontSize: 52, height: 0.95)),
                    Expanded(child: Text(l.cityCount(city.waiting, city.needed), style: AppText.bodyStrong)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Notice(title: l.cityNextTitle, body: l.cityNextBody),
        AppButton(l.changeCity, kind: ButtonKind.secondary, onPressed: () => open(context, const CityScreen())),
      ],
    );
  }
}
