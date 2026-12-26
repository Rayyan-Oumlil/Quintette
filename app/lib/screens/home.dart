import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import 'group.dart';
import 'settings.dart';
import 'week.dart';

/// The three main places of the app.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  late final ValueNotifier<int?> _opened;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _opened = AppScope.read(context).notifications.tab..addListener(_openTab);
    _tab = _opened.value ?? 0;
    _opened.value = null;
    // Keeps deadlines and seats right while the app stays open.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer.cancel();
    _opened.removeListener(_openTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _refresh();
    AppScope.read(context).notifications.sync().ignore();
  }

  /// A notification was tapped.
  void _openTab() {
    final tab = _opened.value;
    if (tab == null || !mounted) return;
    _opened.value = null;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _tab = tab);
    _refresh();
  }

  void _refresh() {
    if (mounted) AppScope.read(context).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    void go(int tab) => setState(() => _tab = tab);
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) go(0);
      },
      child: Scaffold(
        body: switch (_tab) {
          0 => WeekScreen(openGroup: () => go(1)),
          1 => GroupScreen(openWeek: () => go(0)),
          _ => const SettingsScreen(),
        },
        bottomNavigationBar: _FloatingBar(
          tab: _tab,
          onTap: go,
          items: [
            (Icons.calendar_today_rounded, l.tabWeek),
            (Icons.groups_outlined, l.tabGroup),
            (Icons.person_outline_rounded, l.tabProfile),
          ],
        ),
      ),
    );
  }
}

class _FloatingBar extends StatelessWidget {
  const _FloatingBar({required this.tab, required this.onTap, required this.items});

  final int tab;
  final ValueChanged<int> onTap;
  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // As in the phone's own tab bars, the labels grow only a little.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 18),
        child: Center(
          heightFactor: 1,
          child: Container(
            height: 66,
            constraints: const BoxConstraints(maxWidth: 480),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(5),
            decoration: ShapeDecoration(
              color: c.surface, shape: StadiumBorder(side: BorderSide(color: c.divider))),
            child: Row(
              children: [
                for (final (i, (icon, label)) in items.indexed)
                  Expanded(
                    child: MergeSemantics(
                      child: Semantics(
                        button: true,
                        selected: i == tab,
                        child: Material(
                          color: i == tab ? c.selected : Colors.transparent,
                          shape: const StadiumBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => onTap(i),
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  spacing: 7,
                                  children: [
                                    Icon(icon, size: 22, color: i == tab ? c.accentText : c.textSecondary),
                                    Text(label,
                                        style: AppText.supportStrong.copyWith(
                                          fontSize: 14, color: i == tab ? c.text : c.textSecondary)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
