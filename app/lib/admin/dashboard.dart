import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'backend.dart';
import 'parts.dart';
import 'place_dialog.dart';
import 'report_dialog.dart';

class Dashboard extends StatefulWidget {
  const Dashboard(
      {super.key, required this.backend, required this.now, required this.onSignOut, required this.onAccessLost});

  final AdminBackend backend;
  final DateTime Function() now;
  final VoidCallback onSignOut, onAccessLost;

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> with Acting {
  Overview? _overview;
  String? _loadError;
  late final Timer _timer;

  /// The place picked for a group, when it is not the suggested one.
  final _places = <String, String>{};

  @override
  void initState() {
    super.initState();
    _load();
    // A report can arrive while the page stays open.
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => _load());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final overview = await widget.backend.overview();
      if (mounted) {
        setState(() {
          _overview = overview;
          _loadError = null;
        });
      }
    } on BackendException catch (e) {
      if (!mounted) return;
      if (e.code == 'not_admin') return widget.onAccessLost();
      setState(() => _loadError = explain(L10n.of(context), e.code));
    }
  }

  /// Also reloads after a failure, which often means that the page was out of date.
  Future<void> _do(Future<void> Function() run) async {
    await act(run);
    if (mounted) await _load();
  }

  Future<void> _refuse(ProposedGroup group, String name) async {
    final sure = await confirm(
      context,
      title: 'Refuser le $name?',
      body: 'Ces personnes n’auront pas de groupe à ce moment, et passeront en priorité la prochaine fois.',
      yes: 'Refuser le groupe',
    );
    if (sure && mounted) await _do(() => widget.backend.refuseGroup(group.id));
  }

  Future<void> _openReport(String id) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ReportDialog(backend: widget.backend, id: id, now: widget.now),
    );
    if (mounted) await _load();
  }

  Future<void> _openPlace(AdminPlace? place) async {
    await showDialog<void>(
      context: context,
      builder: (_) => PlaceDialog(backend: widget.backend, cities: _overview!.cities, place: place),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final overview = _overview;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 1000;
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(vertical: 32, horizontal: wide ? 48 : 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 32,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        ScreenTitle(
                            overview == null ? 'Page de l’équipe' : 'Semaine du ${l.date(overview.week)}', size: 32),
                        Wrap(spacing: 10, children: [
                          SmallButton('Actualiser', quiet: true, onPressed: busy ? null : _load),
                          SmallButton('Me déconnecter', quiet: true, onPressed: widget.onSignOut),
                        ]),
                      ],
                    ),
                    if (error != null) ErrorLine(error!),
                    if (overview == null)
                      if (_loadError == null)
                        const LoadingShapes([100, 240, 200])
                      else
                        ..._failed(_loadError!)
                    else ...[
                      if (_loadError != null)
                        ErrorLine('$_loadError Ce que tu vois peut dater. Regarde aussi la boîte courriel de sécurité.'),
                      if (overview.unsentEmails > 0)
                        SupportText(
                          'Courriels en attente: ${overview.unsentEmails}. Ils partent d’habitude en une minute. '
                          'Si ce nombre reste là, l’envoi ne marche plus et personne n’est averti.'),
                      _totals(overview.totals, wide),
                      _groups(l, overview),
                      if (overview.messages.isNotEmpty) _messages(overview.messages),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 40,
                          children: [
                            Expanded(child: _reports(l, overview.reports)),
                            Expanded(child: _placeList(l, overview)),
                          ],
                        )
                      else ...[_reports(l, overview.reports), _placeList(l, overview)],
                      if (overview.requests.isNotEmpty) _requests(overview.requests),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _failed(String why) => [
        ErrorLine(why),
        const EmptyLine(title: 'Les groupes n’ont pas chargé', body: 'Rien n’a été approuvé.'),
        const EmptyLine(
          title: 'Les signalements n’ont pas chargé',
          body: 'Il peut y en avoir d’urgents. Regarde aussi la boîte courriel de sécurité.'),
        Align(alignment: Alignment.centerLeft, child: SmallButton('Réessayer', onPressed: _load)),
      ];

  Widget _totals(Map<String, int> totals, bool wide) => CardGrid(
        columns: wide ? 4 : 2,
        gap: 16,
        children: [
          for (final (key, label) in const [
            ('picked', 'personnes inscrites'),
            ('proposed', 'places proposées'),
            ('confirmed', 'places confirmées'),
            ('came_last_week', 'personnes venues la semaine passée'),
          ])
            MergeSemantics(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: context.colors.surface, borderRadius: AppRadius.row),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${totals[key]}', style: AppText.display.copyWith(fontSize: 36, letterSpacing: -1)),
                    SupportText(label, small: true),
                  ],
                ),
              ),
            ),
        ],
      );

  Widget _groups(L10n l, Overview overview) {
    final secondary = AppText.caption.copyWith(color: context.colors.textSecondary, fontWeight: FontWeight.w500);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Groupes à approuver', note: '${overview.groups.length} en attente'),
        if (overview.groups.isEmpty)
          const EmptyLine(
            title: 'Aucun groupe à approuver', body: 'Les prochains groupes arrivent après la fermeture des choix.')
        else
          AdminTable(
            columns: const [('Groupe', 4), ('Moment', 2), ('Lieu', 3), ('Langue', 1), ('Places', 1), ('Décision', 3)],
            rows: [
              for (final (i, g) in overview.groups.indexed)
                () {
                  final name = 'groupe ${i + 1}';
                  final places = [for (final p in overview.places) if (p.usable && p.cityId == g.cityId) p];
                  final picked = _places[g.id] ?? g.placeId;
                  final place = places.any((p) => p.id == picked) ? picked : null;
                  return [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text('Groupe ${i + 1}', style: AppText.supportStrong),
                        Text(g.people.join(', '), style: secondary),
                        if (g.returning) Text('Ces personnes veulent se revoir', style: secondary),
                        if (g.openReports > 0)
                          Text('Un signalement ouvert vise quelqu’un de ce groupe',
                              style: secondary.copyWith(color: context.colors.error)),
                      ],
                    ),
                    Text('${l.dayAndTime(g.startsAt)}\n${overview.cities[g.cityId]}'),
                    if (places.isEmpty)
                      Text('Aucun lieu visité', style: TextStyle(color: context.colors.error))
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            label: 'Lieu du $name',
                            child: DropdownButton<String>(
                              value: place,
                              hint: const Text('Choisir un lieu'),
                              isExpanded: true,
                              itemHeight: null,
                              dropdownColor: context.colors.surface,
                              style: AppText.support.copyWith(color: context.colors.text, fontFamily: 'Inter'),
                              onChanged: (id) => setState(() => _places[g.id] = id!),
                              items: [for (final p in places) DropdownMenuItem(value: p.id, child: Text(p.name))],
                            ),
                          ),
                          Text(l.choice(g.activity), style: secondary),
                        ],
                      ),
                    Text(l.language(g.language)),
                    Text('${g.people.length} sur 6'),
                    Wrap(spacing: 10, runSpacing: 8, children: [
                      SmallButton(
                        'Approuver',
                        about: name,
                        onPressed: busy || place == null
                            ? null
                            : () => _do(() => widget.backend.approveGroup(g.id, place)),
                      ),
                      SmallButton('Refuser', quiet: true, about: name, onPressed: busy ? null : () => _refuse(g, name)),
                    ]),
                  ];
                }(),
            ],
          ),
      ],
    );
  }

  Widget _messages(List<HiddenMessage> messages) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle('Messages masqués', note: '${messages.length} à lire'),
          AdminTable(
            columns: const [('Message', 6), ('Décision', 4)],
            rows: [
              for (final m in messages)
                [
                  Text(m.body),
                  Wrap(spacing: 10, runSpacing: 8, children: [
                    SmallButton('Laisser masqué',
                        onPressed: busy ? null : () => _do(() => widget.backend.reviewMessage(m.id, show: false))),
                    SmallButton('Montrer',
                        quiet: true,
                        onPressed: busy ? null : () => _do(() => widget.backend.reviewMessage(m.id, show: true))),
                  ]),
                ],
            ],
          ),
        ],
      );

  Widget _reports(L10n l, List<OpenReport> reports) {
    final c = context.colors;
    final now = widget.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Signalements ouverts', note: reports.length < 2 ? null : 'Le plus urgent en premier'),
        if (reports.isEmpty)
          const EmptyLine(title: 'Aucun signalement ouvert', body: 'Tout a reçu une réponse.')
        else
          AdminTable(
            columns: const [('Urgence', 3), ('Raison', 4), ('Reçu', 4), ('Action', 3)],
            rows: [
              for (final r in reports)
                [
                  Text(
                    switch (r.urgency) { Urgency.high => 'Haute', Urgency.medium => 'Moyenne', Urgency.low => 'Basse' },
                    style: AppText.supportStrong.copyWith(
                        color: switch (r.urgency) {
                      Urgency.high => c.error,
                      Urgency.medium => c.accentText,
                      Urgency.low => c.textSecondary,
                    }),
                  ),
                  Text(l.reason(r.reason)),
                  Text(
                    r.answered
                        ? '${ago(l, r.createdAt, now)}, répondu'
                        : r.lateAt(now)
                            ? '${ago(l, r.createdAt, now)}, en retard'
                            : ago(l, r.createdAt, now),
                    style: r.lateAt(now) ? TextStyle(color: c.error, fontWeight: FontWeight.w600) : null,
                  ),
                  SmallButton('Ouvrir', quiet: true, about: l.reason(r.reason), onPressed: () => _openReport(r.id)),
                ],
            ],
          ),
      ],
    );
  }

  Widget _placeList(L10n l, Overview overview) {
    final c = context.colors;
    final now = widget.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Lieux', action: SmallButton('Ajouter un lieu', quiet: true, onPressed: () => _openPlace(null))),
        if (overview.places.isEmpty)
          const EmptyLine(title: 'Aucun lieu', body: 'Ajoute un lieu public avant d’ouvrir un moment.')
        else
          AdminTable(
            columns: const [('Lieu', 4), ('Dernière visite', 3), ('État', 3), ('Action', 3)],
            rows: [
              for (final p in overview.places)
                [
                  Text(p.name, style: AppText.supportStrong),
                  Text(p.checkedAt == null ? 'Jamais' : l.date(p.checkedAt!.toLocal())),
                  !p.active
                      ? Text('Retiré', style: TextStyle(color: c.textSecondary))
                      : Text(
                          p.checkedAt == null ? 'À visiter' : (p.staleAt(now) ? 'À revérifier' : 'À jour'),
                          style: AppText.supportStrong.copyWith(color: p.staleAt(now) ? c.accentText : c.icon)),
                  SmallButton('Modifier', quiet: true, about: p.name, onPressed: () => _openPlace(p)),
                ],
            ],
          ),
      ],
    );
  }

  Widget _requests(List<SignupRequest> requests) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Demandes d’inscription'),
          AdminTable(
            columns: const [('Courriel', 3), ('Université', 3), ('Problème', 3), ('Action', 3)],
            rows: [
              for (final r in requests)
                [
                  Copyable(r.email),
                  Text(r.university),
                  Text(r.kind == 'no_email_yet' ? 'Pas encore de courriel étudiant' : 'Courriel non reconnu'),
                  SmallButton('Répondu, effacer',
                      quiet: true,
                      about: r.email,
                      onPressed: busy ? null : () => _do(() => widget.backend.closeRequest(r.id))),
                ],
            ],
          ),
        ],
      );
}
