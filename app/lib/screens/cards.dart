import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../drawings.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Questions to put in the middle of the table, one at a time.
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cards = [l.card1, l.card2, l.card3, l.card4, l.card5];
    final last = _index == cards.length - 1;
    final screen = MediaQuery.sizeOf(context);
    final small = screen.height < 700;
    final wood = max(1500.0, screen.longestSide * 1.6);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // The wood of the table, seen from very close.
          Positioned(
            left: (screen.width - wood) / 2, top: (screen.height - wood) / 2, child: TableArt(size: wood)),
          const Positioned(left: -62, top: 72, child: Drawing(Thing.cup, size: 190, turn: 150)),
          const Positioned(right: -48, bottom: 62, child: Drawing(Thing.cookies, size: 170)),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: RoundButton(
                          icon: Icons.close_rounded,
                          label: l.close,
                          fill: AppColors.night,
                          ink: Colors.white,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Container(
                          constraints: const BoxConstraints(maxHeight: 446),
                          margin: EdgeInsets.symmetric(horizontal: 34, vertical: small ? 14 : 28),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const _Sheet(color: Color(0x571A0A05), turn: -2, shift: Offset(10, 18)),
                              const _Sheet(color: Color(0xFF0B4F55), turn: 6),
                              const _Sheet(color: AppColors.others, turn: 2),
                              AnimatedSwitcher(
                                duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 350),
                                switchInCurve: Curves.easeOutCubic,
                                transitionBuilder: (child, animation) => SlideTransition(
                                  position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(animation),
                                  child: FadeTransition(opacity: animation, child: child),
                                ),
                                child: _Sheet(
                                  key: ValueKey(_index),
                                  color: AppColors.paper,
                                  turn: -2,
                                  child: _Question(
                                    count: l.cardOf(_index + 1, cards.length), question: cards[_index], small: small),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                      child: AppButton(last ? l.done : l.nextCard,
                          kind: ButtonKind.dark,
                          onPressed: () => last ? Navigator.pop(context) : setState(() => _index++)),
                    ),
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

class _Sheet extends StatelessWidget {
  const _Sheet({super.key, required this.color, required this.turn, this.shift = Offset.zero, this.child});

  final Color color;
  final double turn;
  final Offset shift;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: shift,
        child: Transform.rotate(
          angle: turn * pi / 180,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: AppRadius.picture),
            child: SizedBox.expand(child: child),
          ),
        ),
      );
}

class _Question extends StatelessWidget {
  const _Question({required this.count, required this.question, required this.small});

  final String count;
  final String question;
  final bool small;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: EdgeInsets.all(small ? 20 : 28),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: max(0, box.maxHeight - (small ? 40 : 56))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 16,
              children: [
                Text(count, style: AppText.bodyStrong.copyWith(color: AppColors.paperCaption)),
                Semantics(
                  liveRegion: true,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(question,
                        style: AppText.display.copyWith(color: AppColors.ink, fontSize: small ? 28 : 40)),
                  ),
                ),
                Text(L10n.of(context).cardHelp,
                    style: AppText.support.copyWith(color: AppColors.inkSoft, fontSize: 16)),
              ],
            ),
          ),
        ),
      );
}
