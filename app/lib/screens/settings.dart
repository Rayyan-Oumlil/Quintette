import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../notifications.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat.dart';
import 'profile.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    final me = state.me!;
    return ScreenFrame(
      gap: 14,
      children: [
        Row(
          spacing: 16,
          children: [
            // Orange, as the person's own seat.
            Avatar(name: me.firstName, index: 1, size: 68),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [ScreenTitle(me.firstName, size: 34), SupportText(me.university)],
              ),
            ),
          ],
        ),
        RowsCard(
          children: [
            LinkRow(l.settingsProfile,
                icon: Icons.person_outline_rounded, onTap: () => open(context, ProfileFlow(me: me))),
            LinkRow(l.pastMeetups,
                icon: Icons.history_rounded, onTap: () => open(context, const PastMeetupsScreen())),
            if (!me.onBreak)
              LinkRow(l.takeBreak, icon: Icons.pause_rounded, onTap: () => open(context, const BreakScreen())),
          ],
        ),
        RowsCard(
          children: [
            LinkRow(l.city,
                icon: Icons.place_outlined, value: me.city.name, onTap: () => open(context, const CityScreen())),
            LinkRow(l.appLanguage,
                icon: Icons.language_rounded,
                value: l.localeName == 'fr' ? 'Français' : 'English',
                onTap: () => open(context, const LanguageScreen())),
            LinkRow(l.emailReminders,
                icon: Icons.mail_outline_rounded,
                value: me.emailReminders ? l.emailRemindersOn : l.emailRemindersOff,
                onTap: () => open(context, const RemindersScreen())),
            if (Notifications.supported)
              ListenableBuilder(
                listenable: state.notifications,
                builder: (context, _) => LinkRow(l.notifications,
                    icon: Icons.notifications_none_rounded,
                    value: state.notifications.on ? l.notificationsOn : l.notificationsOff,
                    onTap: () => open(context, const NotificationsScreen())),
              ),
            LinkRow(l.appearance,
                icon: Icons.dark_mode_outlined,
                value: state.themeMode == ThemeMode.light ? l.light : l.dark,
                onTap: () => open(context, const AppearanceScreen())),
          ],
        ),
        RowsCard(
          children: [
            LinkRow(l.blockedPeople, icon: Icons.block_rounded, onTap: () => open(context, const BlockedScreen())),
            LinkRow(l.myReports, icon: Icons.flag_outlined, onTap: () => open(context, const ReportsScreen())),
            LinkRow(l.privacy, icon: Icons.lock_outline_rounded, onTap: () => open(context, const DataScreen())),
            LinkRow(l.signOut, icon: Icons.logout_rounded, onTap: state.signOut),
            LinkRow(l.deleteAccount,
                icon: Icons.delete_outline_rounded,
                danger: true,
                onTap: () => open(context, const DeleteAccountScreen())),
          ],
        ),
      ],
    );
  }
}

class CityScreen extends StatefulWidget {
  const CityScreen({super.key});

  @override
  State<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends State<CityScreen> with Acting {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _choose(String id) async {
    final state = AppScope.read(context);
    if (id != state.me!.city.id) {
      if (!await act(() => state.backend.setCity(id))) {
        // The chosen city can be far down the list, away from an error at the top.
        if (mounted) toast(context, L10n.of(context).error(errorCode!));
        return;
      }
      await state.refresh();
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final current = AppScope.of(context).me!.city.id;
    final search = withoutAccents(_search.text.trim());
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.city),
        SupportText(l.cityHelp),
        LabeledField(label: l.citySearch, controller: _search, onChanged: (_) => setState(() {})),
        _Loaded<CityChoice>(
          load: (backend) => backend.getCities(),
          builder: (context, cities, _) {
            final found = [for (final c in cities) if (withoutAccents(c.name).contains(search)) c];
            return [
              if (found.isEmpty) Text(l.cityNotFound),
              for (final c in found)
                RadioCard(
                  title: c.name,
                  body: c.open ? l.cityOpen : l.cityWaitlist,
                  chosen: c.id == current,
                  onTap: () => _choose(c.id)),
            ];
          },
        ),
      ],
    );
  }
}

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.appLanguage),
        RadioCard(
          title: 'Français', body: 'Tout en français.',
          chosen: l.localeName == 'fr', onTap: () => state.setLocale('fr')),
        RadioCard(
          title: 'English', body: 'Everything in English.',
          chosen: l.localeName == 'en', onTap: () => state.setLocale('en')),
      ],
    );
  }
}

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> with Acting {
  Future<void> _set(bool on) => act(() async {
        final state = AppScope.read(context);
        await state.backend.setEmailReminders(on);
        await state.refresh();
      });

  @override
  Widget build(BuildContext context) {
    final on = AppScope.of(context).me!.emailReminders;
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.emailReminders),
        RadioCard(title: l.emailRemindersOn, body: l.emailRemindersOnBody, chosen: on, onTap: () => _set(true)),
        RadioCard(title: l.emailRemindersOff, body: l.emailRemindersOffBody, chosen: !on, onTap: () => _set(false)),
        ?errorLine,
        SupportText(l.emailRemindersAlways, small: true),
      ],
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with Acting {
  @override
  Widget build(BuildContext context) {
    final n = AppScope.of(context).notifications;
    final l = L10n.of(context);
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => ScreenFrame(
        back: true,
        actions: [
          ?errorLine,
          // Once refused, only the phone's own settings can allow them.
          if (n.wanted && n.permission == Permission.refused)
            AppButton(l.openPhoneSettings, onPressed: n.openPhoneSettings),
        ],
        children: [
          ScreenTitle(l.notifications),
          RadioCard(
            title: l.notificationsOn, body: l.notificationsOnBody, chosen: n.on, onTap: () => act(n.turnOn)),
          RadioCard(
            title: l.notificationsOff, body: l.notificationsOffBody, chosen: !n.on, onTap: () => act(n.turnOff)),
          if (n.on)
            CheckRow(
              label: l.notificationsMessages,
              value: n.messages,
              onChanged: (value) => act(() => n.setMessages(value))),
          if (n.wanted && n.permission == Permission.refused)
            Notice(title: l.notificationsRefused, body: l.notificationsRefusedBody),
          SupportText(l.notificationsPrivate, small: true),
        ],
      ),
    );
  }
}

/// Proposes notifications once the person waits for a group. Shows nothing after
/// they answered, or where there are none.
class NotificationsOffer extends StatefulWidget {
  const NotificationsOffer({super.key});

  @override
  State<NotificationsOffer> createState() => _NotificationsOfferState();
}

class _NotificationsOfferState extends State<NotificationsOffer> with Acting {
  @override
  Widget build(BuildContext context) {
    final n = AppScope.of(context).notifications;
    return ListenableBuilder(
      listenable: n,
      // Settings shows whether it worked, and the app tries again when it opens.
      builder: (context, _) => n.canOffer
          ? AppButton(L10n.of(context).notifyMe, busy: busy, onPressed: () => act(n.turnOn))
          : const SizedBox.shrink(),
    );
  }
}

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.appearance),
        RadioCard(
          title: l.dark, body: l.darkBody,
          chosen: state.themeMode == ThemeMode.dark, onTap: () => state.setTheme(ThemeMode.dark)),
        RadioCard(
          title: l.light, body: l.lightBody,
          chosen: state.themeMode == ThemeMode.light, onTap: () => state.setTheme(ThemeMode.light)),
      ],
    );
  }
}

class PastMeetupsScreen extends StatefulWidget {
  const PastMeetupsScreen({super.key});

  @override
  State<PastMeetupsScreen> createState() => _PastMeetupsScreenState();
}

class _PastMeetupsScreenState extends State<PastMeetupsScreen> with Acting {
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    final past = [
      for (final g in state.groups ?? <Group>[]) if (g.status == GroupStatus.completed && g.holdsSeat) g,
    ];
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.pastMeetups),
        ?errorLine,
        if (past.isEmpty) SupportText(l.noPast),
        for (final g in past)
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    for (final (i, m) in g.members.where((m) => m.id != state.me!.id).indexed)
                      Avatar(name: m.firstName, index: i, size: 40),
                  ],
                ),
                Text(l.dayAndDate(g.startsAt), style: AppText.title),
                SupportText([for (final m in g.members) if (m.id != state.me!.id) m.firstName].join(', '), small: true),
                // The chat and this entry both go away 30 days after the meetup.
                AppButton(l.openChat,
                    kind: ButtonKind.secondary, onPressed: () => open(context, ChatScreen(group: g))),
                if (g.contested) SupportText(l.contested, small: true),
                if (g.mySeat == SeatStatus.noShow) ...[
                  Text(l.markedAbsent),
                  AppButton(l.contest, kind: ButtonKind.secondary, busy: busy, onPressed: () => act(() async {
                        await state.backend.contestNoShow(g.id);
                        await state.refresh();
                      })),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class BreakScreen extends StatefulWidget {
  const BreakScreen({super.key});

  @override
  State<BreakScreen> createState() => _BreakScreenState();
}

class _BreakScreenState extends State<BreakScreen> with Acting {
  Future<void> _start() async {
    final state = AppScope.read(context);
    if (!await act(() => state.backend.setBreak(true))) return;
    await state.refresh();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return StateScreen(
      scene: Scene.alone,
      title: l.breakTitle,
      body: l.breakBody,
      back: true,
      actions: [
        ?errorLine,
        AppButton(l.takeBreak, busy: busy, onPressed: _start),
        AppButton(l.cancel, kind: ButtonKind.text, onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// Loads a list when it opens, with the loading, error and retry states.
class _Loaded<T> extends StatefulWidget {
  const _Loaded({super.key, required this.load, required this.builder});

  final Future<List<T>> Function(Backend backend) load;
  final List<Widget> Function(BuildContext context, List<T> items, VoidCallback reload) builder;

  @override
  State<_Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T> extends State<_Loaded<T>> {
  Future<List<T>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= widget.load(AppScope.read(context).backend);
  }

  void _reload() => setState(() {
        _future = widget.load(AppScope.read(context).backend);
      });

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return FutureBuilder(
      future: _future,
      builder: (context, snapshot) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: switch (snapshot) {
          AsyncSnapshot(connectionState: != ConnectionState.done) => const [LoadingShapes([84, 84])],
          AsyncSnapshot(:final error?) => [
              ErrorLine(l.error(error is BackendException ? error.code : 'unknown')),
              AppButton(l.retry, kind: ButtonKind.secondary, onPressed: _reload),
            ],
          _ => widget.builder(context, snapshot.data!, _reload),
        },
      ),
    );
  }
}

class BlockedScreen extends StatefulWidget {
  const BlockedScreen({super.key});

  @override
  State<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends State<BlockedScreen> with Acting {
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.blockedPeople, size: 38),
        SupportText(l.blockedBody),
        ?errorLine,
        _Loaded<Person>(
          load: (backend) => backend.getBlocked(),
          builder: (context, people, reload) => [
            if (people.isEmpty) Text(l.noBlocked),
            for (final (i, p) in people.indexed)
              SurfaceCard(
                // The button goes below a long name or large text.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 14,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 14,
                      children: [
                        Avatar(name: p.firstName, index: i),
                        Flexible(child: Text(p.firstName, style: AppText.bodyStrong)),
                      ],
                    ),
                    AppButton(l.unblock, kind: ButtonKind.secondary, onPressed: () async {
                      final backend = AppScope.read(context).backend;
                      if (await act(() => backend.unblock(p.id))) reload();
                    }),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.myReports),
        _Loaded<Report>(
          load: (backend) => backend.getReports(),
          builder: (context, reports, reload) => [
            if (reports.isEmpty) Text(l.noReports),
            for (final r in reports)
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(l.reason(r.reason), style: AppText.bodyStrong),
                    Text(
                      switch (r.status) {
                        ReportStatus.received => l.reportReceived,
                        ReportStatus.reading => l.reportReading,
                        ReportStatus.closed => l.reportClosed,
                      },
                      style: AppText.support.copyWith(color: context.colors.accentText),
                    ),
                    SupportText(r.reply.isEmpty ? l.reportWaiting : r.reply, small: true),
                    if (r.status != ReportStatus.closed)
                      AppButton(l.addInfo,
                          kind: ButtonKind.secondary, onPressed: () => open(context, AddToReportScreen(report: r))),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class AddToReportScreen extends StatefulWidget {
  const AddToReportScreen({super.key, required this.report});

  final Report report;

  @override
  State<AddToReportScreen> createState() => _AddToReportScreenState();
}

class _AddToReportScreenState extends State<AddToReportScreen> with Acting {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l = L10n.of(context);
    final backend = AppScope.read(context).backend;
    if (await act(() => backend.addToReport(widget.report.id, _text.text)) && mounted) {
      toast(context, l.helpSentTitle);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      actions: [
        ?errorLine,
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) =>
              AppButton(l.send, busy: busy, onPressed: _text.text.trim().isEmpty ? null : _send),
        ),
      ],
      children: [
        ScreenTitle(l.addInfo),
        LabeledField(label: l.reason(widget.report.reason), controller: _text, lines: 6, maxLength: 1000),
      ],
    );
  }
}

class DataScreen extends StatefulWidget {
  const DataScreen({super.key});

  @override
  State<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends State<DataScreen> with Acting {
  Future<void> _copy() async {
    final l = L10n.of(context);
    final backend = AppScope.read(context).backend;
    final ok = await act(() async => Clipboard.setData(ClipboardData(text: await backend.exportMyData())));
    if (ok && mounted) toast(context, l.dataCopied);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      children: [
        ScreenTitle(l.dataTitle),
        Text(l.dataBody),
        ?errorLine,
        AppButton(l.copyData, kind: ButtonKind.secondary, busy: busy, onPressed: _copy),
        const PrivacyLink(),
      ],
    );
  }
}

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> with Acting {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      actions: [
        ?errorLine,
        AppButton(l.deleteAccount,
            kind: ButtonKind.danger,
            busy: busy,
            onPressed: _understood ? () => act(AppScope.read(context).deleteAccount) : null),
        AppButton(l.keepAccount, kind: ButtonKind.text, onPressed: () => Navigator.pop(context)),
      ],
      children: [
        ScreenTitle(l.deleteTitle),
        Text(l.deleteBody),
        SupportText(l.deleteReports),
        if (AppScope.of(context).me?.suspended ?? false) SupportText(l.deleteSuspended),
        const PrivacyLink(),
        CheckRow(
          label: l.deleteConfirm, value: _understood, onChanged: (on) => setState(() => _understood = on)),
      ],
    );
  }
}
