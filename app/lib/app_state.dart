import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'data/backend.dart';
import 'data/models.dart';
import 'notifications.dart';

/// Where the person is: not signed in, signed in without a profile, or in the app.
enum Stage { loading, failed, signedOut, needsProfile, ready }

/// What several screens share. Each list keeps its last good value, so an
/// error never empties a screen that already had something to show.
class AppState extends ChangeNotifier {
  AppState(this.backend, this._prefs, {this.openDemo}) : notifications = Notifications(backend, _prefs) {
    final saved = _prefs.getString('locale');
    if (saved != null) locale = Locale(saved);
    themeMode = _prefs.getString('theme') == 'light' ? ThemeMode.light : ThemeMode.dark;
    _signedOut = backend.signedOut.listen((_) => _reset());
    _sessionStarted = backend.sessionStarted.listen((_) {
      if (stage == Stage.signedOut) start();
    });
  }

  final Backend backend;
  final Notifications notifications;

  /// For visitors while sign-ups are closed, and the stores' reviewers: see [reviewEmail].
  final void Function({required bool inside})? openDemo;
  final SharedPreferences _prefs;
  late final StreamSubscription<void> _signedOut;
  late final StreamSubscription<void> _sessionStarted;
  Future<void>? _starting;

  /// Null follows the phone's language.
  Locale? locale;
  late ThemeMode themeMode;

  Stage stage = Stage.loading;

  /// True once the server has said that it takes no new accounts.
  bool signupsClosed = false;
  Me? me;
  List<Slot>? week;
  List<Group>? groups;
  bool weekFailed = false;
  bool groupsFailed = false;

  /// Consents ticked before the code was sent, kept until the profile is saved.
  Set<String> consents = {};

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _signedOut.cancel();
    _sessionStarted.cancel();
    notifications.dispose();
    super.dispose();
  }

  void setLocale(String code) {
    locale = Locale(code);
    _prefs.setString('locale', code);
    notifyListeners();
    // Only reminders use the saved language, so a failure here can wait.
    if (me != null) backend.setLocale(code).ignore();
  }

  void setTheme(ThemeMode mode) {
    themeMode = mode;
    _prefs.setString('theme', mode.name);
    notifyListeners();
  }

  void giveConsents(Set<String> given) {
    consents = {...given};
    notifyListeners();
  }

  /// Typing the code and the new session both call this, so it runs once for the two.
  Future<void> start() => _starting ??= _start().whenComplete(() => _starting = null);

  Future<void> _start() async {
    if (!backend.signedIn) {
      _reset();
      return;
    }
    stage = Stage.loading;
    notifyListeners();
    try {
      me = await backend.getMe();
      stage = me == null ? Stage.needsProfile : Stage.ready;
    } on BackendException {
      stage = Stage.failed;
    }
    notifyListeners();
    if (stage != Stage.ready) return;
    notifications.sync().ignore();
    await refresh();
  }

  Future<void> refresh() async {
    if (stage != Stage.ready) return;
    await Future.wait([_loadMe(), _loadWeek(), _loadGroups()]);
    notifyListeners();
  }

  Future<void> _loadMe() async {
    try {
      me = await backend.getMe() ?? me;
    } on BackendException {
      // The last known profile stays.
    }
  }

  Future<void> _loadWeek() async {
    try {
      week = await backend.getWeek();
      weekFailed = false;
    } on BackendException {
      weekFailed = true;
    }
  }

  Future<void> _loadGroups() async {
    try {
      groups = await backend.getGroups();
      groupsFailed = false;
    } on BackendException {
      groupsFailed = true;
    }
  }

  Future<void> signOut() async {
    try {
      await backend.signOut();
    } on BackendException {
      // This phone forgets the session even when the server cannot be told.
    }
    _reset();
  }

  Future<void> deleteAccount() async {
    await backend.deleteMyAccount();
    _reset();
  }

  void _reset() {
    stage = Stage.signedOut;
    me = null;
    week = null;
    groups = null;
    weekFailed = false;
    groupsFailed = false;
    consents = {};
    notifications.stop().ignore();
    notifyListeners();
    _checkSignups().ignore();
  }

  Future<void> _checkSignups() async {
    try {
      signupsClosed = !await backend.signupsOpen();
    } on BackendException {
      // Unknown: the sign-up itself will say so, as before.
      return;
    }
    if (!_disposed) notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// For use in callbacks, without rebuilding on changes.
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
