import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'config.dart';
import 'data/demo_backend.dart';
import 'l10n/l10n.dart';
import 'screens/home.dart';
import 'screens/profile.dart';
import 'screens/sign_up.dart';
import 'theme.dart';
import 'widgets.dart';

/// Replaces the app on the screen with the demo, until the app is closed. The real
/// one stays signed out behind it. Visitors start inside, reviewers at the sign-up.
void openDemo(SharedPreferences prefs, {required bool inside}) => runApp(CampusApp(
    key: UniqueKey(), state: AppState(inside ? DemoBackend.member() : DemoBackend(), prefs)..start()));

class CampusApp extends StatefulWidget {
  const CampusApp({super.key, required this.state});

  final AppState state;

  @override
  State<CampusApp> createState() => _CampusAppState();
}

class _CampusAppState extends State<CampusApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late Stage _stage = widget.state.stage;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_closeOldScreens);
  }

  @override
  void dispose() {
    widget.state.removeListener(_closeOldScreens);
    super.dispose();
  }

  /// Screens opened before signing in or out do not belong to the new stage.
  void _closeOldScreens() {
    if (widget.state.stage == _stage) return;
    _stage = widget.state.stage;
    _navigator.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => AppScope(
        state: widget.state,
        child: ListenableBuilder(
          listenable: widget.state,
          builder: (context, _) => MaterialApp(
            title: appName,
            debugShowCheckedModeBanner: false,
            navigatorKey: _navigator,
            theme: appTheme(Brightness.light),
            darkTheme: appTheme(Brightness.dark),
            themeMode: widget.state.themeMode,
            locale: widget.state.locale,
            supportedLocales: const [Locale('fr'), Locale('en')],
            localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
            builder: (context, child) => switch (widget.state.backend) {
              final DemoBackend demo => _DemoFrame(demo: demo, state: widget.state, child: child!),
              _ => child!,
            },
            home: const _Root(),
          ),
        ),
      );
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    return switch (state.stage) {
      Stage.loading => const ScreenFrame(children: [LoadingShapes([40, 176, 176])]),
      Stage.failed => StateScreen(
          icon: Icons.wifi_off_rounded,
          isError: true,
          title: l.somethingWrong,
          body: l.offline,
          actions: [AppButton(l.retry, onPressed: state.start)],
        ),
      Stage.signedOut => const WelcomeScreen(),
      Stage.needsProfile => state.consents.isEmpty ? const ConsentScreen() : const ProfileFlow(),
      Stage.ready => const HomeScreen(),
    };
  }
}

/// Says that this is a demo, and moves its week forward.
class _DemoFrame extends StatelessWidget {
  const _DemoFrame({required this.demo, required this.state, required this.child});

  final DemoBackend demo;
  final AppState state;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = L10n.of(context);
    return Column(
      children: [
        Material(
          color: c.notice,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        state.stage == Stage.signedOut ? '${l.demoNotice} ${l.demoCode}' : l.demoNotice,
                        style: AppText.caption.copyWith(color: c.onNotice)),
                    ),
                  ),
                  if (state.stage == Stage.ready && state.me!.city.open)
                    TextButton(
                      onPressed: () {
                        demo.advance();
                        state.refresh();
                      },
                      child: Text(l.demoNext, style: AppText.caption.copyWith(color: c.onNotice)),
                    ),
                ],
              ),
            ),
          ),
        ),
        // Its own semantics, or the screens would hide the bar from screen readers.
        Expanded(
          child: Semantics(
            container: true,
            child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
        ),
      ],
    );
  }
}
