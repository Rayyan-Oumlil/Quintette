import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'backend.dart';
import 'live_messages.dart';
import 'models.dart';

/// Turns every failure into a [BackendException].
Future<T> guardBackend<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on PostgrestException catch (e) {
    // P0001 is raised by our own functions, with the code as its message.
    throw BackendException(e.code == 'P0001' ? e.message : 'unknown');
  } on AuthRetryableFetchException {
    throw BackendException('offline');
  } on AuthException catch (e) {
    throw BackendException(switch (e.code) {
      _ when e.message.contains('unknown_domain') => 'unknown_domain',
      'otp_expired' || 'mfa_verification_failed' => 'bad_code',
      'signup_disabled' => 'signups_closed',
      'otp_disabled' || 'user_not_found' => 'no_account',
      'over_email_send_rate_limit' => 'email_limit',
      'over_request_rate_limit' => 'slow_down',
      _ => 'unknown',
    });
  } on BackendException {
    rethrow;
  } on Exception {
    throw BackendException('offline');
  }
}

class SupabaseBackend extends Backend {
  SupabaseBackend(this._client);

  final SupabaseClient _client;

  Future<dynamic> _call(String name, [Map<String, dynamic>? params]) =>
      guardBackend(() async => await _client.rpc(name, params: params));

  Future<List<T>> _list<T>(String name, T Function(Map<String, dynamic>) parse) async =>
      [for (final item in await _call(name) as List) parse(item as Map<String, dynamic>)];

  @override
  bool get signedIn => _client.auth.currentSession != null;

  @override
  Stream<void> get signedOut => _authEvents(AuthChangeEvent.signedOut);

  @override
  Stream<void> get sessionStarted => _authEvents(AuthChangeEvent.signedIn);

  /// Links that failed arrive as errors. The person can then ask for a new one.
  Stream<void> _authEvents(AuthChangeEvent event) =>
      _client.auth.onAuthStateChange.handleError((_) {}).where((s) => s.event == event).map((_) {});

  @override
  Future<bool> signupsOpen() => guardBackend(() async {
        final reply = await http.get(Uri.parse('$supabaseUrl/auth/v1/settings'), headers: {'apikey': supabaseKey});
        if (reply.statusCode != 200) throw BackendException('unknown');
        return (jsonDecode(reply.body) as Map)['disable_signup'] != true;
      });

  @override
  Future<bool> isUniversityEmail(String email) async =>
      await _call('is_university_email', {'p_email': email}) as bool;

  @override
  Future<void> sendCode(String email, {required bool newAccount}) =>
      guardBackend(() => _client.auth.signInWithOtp(
            email: email,
            shouldCreateUser: newAccount,
            // On the web, the link returns to the site address set in Supabase.
            emailRedirectTo: kIsWeb ? null : appLink,
          ));

  @override
  Future<void> verifyCode(String email, String code) =>
      guardBackend(() => _client.auth.verifyOTP(email: email, token: code, type: OtpType.email));

  @override
  Future<void> signOut() => guardBackend(() => _client.auth.signOut());

  @override
  Future<void> requestSignupHelp({required String email, required String university, required String kind}) =>
      _call('request_signup_help', {'p_email': email, 'p_university': university, 'p_kind': kind});

  @override
  Future<Me?> getMe() async {
    final json = await _call('get_me');
    return json == null ? null : Me.fromJson(json);
  }

  @override
  Future<void> saveProfile(ProfileDraft draft, {required String locale}) => _call('save_profile', {
        'p_first_name': draft.firstName,
        'p_languages': draft.languages.toList(),
        'p_interests': draft.interests.toList(),
        'p_locale': locale,
        'p_women_only': draft.womenOnly,
        'p_consents': draft.consents.toList(),
        'p_text_version': consentVersion,
      });

  @override
  Future<void> setBreak(bool on) => _call('set_break', {'p_on': on});

  @override
  Future<void> setLocale(String locale) => _call('set_locale', {'p_locale': locale});

  @override
  Future<void> setEmailReminders(bool on) => _call('set_email_reminders', {'p_on': on});

  @override
  Future<void> saveDevice(String token, {required bool messages}) =>
      _call('save_device', {'p_token': token, 'p_messages': messages});

  @override
  Future<void> forgetDevice(String token) => _call('forget_device', {'p_token': token});

  @override
  Future<List<CityChoice>> getCities() => _list('get_cities', CityChoice.fromJson);

  @override
  Future<void> setCity(String cityId) => _call('set_city', {'p_city': cityId});

  @override
  Future<List<Slot>> getWeek() => _list('get_week', Slot.fromJson);

  @override
  Future<void> saveChoices(Set<String> slotIds, Set<String> activities) =>
      _call('save_choices', {'p_slots': slotIds.toList(), 'p_activities': activities.toList()});

  @override
  Future<List<Group>> getGroups() => _list('get_groups', Group.fromJson);

  @override
  Future<void> respond(String groupId, {required bool coming}) =>
      _call('respond', {'p_meetup': groupId, 'p_coming': coming});

  @override
  Future<void> reconfirm(String groupId) => _call('reconfirm', {'p_meetup': groupId});

  @override
  Stream<List<Message>> messages(String groupId) => liveMessages(
        load: () => guardBackend(() async => [
              for (final row in await _client.from('messages').select().eq('meetup_id', groupId)) Message.fromJson(row),
            ]),
        listen: ({required onReady, required onMessage, required onDeleted, required onError}) {
          final channel = _client
              .channel('messages:$groupId:${newId()}')
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: 'messages',
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq, column: 'meetup_id', value: groupId),
                callback: (change) => change.eventType == PostgresChangeEvent.delete
                    ? onDeleted(change.oldRecord['id'] as String)
                    : onMessage(Message.fromJson(change.newRecord)),
              )
              // "Subscribed" below comes too early: the server is still setting up
              // the changes then, and says here when they really start.
              .onSystemEvents((event) {
                if (event case {'extension': 'postgres_changes', 'status': 'ok'}) onReady();
              })
              .subscribe((status, error) {
                if (status != RealtimeSubscribeStatus.subscribed) onError(BackendException('offline'));
              });
          return () => _client.removeChannel(channel);
        },
      );

  @override
  Future<void> sendMessage({required String id, required String groupId, required String body}) =>
      _call('send_message', {'p_id': id, 'p_meetup': groupId, 'p_body': body});

  @override
  Future<void> saveFeedback(String groupId, FeedbackDraft draft) => _call('save_feedback', {
        'p_meetup': groupId,
        'p_came': draft.came.toList(),
        'p_see_again': draft.seeAgain.toList(),
        'p_again': draft.again,
        'p_note': draft.note,
      });

  @override
  Future<void> contestNoShow(String groupId) => _call('contest_no_show', {'p_meetup': groupId});

  @override
  Future<void> block(String personId) => _call('block_person', {'p_person': personId});

  @override
  Future<void> unblock(String personId) => _call('unblock_person', {'p_person': personId});

  @override
  Future<List<Person>> getBlocked() => _list('get_blocked', Person.fromJson);

  @override
  Future<void> sendReport({
    required String id,
    required String groupId,
    required String reason,
    required String details,
    String? personId,
    String? messageId,
    bool block = false,
  }) =>
      _call('send_report', {
        'p_id': id,
        'p_person': personId,
        'p_meetup': groupId,
        'p_message': messageId,
        'p_reason': reason,
        'p_details': details,
        'p_block': block,
      });

  @override
  Future<void> addToReport(String reportId, String text) =>
      _call('add_to_report', {'p_report': reportId, 'p_text': text});

  @override
  Future<List<Report>> getReports() => _list('get_reports', Report.fromJson);

  @override
  Future<String> exportMyData() async =>
      const JsonEncoder.withIndent('  ').convert(await _call('export_my_data'));

  @override
  Future<void> deleteMyAccount() async {
    await _call('delete_my_account');
    // The account is gone, so only the copy of the session on this phone is left.
    await guardBackend(() => _client.auth.signOut(scope: SignOutScope.local));
  }
}
