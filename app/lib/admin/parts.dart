import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';

/// A failure in the words of this page.
String explain(L10n l, String code) => switch (code) {
      'not_admin' => 'Ta session a expiré. Reconnecte-toi.',
      'group_closed' => 'Ce groupe a déjà reçu une décision.',
      'group_too_small' => 'Ce groupe a perdu des personnes et compte moins de cinq places. Refuse-le.',
      'place_not_checked' => 'Ce lieu n’est pas utilisable, ou le groupe a déjà reçu une décision.',
      'report_closed' => 'Ce signalement est déjà fermé.',
      'no_report' => 'Ce signalement n’existe plus.',
      'no_person' => 'La personne visée n’a plus de compte.',
      'message_reviewed' => 'Ce message a déjà reçu une décision.',
      'reply_needed' => 'Écris d’abord une réponse. La personne la lira dans l’app.',
      'place_incomplete' => 'Il manque le nom, l’adresse, le secteur dans les deux langues ou une activité.',
      _ => l.error(code),
    };

extension ActingWords on Acting {
  String? get error => errorCode == null ? null : explain(L10n.of(context), errorCode!);
}

/// The app's button in the size of a table row.
class SmallButton extends StatelessWidget {
  const SmallButton(this.label, {super.key, required this.onPressed, this.quiet = false, this.danger = false, this.about});

  final String label;
  final VoidCallback? onPressed;
  final bool quiet, danger;

  /// What the button acts on, for screen readers.
  final String? about;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = TextButton.styleFrom(
      minimumSize: const Size(48, 44),
      visualDensity: VisualDensity.standard,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      textStyle: AppText.supportStrong.copyWith(fontFamily: 'Inter'),
      backgroundColor: quiet || danger ? Colors.transparent : c.action,
      foregroundColor: danger ? c.error : (quiet ? c.text : c.onAction),
      disabledBackgroundColor: quiet || danger ? Colors.transparent : c.selected,
      disabledForegroundColor: c.textSecondary,
      side: quiet || danger ? BorderSide(color: danger ? c.error : c.border, width: 1.5) : BorderSide.none,
    );
    return TextButton(
      onPressed: onPressed,
      style: style,
      child: Text(label, semanticsLabel: about == null ? null : '$label, $about'),
    );
  }
}

/// Text that can be selected. Unlike SelectableText on the web, screen readers read it.
class Copyable extends StatelessWidget {
  const Copyable(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SelectionArea(child: Text(text, style: style));
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.note, this.action});

  final String text;
  final String? note;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        // The same height with and without a button, so that columns line up.
        constraints: const BoxConstraints(minHeight: 44),
        margin: const EdgeInsets.only(bottom: 6),
        child: Row(
          spacing: 16,
          children: [
            Expanded(child: Semantics(header: true, child: Text(text, style: AppText.title))),
            if (note != null)
              Text(note!, style: AppText.support.copyWith(color: context.colors.textSecondary)),
            ?action,
          ],
        ),
      );
}

/// A title and a sentence where a table would be: nothing to do, or a failure.
class EmptyLine extends StatelessWidget {
  const EmptyLine({super.key, required this.title, required this.body});

  final String title, body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [Text(title, style: AppText.bodyStrong), SupportText(body, small: true)],
        ),
      );
}

/// Columns side by side on a computer, and one under the other on a phone.
class AdminTable extends StatelessWidget {
  const AdminTable({super.key, required this.columns, required this.rows});

  final List<(String, int)> columns;
  final List<List<Widget>> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = AppText.support.copyWith(color: c.textSecondary, fontSize: 14, fontWeight: FontWeight.w500);
    final line = BoxDecoration(border: Border(bottom: BorderSide(color: c.divider)));
    return DefaultTextStyle.merge(
      style: AppText.support,
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in rows)
                Container(
                  decoration: line,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      for (final (i, cell) in row.indexed)
                        if (columns[i].$1.isEmpty)
                          cell
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 110, child: Text(columns[i].$1, style: label)),
                              Expanded(child: cell),
                            ],
                          ),
                    ],
                  ),
                ),
            ],
          );
        }
        Widget lineOf(List<Widget> cells, double padding) => Container(
              decoration: line,
              padding: EdgeInsets.symmetric(vertical: padding),
              child: Row(
                children: [
                  for (final (i, cell) in cells.indexed)
                    Expanded(
                      flex: columns[i].$2,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Align(alignment: Alignment.centerLeft, child: cell),
                      ),
                    ),
                ],
              ),
            );
        return Column(
          children: [
            lineOf([for (final (name, _) in columns) Text(name, style: label)], 10),
            for (final row in rows) lineOf(row, 12),
          ],
        );
      }),
    );
  }
}

/// One short column in the middle, for signing in.
class NarrowPage extends StatelessWidget {
  const NarrowPage({super.key, required this.title, this.body, required this.children});

  final String title;
  final String? body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 18,
                children: [
                  ScreenTitle(title, size: 34),
                  if (body != null) SupportText(body!),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      );
}

/// A window over the page.
class AdminDialog extends StatelessWidget {
  const AdminDialog({super.key, required this.title, required this.children, required this.actions});

  final String title;
  final List<Widget> children, actions;

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: context.colors.surface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.card),
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Semantics(header: true, child: Text(title, style: AppText.title)),
                ...children,
                Wrap(spacing: 10, runSpacing: 10, children: actions),
              ],
            ),
          ),
        ),
      );
}

/// Asks once more before something that cannot be taken back.
Future<bool> confirm(BuildContext context, {required String title, required String body, required String yes}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AdminDialog(
        title: title,
        actions: [
          SmallButton(yes, danger: true, onPressed: () => Navigator.pop(context, true)),
          SmallButton('Annuler', quiet: true, onPressed: () => Navigator.pop(context, false)),
        ],
        children: [SupportText(body)],
      ),
    ) ??
    false;
