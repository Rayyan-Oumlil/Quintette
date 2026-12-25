import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/backend.dart';
import '../data/models.dart';
import '../data/supabase_backend.dart';

class ProposedGroup {
  ProposedGroup.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        cityId = json['city'],
        startsAt = CityTime(DateTime.parse(json['starts_at']), json['offset_min']),
        language = json['language'],
        activity = json['activity'],
        placeId = json['place_id'],
        returning = json['returning'],
        people = [for (final p in json['people'] ?? []) '${p['first_name']} (${p['university']})'],
        standby = json['standby'],
        openReports = json['open_reports'];

  final String id, cityId, language, activity;
  final CityTime startsAt;

  /// The place suggested when the group was formed, if any was free.
  final String? placeId;

  /// These people asked to see each other again.
  final bool returning;
  final List<String> people;
  final int standby, openReports;
}

enum Urgency { high, medium, low }

class OpenReport {
  OpenReport.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        reason = json['reason'],
        createdAt = DateTime.parse(json['created_at']),
        answered = json['answered'];

  final String id, reason;
  final DateTime createdAt;
  final bool answered;

  Urgency get urgency => switch (reason) {
        'threat' || 'harassment' || 'unsafe' || 'under_18' => Urgency.high,
        'fake_account' => Urgency.low,
        _ => Urgency.medium,
      };

  /// A serious report gets a first reply within 12 hours.
  bool lateAt(DateTime now) =>
      !answered && urgency == Urgency.high && now.difference(createdAt) >= const Duration(hours: 12);
}

class ReportDetail {
  ReportDetail.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        reason = json['reason'],
        details = json['details'],
        message = json['message'],
        reply = json['reply'],
        from = json['from'],
        fromLocale = json['from_locale'],
        about = json['about'],
        otherReports = json['about_reports'],
        suspended = json['suspended'],
        log = [for (final e in json['log']) (e['action'] as String, DateTime.parse(e['at']))];

  final String id, reason, details, reply;

  /// Null once the person has deleted their account, or when the report names nobody.
  final String? message, from, fromLocale, about;
  final int otherReports;
  final bool suspended;
  final List<(String, DateTime)> log;
}

class AdminPlace {
  AdminPlace.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        cityId = json['city_id'],
        name = json['name'],
        address = json['address'],
        areaFr = json['area_fr'],
        areaEn = json['area_en'],
        landmarkFr = json['landmark_fr'],
        landmarkEn = json['landmark_en'],
        activities = {...(json['activities'] as List).cast<String>()},
        checkedAt = json['checked_at'] == null ? null : DateTime.parse(json['checked_at']),
        active = json['active'];

  final String id, cityId, name, address, areaFr, areaEn, landmarkFr, landmarkEn;
  final Set<String> activities;
  final DateTime? checkedAt;
  final bool active;

  bool get usable => active && checkedAt != null;

  /// Opening hours and crowds change, so a visit counts for 60 days.
  bool staleAt(DateTime now) => checkedAt == null || now.difference(checkedAt!) > const Duration(days: 60);
}

typedef HiddenMessage = ({String id, String body});
typedef SignupRequest = ({String id, String email, String university, String kind});

class Overview {
  Overview.fromJson(Map<String, dynamic> json)
      : week = DateTime.parse(json['week']),
        totals = (json['totals'] as Map).cast<String, int>(),
        groups = [for (final g in json['groups']) ProposedGroup.fromJson(g)],
        reports = [for (final r in json['reports']) OpenReport.fromJson(r)]..sort(_mostUrgentFirst),
        messages = [for (final m in json['messages']) (id: m['id'], body: m['body'])],
        requests = [
          for (final r in json['requests'])
            (id: r['id'], email: r['email'], university: r['university'], kind: r['kind'])
        ],
        cities = {for (final c in json['cities']) c['id']: c['name']},
        places = [for (final p in json['places']) AdminPlace.fromJson(p)],
        unsentEmails = json['unsent_emails'];

  /// Waiting for a first reply, then the most serious, then the oldest.
  static int _mostUrgentFirst(OpenReport a, OpenReport b) {
    if (a.answered != b.answered) return a.answered ? 1 : -1;
    final byUrgency = a.urgency.index.compareTo(b.urgency.index);
    return byUrgency != 0 ? byUrgency : a.createdAt.compareTo(b.createdAt);
  }

  final DateTime week;
  final Map<String, int> totals;
  final List<ProposedGroup> groups;
  final List<OpenReport> reports;
  final List<HiddenMessage> messages;
  final List<SignupRequest> requests;
  final Map<String, String> cities;
  final List<AdminPlace> places;

  /// Emails that are due and have not gone out. Usually sent within a minute.
  final int unsentEmails;
}

/// What the person still has to do before the page opens.
enum Access {
  signIn,

  /// Signed in, and not an admin.
  refused,

  /// An admin who has not linked a code app yet.
  linkCodeApp,

  /// An admin who must type the code from their app.
  enterAppCode,
  open,
}

/// Failures are [BackendException]s, as in the app.
abstract class AdminBackend {
  Future<Access> access();
  Future<void> sendCode(String email);
  Future<void> verifyCode(String email, String code);
  Future<void> signOut();

  /// Starts linking a code app. The secret is shown once and never stored here.
  Future<({String uri, String secret})> linkCodeApp();
  Future<void> verifyAppCode(String code);

  Future<Overview> overview();
  Future<void> approveGroup(String id, String placeId);
  Future<void> refuseGroup(String id);
  Future<ReportDetail> report(String id);
  Future<void> reply(String reportId, String text, {required bool close});
  Future<void> setSuspended(String reportId, bool on);
  Future<void> reviewMessage(String id, {required bool show});
  Future<void> closeRequest(String id);

  /// A null [id] adds a place. [visited] says that someone has just been there.
  Future<void> savePlace(
    String? id, {
    required String cityId,
    required String name,
    required String address,
    required String areaFr,
    required String areaEn,
    required String landmarkFr,
    required String landmarkEn,
    required Set<String> activities,
    required bool active,
    required bool visited,
  });
}

class SupabaseAdminBackend implements AdminBackend {
  SupabaseAdminBackend(this._client);

  final SupabaseClient _client;
  String? _factorId;

  Future<dynamic> _call(String name, [Map<String, dynamic>? params]) =>
      guardBackend(() async => await _client.rpc(name, params: params));

  @override
  Future<Access> access() => guardBackend(() async {
        final auth = _client.auth;
        if (auth.currentSession == null) return Access.signIn;
        if (!(await _client.rpc('is_admin') as bool)) return Access.refused;
        if (auth.mfa.getAuthenticatorAssuranceLevel().currentLevel == AuthenticatorAssuranceLevels.aal2) {
          return Access.open;
        }
        final factors = await auth.mfa.listFactors();
        _factorId = factors.totp.firstOrNull?.id;
        return _factorId == null ? Access.linkCodeApp : Access.enterAppCode;
      });

  @override
  Future<void> sendCode(String email) => guardBackend(() => _client.auth.signInWithOtp(
        email: email,
        shouldCreateUser: false,
        // A link in the email would otherwise open the students' app.
        emailRedirectTo: Uri.base.origin,
      ));

  @override
  Future<void> verifyCode(String email, String code) =>
      guardBackend(() => _client.auth.verifyOTP(email: email, token: code, type: OtpType.email));

  @override
  Future<void> signOut() => guardBackend(() => _client.auth.signOut(scope: SignOutScope.local));

  @override
  Future<({String uri, String secret})> linkCodeApp() => guardBackend(() async {
        // A link that was started and never finished would block a new one.
        for (final old in (await _client.auth.mfa.listFactors()).all) {
          if (old.status == FactorStatus.unverified) await _client.auth.mfa.unenroll(old.id);
        }
        final factor = await _client.auth.mfa.enroll(issuer: 'Admin');
        _factorId = factor.id;
        return (uri: factor.totp!.uri, secret: factor.totp!.secret);
      });

  @override
  Future<void> verifyAppCode(String code) =>
      guardBackend(() => _client.auth.mfa.challengeAndVerify(factorId: _factorId!, code: code));

  @override
  Future<Overview> overview() async => Overview.fromJson(await _call('admin_overview'));

  @override
  Future<void> approveGroup(String id, String placeId) =>
      _call('admin_approve_group', {'p_meetup': id, 'p_place': placeId});

  @override
  Future<void> refuseGroup(String id) => _call('admin_reject_group', {'p_meetup': id});

  @override
  Future<ReportDetail> report(String id) async =>
      ReportDetail.fromJson(await _call('admin_get_report', {'p_report': id}));

  @override
  Future<void> reply(String reportId, String text, {required bool close}) =>
      _call('admin_reply', {'p_report': reportId, 'p_reply': text, 'p_close': close});

  @override
  Future<void> setSuspended(String reportId, bool on) =>
      _call('admin_set_suspended', {'p_report': reportId, 'p_on': on});

  @override
  Future<void> reviewMessage(String id, {required bool show}) =>
      _call('admin_review_message', {'p_message': id, 'p_show': show});

  @override
  Future<void> closeRequest(String id) => _call('admin_close_signup_request', {'p_request': id});

  @override
  Future<void> savePlace(
    String? id, {
    required String cityId,
    required String name,
    required String address,
    required String areaFr,
    required String areaEn,
    required String landmarkFr,
    required String landmarkEn,
    required Set<String> activities,
    required bool active,
    required bool visited,
  }) =>
      _call('admin_save_place', {
        'p_id': id,
        'p_city': cityId,
        'p_name': name,
        'p_address': address,
        'p_area_fr': areaFr,
        'p_area_en': areaEn,
        'p_landmark_fr': landmarkFr,
        'p_landmark_en': landmarkEn,
        'p_activities': activities.toList(),
        'p_active': active,
        'p_visited': visited,
      });
}
