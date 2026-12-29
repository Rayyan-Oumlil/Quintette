import 'dart:math';

import 'models.dart';

/// A failure the app can explain. The codes come from the database functions;
/// `offline` and `unknown` are added by the app.
class BackendException implements Exception {
  BackendException(this.code);

  final String code;

  @override
  String toString() => 'BackendException($code)';
}

/// Everything the screens need. [SupabaseBackend] is the real one and
/// `DemoBackend` keeps invented people in memory.
abstract class Backend {
  bool get signedIn;

  /// Fires when the session ends without the person asking.
  Stream<void> get signedOut;

  /// Fires when a session starts, also when the link in a sign-in email opened the app.
  Stream<void> get sessionStarted;

  DateTime now() => DateTime.now();

  /// Whether new accounts can be created at all.
  Future<bool> signupsOpen();
  Future<bool> isUniversityEmail(String email);
  Future<void> sendCode(String email, {required bool newAccount});
  Future<void> verifyCode(String email, String code);
  Future<void> signOut();
  Future<void> requestSignupHelp({required String email, required String university, required String kind});

  /// Null when the person is signed in but has no profile yet.
  Future<Me?> getMe();
  Future<void> saveProfile(ProfileDraft draft, {required String locale});
  Future<void> setBreak(bool on);
  Future<void> setLocale(String locale);
  Future<void> setEmailReminders(bool on);

  /// Sends notifications to this phone. [token] is the address that Apple gave it.
  Future<void> saveDevice(String token, {required bool messages});
  Future<void> forgetDevice(String token);

  /// Open cities first.
  Future<List<CityChoice>> getCities();
  Future<void> setCity(String cityId);

  Future<List<Slot>> getWeek();
  Future<void> saveChoices(Set<String> slotIds, Set<String> activities);

  /// Newest first.
  Future<List<Group>> getGroups();
  Future<void> respond(String groupId, {required bool coming});
  Future<void> reconfirm(String groupId);

  /// Oldest first.
  Stream<List<Message>> messages(String groupId);
  Future<void> sendMessage({required String id, required String groupId, required String body});

  Future<void> saveFeedback(String groupId, FeedbackDraft draft);
  Future<void> contestNoShow(String groupId);

  Future<void> block(String personId);
  Future<void> unblock(String personId);
  Future<List<Person>> getBlocked();
  Future<void> sendReport({
    required String id,
    required String groupId,
    required String reason,
    required String details,
    String? personId,
    String? messageId,
    bool block = false,
  });
  Future<void> addToReport(String reportId, String text);
  Future<List<Report>> getReports();

  /// Everything kept about the person, as readable JSON.
  Future<String> exportMyData();
  Future<void> deleteMyAccount();
}

/// The app names messages and reports itself, so a retry never sends twice.
String newId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}
