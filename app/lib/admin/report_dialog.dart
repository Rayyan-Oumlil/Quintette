import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'backend.dart';
import 'parts.dart';

/// « Il y a 3 h », « Hier », « 12 juillet ».
String ago(L10n l, DateTime at, DateTime now) {
  final minutes = now.difference(at).inMinutes;
  if (minutes < 60) return 'Il y a ${minutes < 1 ? 1 : minutes}\u00A0min';
  if (minutes < 24 * 60) return 'Il y a ${minutes ~/ 60}\u00A0h';
  if (minutes < 48 * 60) return 'Hier';
  return l.date(at.toLocal());
}

const _actions = {
  'opened': 'Ouvert',
  'replied': 'Réponse envoyée',
  'closed': 'Réponse envoyée et fermé',
  'suspended': 'Personne suspendue',
  'suspension_lifted': 'Suspension levée',
};

class ReportDialog extends StatefulWidget {
  const ReportDialog({super.key, required this.backend, required this.id, required this.now});

  final AdminBackend backend;
  final String id;
  final DateTime Function() now;

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> with Acting {
  final _reply = TextEditingController();
  ReportDetail? _report;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _load() => act(() async {
        final report = await widget.backend.report(widget.id);
        if (mounted && _report == null) _reply.text = report.reply;
        _report = report;
      });

  Future<void> _send({required bool close}) async {
    if (_reply.text.trim().isEmpty) {
      return setState(() => errorCode = 'reply_needed');
    }
    if (await act(() => widget.backend.reply(widget.id, _reply.text, close: close)) && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _suspend(bool on) async {
    if (on) {
      final sure = await confirm(
        context,
        title: 'Suspendre cette personne?',
        body: 'Elle quitte tout de suite ses groupes à venir et leurs discussions. Un groupe devenu trop petit est annulé. '
            'Tu peux lever la suspension plus tard, mais pas lui rendre sa place.',
        yes: 'Suspendre',
      );
      if (!sure || !mounted) return;
    }
    if (await act(() => widget.backend.setSuspended(widget.id, on)) && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final c = context.colors;
    final r = _report;
    final close = SmallButton('Fermer la fenêtre', quiet: true, onPressed: () => Navigator.pop(context));
    if (r == null) {
      return AdminDialog(
        title: 'Signalement',
        actions: [if (error != null) SmallButton('Réessayer', onPressed: _load), close],
        children: [if (error != null) ErrorLine(error!) else const LinearProgressIndicator()],
      );
    }
    Widget part(String label, String text) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(label, style: AppText.caption.copyWith(color: c.textSecondary)),
            Copyable(text, style: AppText.support),
          ],
        );
    return AdminDialog(
      title: l.reason(r.reason),
      actions: [
        SmallButton('Répondre et fermer', onPressed: busy ? null : () => _send(close: true)),
        SmallButton('Répondre, garder ouvert', quiet: true, onPressed: busy ? null : () => _send(close: false)),
        if (r.about != null)
          r.suspended
              ? SmallButton('Lever la suspension', quiet: true, onPressed: busy ? null : () => _suspend(false))
              : SmallButton('Suspendre ${r.about}', danger: true, onPressed: busy ? null : () => _suspend(true)),
        close,
      ],
      children: [
        part('De', r.from ?? 'Une personne qui a supprimé son compte'),
        part(
          'À propos de',
          switch ((r.about, r.otherReports)) {
            (null, _) => 'Personne en particulier, ou un compte supprimé',
            (final name?, 0) => name,
            (final name?, 1) => '$name, visé dans 1 autre signalement',
            (final name?, final n) => '$name, visé dans $n autres signalements',
          },
        ),
        part('Ce qui s’est passé', r.details.isEmpty ? 'Rien d’écrit' : r.details),
        if (r.message != null) part('Message signalé', r.message!),
        if (r.log.isNotEmpty)
          part('Déjà fait', [for (final (action, at) in r.log) '${_actions[action]}, ${ago(l, at, widget.now()).toLowerCase()}'].join('\n')),
        LabeledField(
          label: 'Ta réponse',
          controller: _reply,
          lines: 4,
          maxLength: 2000,
          help: r.fromLocale == 'en'
              ? 'Cette personne utilise l’app en anglais. Une nouvelle réponse remplace la précédente.'
              : 'La personne la lira dans l’app. Une nouvelle réponse remplace la précédente.',
          error: error,
        ),
      ],
    );
  }
}
