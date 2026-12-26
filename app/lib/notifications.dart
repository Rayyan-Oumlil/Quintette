import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/backend.dart';

enum Permission { unasked, allowed, refused }

/// Notifications of the iPhone app. The other half is in ios/Runner/AppDelegate.swift.
/// The web and Android versions have emails only.
class Notifications extends ChangeNotifier {
  Notifications(this._backend, this._prefs) {
    if (supported) _channel.setMethodCallHandler(_fromPhone);
  }

  static const _channel = MethodChannel('quintette/notifications');
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  final Backend _backend;
  final SharedPreferences _prefs;
  String? _token;

  Permission permission = Permission.unasked;

  /// The tab that a tapped notification wants to open.
  final tab = ValueNotifier<int?>(null);

  bool get wanted => _prefs.getBool('notifications') ?? false;
  bool get on => wanted && permission == Permission.allowed;
  bool get messages => _prefs.getBool('message_notifications') ?? true;

  /// Whether to propose them: the iPhone lets an app ask only once.
  bool get canOffer => supported && permission == Permission.unasked;

  @override
  void dispose() {
    if (supported) _channel.setMethodCallHandler(null);
    tab.dispose();
    super.dispose();
  }

  /// Runs when a signed-in person opens or comes back to the app: the permission
  /// may have changed in the phone's settings, and so may the token.
  Future<void> sync() async {
    if (!supported) return;
    permission = _permission(await _ask('status'));
    notifyListeners();
    await _readTab();
    if (!on) return;
    try {
      await _register();
    } on BackendException {
      // The next time the app opens, it tries again.
    }
  }

  Future<void> turnOn() async {
    permission = _permission(await _ask('request'));
    await _prefs.setBool('notifications', true);
    notifyListeners();
    if (on) await _register();
  }

  Future<void> turnOff() async {
    final token = _token;
    if (token != null) await _backend.forgetDevice(token);
    await _prefs.setBool('notifications', false);
    notifyListeners();
    await stop();
  }

  Future<void> setMessages(bool value) async {
    final token = _token;
    if (token != null) await _backend.saveDevice(token, messages: value);
    await _prefs.setBool('message_notifications', value);
    notifyListeners();
  }

  /// Without a session, this phone must stay silent, even if the server could not be told.
  Future<void> stop() async {
    _token = null;
    if (supported) await _ask('unregister');
  }

  Future<void> openPhoneSettings() => _ask('openSettings');

  Future<void> _register() async {
    // Without a network, Apple never answers.
    final token = await _ask('register').timeout(const Duration(seconds: 20), onTimeout: () => null) as String?;
    if (token == null) throw BackendException('offline');
    await _backend.saveDevice(token, messages: messages);
    _token = token;
  }

  Future<void> _fromPhone(MethodCall call) async {
    if (call.method == 'opened') await _readTab();
  }

  Future<void> _readTab() async {
    if (await _ask('launchTab') case final int opened) tab.value = opened;
  }

  static Permission _permission(Object? name) =>
      Permission.values.asNameMap()[name] ?? Permission.unasked;

  static Future<Object?> _ask(String method) async {
    try {
      return await _channel.invokeMethod<Object?>(method);
    } on PlatformException {
      return null;
    }
  }
}
