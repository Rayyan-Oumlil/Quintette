import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'data/backend.dart';
import 'data/models.dart';
import 'drawings.dart';
import 'format.dart';
import 'l10n/l10n.dart';
import 'theme.dart';

/// Runs one action at a time for a screen and keeps its error in words.
mixin Acting<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? errorCode;

  Future<bool> act(Future<void> Function() action) async {
    if (busy) return false;
    setState(() {
      busy = true;
      errorCode = null;
    });
    try {
      await action();
      return true;
    } on BackendException catch (e) {
      errorCode = e.code;
      return false;
    } finally {
      busy = false;
      if (mounted) setState(() {});
    }
  }

  Widget? get errorLine => errorCode == null ? null : ErrorLine(L10n.of(context).error(errorCode!));
}

/// The frame of every screen: an optional top row, content that scrolls, and
/// the actions at the bottom.
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({
    super.key,
    required this.children,
    this.actions = const [],
    this.back = false,
    this.step,
    this.trailing,
    this.gap = 18,
    this.behind,
    this.align = MainAxisAlignment.start,
    this.onRefresh,
  });

  final List<Widget> children;
  final List<Widget> actions;
  final bool back;

  /// Where the person is in a series: number, total, and the same in words.
  final (int, int, String)? step;
  final Widget? trailing;
  final double gap;

  /// A picture at the top, under the content.
  final Widget? behind;

  /// How the content sits in the free height.
  final MainAxisAlignment align;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final hasTop = back || step != null || trailing != null;
    final top = hasTop ? 18.0 : 14.0;
    // Fixed buttons would cover everything on a small phone with large text or an open keyboard.
    final height = MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom;
    final scrollActions = height / (MediaQuery.textScalerOf(context).scale(10) / 10) < 340;
    final buttons =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: actions);
    Widget content = LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, top, 20, 12),
        child: ConstrainedBox(
          constraints:
              BoxConstraints(minHeight: align == MainAxisAlignment.start ? 0 : max(0, box.maxHeight - top - 12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: align,
            spacing: gap,
            children: [...children, if (scrollActions && actions.isNotEmpty) buttons],
          ),
        ),
      ),
    );
    if (onRefresh != null) content = RefreshIndicator(onRefresh: onRefresh!, child: content);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          ?behind,
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasTop)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (back) const BackArrow() else const SizedBox.square(dimension: 48),
                            if (step != null) _Steps(step!),
                            trailing ?? const SizedBox.square(dimension: 48),
                          ],
                        ),
                      ),
                    Expanded(child: content),
                    if (!scrollActions && actions.isNotEmpty)
                      Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 16), child: buttons),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps(this.step);

  final (int, int, String) step;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (now, total, words) = step;
    return Semantics(
      label: words,
      child: Row(
        spacing: 6,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              width: 34,
              height: 8,
              decoration: BoxDecoration(
                color: i < now ? c.action : c.divider, borderRadius: const BorderRadius.all(Radius.circular(4)))),
        ],
      ),
    );
  }
}

class RoundButton extends StatelessWidget {
  const RoundButton({super.key, required this.icon, required this.label, required this.onPressed, this.fill, this.ink});

  final IconData icon;

  /// Read aloud, and shown on a long press.
  final String label;
  final VoidCallback? onPressed;
  final Color? fill;
  final Color? ink;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(48),
          backgroundColor: fill ?? context.colors.surface,
          foregroundColor: ink ?? context.colors.text,
          shape: const CircleBorder(),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 22),
      );
}

class BackArrow extends StatelessWidget {
  const BackArrow({super.key});

  @override
  Widget build(BuildContext context) => RoundButton(
        icon: Icons.chevron_left_rounded, label: L10n.of(context).back, onPressed: () => Navigator.maybePop(context));
}

/// A small button with words, for the top corner.
class PillButton extends StatelessWidget {
  const PillButton(this.label, {super.key, required this.onPressed, this.icon});

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        backgroundColor: c.background,
        foregroundColor: c.text,
        shape: StadiumBorder(side: BorderSide(color: c.divider)),
      ),
      icon: icon == null ? null : Icon(icon, size: 20),
      label: Text(label, style: AppText.supportStrong),
    );
  }
}

/// Titles are already large, so they grow less than the rest of the text.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {super.key, this.size = 40});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fitted = MediaQuery.sizeOf(context).width < 350 ? size * 0.85 : size;
    return Semantics(
      header: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Text(text, style: AppText.display.copyWith(fontSize: fitted, letterSpacing: fitted * -0.035)),
      ),
    );
  }
}

class SupportText extends StatelessWidget {
  const SupportText(this.text, {super.key, this.small = false});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: (small ? AppText.support : AppText.body).copyWith(color: context.colors.textSecondary),
      );
}

enum ButtonKind { primary, secondary, text, danger, dark }

class AppButton extends StatelessWidget {
  const AppButton(this.label, {super.key, required this.onPressed, this.kind = ButtonKind.primary, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (fill, ink, line) = switch (kind) {
      ButtonKind.primary => (c.action, c.onAction, null),
      ButtonKind.secondary => (c.surface, c.text, c.border),
      ButtonKind.text => (Colors.transparent, c.text, null),
      ButtonKind.danger => (Colors.transparent, c.error, c.error),
      ButtonKind.dark => (AppColors.night, Colors.white, null),
    };
    final enabled = onPressed != null && !busy;
    final live = enabled || busy;
    final quiet = kind == ButtonKind.text;
    return TextButton(
      onPressed: enabled ? onPressed : null,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(48, quiet ? 50 : 58)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
        textStyle: WidgetStatePropertyAll((quiet
                ? AppText.button.copyWith(fontSize: 16, fontWeight: FontWeight.w500)
                : AppText.button)
            .copyWith(fontFamily: 'Inter')),
        backgroundColor: WidgetStatePropertyAll(live ? fill : (quiet ? Colors.transparent : c.selected)),
        foregroundColor: WidgetStatePropertyAll(live ? ink : c.textSecondary),
        shape: WidgetStateProperty.resolveWith((states) => RoundedRectangleBorder(
              borderRadius: AppRadius.round,
              side: states.contains(WidgetState.focused)
                  ? BorderSide(color: c.icon, width: 3)
                  : line == null || !live
                      ? BorderSide.none
                      : BorderSide(color: line, width: 1.5),
            )),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          if (busy) SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 3, color: ink)),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

class ErrorLine extends StatelessWidget {
  const ErrorLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.error;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Icon(Icons.error_outline_rounded, color: color, size: 20),
          Expanded(child: Text(text, style: AppText.support.copyWith(color: color))),
        ],
      ),
    );
  }
}

class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.help,
    this.error,
    this.keyboard,
    this.autofill,
    this.lines = 1,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? help;
  final String? error;
  final TextInputType? keyboard;
  final String? autofill;
  final int lines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ExcludeSemantics(child: Text(label, style: AppText.bodyStrong)),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            keyboardType: lines > 1 ? TextInputType.multiline : keyboard,
            autofillHints: autofill == null ? null : [autofill!],
            autocorrect: keyboard != TextInputType.emailAddress,
            textCapitalization:
                keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
            maxLength: maxLength,
            minLines: lines,
            maxLines: lines,
            style: AppText.body,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            decoration: InputDecoration(
              hintText: hint,
              counterText: '',
              enabledBorder: error == null
                  ? null
                  : OutlineInputBorder(
                      borderRadius: AppRadius.field, borderSide: BorderSide(color: c.error, width: 2)),
            ),
          ),
        ),
        if (error != null) ErrorLine(error!) else if (help != null) SupportText(help!, small: true),
      ],
    );
  }
}

/// A checkbox whose whole card can be tapped.
class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Picked(
        chosen: value,
        onTap: () => onChanged(!value),
        radius: AppRadius.row,
        ring: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            spacing: 14,
            children: [
              CheckMark(on: value, square: true),
              Expanded(child: Text(label, style: AppText.body.copyWith(fontSize: 16, height: 1.35))),
            ],
          ),
        ),
      );
}

/// A choice that can be on or off: its card, its ring and what a screen
/// reader says.
class Picked extends StatelessWidget {
  const Picked({
    super.key,
    required this.chosen,
    required this.onTap,
    required this.child,
    this.radius = AppRadius.card,
    this.ring = true,
    this.exclusive = false,
    this.fill,
  });

  final bool chosen;
  final VoidCallback onTap;
  final Widget child;
  final BorderRadius radius;
  final bool ring;

  /// Only one of its group can be on.
  final bool exclusive;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        checked: chosen,
        inMutuallyExclusiveGroup: exclusive,
        child: Material(
          color: fill ?? c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: chosen && ring ? BorderSide(color: c.action, width: 2.5) : BorderSide(color: c.divider)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: child),
        ),
      ),
    );
  }
}

/// The round or square mark that shows whether something is chosen.
class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.on, this.square = false, this.color, this.fill, this.ink});

  final bool on;
  final bool square;
  final Color? color, fill, ink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: on ? fill ?? c.action : null,
        border: on ? null : Border.all(color: color ?? c.border, width: 2),
        borderRadius: BorderRadius.all(Radius.circular(square ? 9 : 14)),
      ),
      child: on ? Icon(Icons.check_rounded, size: 20, color: ink ?? c.onAction, weight: 700) : null,
    );
  }
}

class ChoiceChips extends StatelessWidget {
  const ChoiceChips({super.key, required this.options, required this.label, required this.chosen, required this.onTap});

  final List<String> options;
  final String Function(String) label;
  final Set<String> chosen;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final option in options)
          MergeSemantics(
            child: Semantics(
              checked: chosen.contains(option),
              child: Material(
                color: chosen.contains(option) ? c.action : c.surface,
                shape: StadiumBorder(
                  side: chosen.contains(option) ? BorderSide.none : BorderSide(color: c.border, width: 1.5)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onTap(option),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    child: Text(
                      label(option),
                      style: AppText.supportStrong.copyWith(
                        fontSize: 16, color: chosen.contains(option) ? c.onAction : c.text),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Children side by side, with fewer in a row when the text is large or the
/// phone is small.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.columns, required this.children, this.gap = 12});

  final int columns;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final tight = MediaQuery.textScalerOf(context).scale(10) > 12 ||
        (columns > 2 && MediaQuery.sizeOf(context).width < 350);
    final n = tight ? (columns / 2).ceil() : columns;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        for (var i = 0; i < children.length; i += n)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: [
                for (var j = i; j < i + n; j++)
                  Expanded(child: j < children.length ? children[j] : const SizedBox()),
              ],
            ),
          ),
      ],
    );
  }
}

/// A choice shown as a picture and a word.
class PictureTile extends StatelessWidget {
  const PictureTile({
    super.key, required this.thing, required this.label, required this.chosen, required this.onTap, this.big = false});

  final Thing thing;
  final String label;
  final bool chosen;
  final VoidCallback onTap;

  /// Big tiles sit two in a row and show a mark when chosen.
  final bool big;

  @override
  Widget build(BuildContext context) => Picked(
        chosen: chosen,
        onTap: onTap,
        radius: big ? AppRadius.card : const BorderRadius.all(Radius.circular(22)),
        fill: chosen ? context.colors.selected : null,
        child: big
            ? Container(
                constraints: const BoxConstraints(minHeight: 134),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Drawing(thing), if (chosen) const CheckMark(on: true)],
                    ),
                    Text(label, style: AppText.bodyStrong.copyWith(height: 1.2)),
                  ],
                ),
              )
            : Container(
                constraints: const BoxConstraints(minHeight: 98),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 6,
                  children: [
                    Drawing(thing),
                    Text(label, textAlign: TextAlign.center, style: AppText.supportStrong.copyWith(fontSize: 14)),
                  ],
                ),
              ),
      );
}

/// One choice among a few, each with an explanation.
class RadioCard extends StatelessWidget {
  const RadioCard({super.key, required this.title, required this.body, required this.chosen, required this.onTap});

  final String title;
  final String body;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Picked(
      chosen: chosen,
      exclusive: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          spacing: 16,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: chosen ? c.action : c.border, width: chosen ? 8 : 2)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(title, style: AppText.bodyStrong.copyWith(fontSize: 18)), SupportText(body, small: true)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.surface,
          border: Border.all(color: context.colors.divider),
          borderRadius: AppRadius.card),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18), child: child),
      );
}

/// A fact with its icon, such as the time or the place.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.icon, required this.title, this.body = ''});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Row(
        spacing: 14,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: c.selected, borderRadius: const BorderRadius.all(Radius.circular(16))),
            child: Icon(icon, size: 22, color: c.icon),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(title, style: AppText.bodyStrong), if (body.isNotEmpty) SupportText(body, small: true)],
            ),
          ),
        ],
      ),
    );
  }
}

class Notice extends StatelessWidget {
  const Notice({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.notice, borderRadius: AppRadius.card),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppText.supportStrong.copyWith(color: c.onNotice, fontSize: 16)),
            Text(body, style: AppText.support.copyWith(color: c.onNotice, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

/// A question card lying a little crooked, as on the table.
class PaperCard extends StatelessWidget {
  const PaperCard({super.key, required this.title, required this.question, this.onTap});

  final String title;
  final String question;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 12, 14),
        child: Transform.rotate(
          angle: -1.4 * pi / 180,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: AppRadius.field,
              boxShadow: [BoxShadow(color: Color(0xFF1F5A5C), offset: Offset(7, 9))]),
            child: Material(
              color: AppColors.paper,
              borderRadius: AppRadius.field,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [
                      Text(title, style: AppText.supportStrong.copyWith(fontSize: 14, color: AppColors.paperCaption)),
                      Text(question, style: AppText.title.copyWith(color: AppColors.ink, fontSize: 25)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The large icon of the sober screens: errors, reports, blocking.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 104,
        height: 104,
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.divider),
          borderRadius: const BorderRadius.all(Radius.circular(36))),
        child: Icon(icon, size: 48, color: color ?? c.icon),
      ),
    );
  }
}

/// The pictures of the screens that say one thing.
enum Scene {
  /// Your seat is kept while the group forms.
  waiting([0, 60, 120, 180, 240], [300], [], [Placed.at(Thing.cup, Offset(200, 200), scale: 1.2, turn: 40)], 0.35),

  /// Everyone is there.
  full(
    [0, 60, 120, 180, 240, 300], [], [],
    [
      Placed.at(Thing.cup, Offset(200, 100), scale: 1.1, turn: 200),
      Placed.at(Thing.tea, Offset(286.6, 250), scale: 1.1, turn: 20),
      Placed.at(Thing.cup, Offset(200, 300), scale: 1.1, turn: 70),
      Placed.at(Thing.tea, Offset(113.4, 250), scale: 1.1, turn: 130),
      Placed.at(Thing.cookies, Offset(130, 150), scale: 1.2),
      Placed.at(Thing.cards, Offset(204, 196), scale: 1.2, turn: 24),
    ],
    1),

  /// Your seat is free again, and the others stay.
  left(
    [0, 120, 180, 240], [], [60, 300],
    [
      Placed.at(Thing.cup, Offset(200, 100), scale: 1.1, turn: 200),
      Placed.at(Thing.tea, Offset(286.6, 250), scale: 1.1, turn: 20),
      Placed.at(Thing.cup, Offset(200, 300), scale: 1.1, turn: 70),
      Placed.at(Thing.tea, Offset(113.4, 250), scale: 1.1, turn: 130),
    ],
    1),

  /// Only your chair is there.
  alone([], [300], [0, 60, 120, 180, 240], [Placed.at(Thing.cup, Offset(200, 200), scale: 1.3, turn: 40)], 0.35),

  /// Nobody yet.
  empty([], [], [0, 60, 120, 180, 240, 300], [Placed.at(Thing.cards, Offset(200, 200), scale: 1.4, turn: 12)], 0.35);

  const Scene(this.taken, this.mine, this.open, this.things, this.lamp);

  final List<double> taken, mine, open;
  final List<Placed> things;
  final double lamp;
}

/// A screen that says one thing: a picture, a title, a sentence, and the next
/// step. Errors and safety screens take an icon instead of the table.
class StateScreen extends StatelessWidget {
  const StateScreen({
    super.key,
    this.scene,
    this.icon,
    this.isError = false,
    required this.title,
    required this.body,
    this.actions = const [],
    this.top = const [],
    this.back = false,
    this.mySeat,
    this.onRefresh,
  }) : assert((scene == null) != (icon == null));

  final Scene? scene;
  final IconData? icon;
  final bool isError;
  final String title;
  final String body;
  final List<Widget> actions;
  final List<Widget> top;
  final bool back;

  /// The person's name card, on the scene where their seat is kept.
  final Widget? mySeat;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final scene = this.scene;
    final screen = MediaQuery.sizeOf(context);
    final large = MediaQuery.textScalerOf(context).scale(10) > 12;
    return ScreenFrame(
      back: back,
      actions: actions,
      onRefresh: onRefresh,
      align: scene == null ? MainAxisAlignment.center : MainAxisAlignment.end,
      children: [
        ...top,
        if (scene != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: TableArt(
                size: min(large ? 200 : 372, min(screen.width - 40, screen.height * 0.6 - 130)),
                taken: scene.taken,
                mine: scene.mine,
                open: scene.open,
                things: scene.things,
                lamp: scene.lamp,
                seats: [if (mySeat != null) (300, mySeat!)],
              ),
            ),
          )
        else
          IconBadge(icon!, color: isError ? context.colors.error : null),
        ScreenTitle(title),
        SupportText(body),
      ],
    );
  }
}

/// Grey shapes in place of the content while it loads.
class LoadingShapes extends StatelessWidget {
  const LoadingShapes(this.heights, {super.key});

  final List<double> heights;

  @override
  Widget build(BuildContext context) => Semantics(
        label: L10n.of(context).loading,
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            for (final h in heights)
              Container(
                height: h,
                decoration: BoxDecoration(color: context.colors.divider, borderRadius: AppRadius.picture)),
          ],
        ),
      );
}

/// A name on a paper card, in front of its chair.
class NameCard extends StatelessWidget {
  const NameCard({super.key, required this.name, required this.university, this.mine = false});

  final String name;
  final String university;
  final bool mine;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Container(
          width: 86,
          height: 44,
          padding: const EdgeInsets.fromLTRB(5, 5, 5, 2),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(7)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.18, 0.18],
              colors: [
                Color.lerp(mine ? AppColors.mine : AppColors.paper, Colors.white, 0.45)!,
                mine ? AppColors.mine : AppColors.paper,
              ]),
            boxShadow: const [BoxShadow(color: Color(0x611A0A05), offset: Offset(2, 5))],
          ),
          // Each line shrinks on its own, so a long university leaves the name readable.
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name,
                    textScaler: TextScaler.noScaling,
                    style: AppText.heading.copyWith(fontSize: 17, height: 1.15, letterSpacing: -0.4, color: AppColors.ink)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(university,
                    textScaler: TextScaler.noScaling,
                    style: AppText.caption.copyWith(
                      height: 1.15, fontWeight: FontWeight.w500, color: mine ? AppColors.ink : AppColors.inkSoft)),
              ),
            ],
          ),
        ),
      );
}

class _FreeSeat extends StatelessWidget {
  const _FreeSeat();

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _DashedPainter(),
        child: SizedBox(
          width: 86,
          height: 44,
          child: Center(
            child: Text(L10n.of(context).freeSeat,
                textScaler: TextScaler.noScaling, style: AppText.caption.copyWith(color: const Color(0xFFFFF3E0))),
          ),
        ),
      );
}

class _DashedPainter extends CustomPainter {
  const _DashedPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7));
    canvas.drawRRect(shape, Paint()..color = const Color(0x8C2A120A));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFFFE3B8);
    for (final part in (Path()..addRRect(shape)).computeMetrics()) {
      for (var at = 0.0; at < part.length; at += 10) {
        canvas.drawPath(part.extractPath(at, at + 5), line);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) => false;
}

/// The group around its table. Large text turns it into a list.
class GroupTable extends StatelessWidget {
  const GroupTable({super.key, required this.group, required this.me, required this.size});

  final Group group;
  final Me me;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final others = [for (final m in group.members) if (m.id != me.id) m];
    final seated = group.members.any((m) => m.id == me.id);

    if (MediaQuery.textScalerOf(context).scale(10) > 12) {
      return SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (seated) Text('${l.you}, ${me.university}', style: AppText.bodyStrong),
            for (final m in others) Text('${m.firstName}, ${m.university}', style: AppText.bodyStrong),
            for (var i = others.length; i < 5; i++) SupportText(l.freeSeat),
          ],
        ),
      );
    }
    // The person always sits at the upper left; open seats come last.
    const around = <double>[0, 120, 180, 240, 60];
    return Center(
      child: TableArt(
        size: size,
        taken: around.sublist(0, min(5, others.length)),
        mine: [if (seated) 300],
        open: [...around.skip(others.length), if (!seated) 300],
        things: [
          Placed(Thing.cup, 90, 88, scale: 0.9, turn: 30),
          Placed(Thing.tea, 270, 88, scale: 0.9, turn: 200),
          const Placed.at(Thing.cards, Offset(200, 200), scale: 0.95, turn: 10),
        ],
        seats: [
          for (var i = 0; i < 5; i++)
            (
              around[i],
              i < others.length
                  ? NameCard(name: others[i].firstName, university: others[i].university)
                  : const _FreeSeat(),
            ),
          (300, seated ? NameCard(name: l.you, university: me.university, mine: true) : const _FreeSeat()),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, required this.index, this.size = 34});

  final String name;
  final int index;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CircleAvatar(
          radius: size / 2,
          backgroundColor: AppColors.people[index % AppColors.people.length],
          child: Text(name.characters.first,
              textScaler: TextScaler.noScaling,
              style: AppText.heading.copyWith(color: AppColors.ink, fontSize: size * 0.45, letterSpacing: 0)),
        ),
      );
}

/// Rows that open something, together in one card.
class RowsCard extends StatelessWidget {
  const RowsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.card, side: BorderSide(color: c.divider)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, row) in children.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 18, endIndent: 18, color: c.divider),
            row,
          ],
        ],
      ),
    );
  }
}

class LinkRow extends StatelessWidget {
  const LinkRow(this.label, {super.key, required this.onTap, this.icon, this.value = '', this.danger = false});

  final String label;
  final String value;
  final IconData? icon;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              spacing: 14,
              children: [
                if (icon != null) Icon(icon, size: 22, color: danger ? c.error : c.icon),
                Expanded(
                  // The value goes under the label when both do not fit on one line.
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 14,
                    children: [
                      Text(label, style: AppText.bodyStrong.copyWith(fontSize: 16, color: danger ? c.error : null)),
                      if (value.isNotEmpty) Text(value, style: AppText.support.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 22, color: c.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<R?> open<R>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<R>(MaterialPageRoute(builder: (_) => screen));

void toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

/// Opens the privacy policy in the app's language.
class PrivacyLink extends StatelessWidget {
  const PrivacyLink({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return AppButton(
      l.privacyPolicy,
      kind: ButtonKind.text,
      onPressed: () => privacyUrl.isEmpty
          ? toast(context, l.privacyPolicySoon)
          : launchUrl(Uri.parse(privacyUrl.replaceAll('{lang}', l.localeName))),
    );
  }
}
