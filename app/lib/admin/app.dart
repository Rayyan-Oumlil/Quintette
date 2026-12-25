import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/backend.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import 'backend.dart';
import 'dashboard.dart';
import 'demo_backend.dart';
import 'parts.dart';
import 'sign_in.dart';

/// Only the team opens this page, so it is in French and always dark.
class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.backend, this.now = DateTime.now});

  final AdminBackend backend;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '$appName, équipe',
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.dark),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
        builder: (context, child) => backend is DemoAdminBackend
            ? Banner(message: 'DÉMO', location: BannerLocation.bottomEnd, color: AppColors.dark.notice, child: child)
            : child!,
        home: _Gate(backend: backend, now: now),
      );
}

/// Shows the step the person is at. The database checks every call again.
class _Gate extends StatefulWidget {
  const _Gate({required this.backend, required this.now});

  final AdminBackend backend;
  final DateTime Function() now;

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  Access? _access;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _access = null;
      _error = null;
    });
    try {
      final access = await widget.backend.access();
      if (mounted) setState(() => _access = access);
    } on BackendException catch (e) {
      if (mounted) setState(() => _error = explain(L10n.of(context), e.code));
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.backend.signOut();
    } on BackendException {
      // The session on this computer is forgotten even when the server cannot be told.
    }
    if (mounted) await _check();
  }

  @override
  Widget build(BuildContext context) {
    if (_error case final error?) {
      return NarrowPage(
        title: 'La page n’a pas chargé',
        body: error,
        children: [
          SmallButton('Réessayer', onPressed: _check),
          SmallButton('Me déconnecter', quiet: true, onPressed: _signOut),
        ],
      );
    }
    return switch (_access) {
      null => const NarrowPage(title: 'Chargement', children: [LinearProgressIndicator()]),
      Access.signIn => EmailStep(backend: widget.backend, onDone: _check),
      Access.refused => NarrowPage(
          title: 'Ce compte n’a pas accès',
          body: 'Cette page est réservée à l’équipe.',
          children: [SmallButton('Me déconnecter', onPressed: _signOut)],
        ),
      Access.linkCodeApp || Access.enterAppCode => CodeAppStep(
          backend: widget.backend,
          linked: _access == Access.enterAppCode,
          onDone: _check,
          onSignOut: _signOut,
        ),
      Access.open => Dashboard(backend: widget.backend, now: widget.now, onSignOut: _signOut, onAccessLost: _check),
    };
  }
}
