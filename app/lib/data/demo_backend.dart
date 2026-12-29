import 'dart:async';

import 'backend.dart';
import 'models.dart';

/// The app without a server, for trying it out and for tests. Every person is
/// invented and nothing leaves the phone. [advance] moves to the next moment of the week.
class DemoBackend extends Backend {
  DemoBackend() : _signedIn = false;

  /// Starts inside the app, past the sign-up.
  DemoBackend.member()
      : _signedIn = true,
        _me = Me(
          id: 'me',
          firstName: 'Camille',
          languages: ['fr', 'en'],
          interests: ['coffee', 'board_games'],
          womenOnly: false,
          onBreak: false,
          university: 'UQAM',
          city: _city('montreal'),
        );

  static const code = '123456';
  static const _offset = -300;

  static final _others = [
    Member(id: 'ines', firstName: 'Inès', university: 'UdeM'),
    Member(id: 'mateo', firstName: 'Mateo', university: 'McGill'),
    Member(id: 'aiko', firstName: 'Aiko', university: 'Concordia'),
    Member(id: 'samuel', firstName: 'Samuel', university: 'ÉTS'),
  ];
  static final _place = Place(
    name: 'Café Exemple',
    address: '1, rue de l’Exemple, Montréal',
    landmarkFr: 'La table est au fond, à côté de la fenêtre.',
    landmarkEn: 'The table is at the back, next to the window.',
  );

  /// Set by tests to make the next call fail.
  String? failNext;

  bool _signedIn;
  Me? _me;
  String _email = '';

  /// Friday evening, while the next week's times are open. Local Montréal time.
  DateTime _now = DateTime.utc(2027, 1, 15, 18);
  final Map<String, Set<String>> _choices = {};
  Group? _group;
  final List<Group> _past = [];
  int _week = 0;
  final _messages = <Message>[];
  final _chat = StreamController<List<Message>>.broadcast();
  final _blocked = <Person>[];
  final _reports = <Report>[];

  Future<void> _step() async {
    // Lets the loading states appear, as with a real server.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final code = failNext;
    failNext = null;
    if (code != null) throw BackendException(code);
  }

  CityTime _at(DateTime local) => CityTime(local.subtract(const Duration(minutes: _offset)), _offset);

  DateTime _start(int weekday, int hour, [int minute = 0]) =>
      DateTime.utc(2027, 1, 17 + 7 * _week + weekday, hour, minute);

  @override
  DateTime now() => _at(_now).instant;

  @override
  bool get signedIn => _signedIn;

  @override
  Stream<void> get signedOut => const Stream.empty();

  @override
  Stream<void> get sessionStarted => const Stream.empty();

  @override
  Future<bool> signupsOpen() async => true;

  @override
  Future<bool> isUniversityEmail(String email) async {
    await _step();
    final domain = email.split('@').last.toLowerCase();
    return !const ['gmail.com', 'outlook.com', 'hotmail.com', 'monecole.ca'].contains(domain);
  }

  @override
  Future<void> sendCode(String email, {required bool newAccount}) async {
    await _step();
    _email = email;
  }

  @override
  Future<void> verifyCode(String email, String code) async {
    await _step();
    if (code != DemoBackend.code) throw BackendException('bad_code');
    _signedIn = true;
  }

  @override
  Future<void> signOut() async => _signedIn = false;

  @override
  Future<void> requestSignupHelp({required String email, required String university, required String kind}) => _step();

  @override
  Future<Me?> getMe() async {
    await _step();
    return _me;
  }

  @override
  Future<void> saveProfile(ProfileDraft draft, {required String locale}) async {
    await _step();
    final waitlisted = _email.endsWith('dal.ca');
    _me = Me(
      id: 'me',
      firstName: draft.firstName.trim(),
      languages: draft.languages.toList(),
      interests: draft.interests.toList(),
      womenOnly: draft.womenOnly,
      onBreak: _me?.onBreak ?? false,
      emailReminders: _me?.emailReminders ?? true,
      university: waitlisted ? 'Dalhousie' : 'UQAM',
      city: _me?.city ?? _city(waitlisted ? 'halifax' : 'montreal'),
    );
  }

  @override
  Future<void> setBreak(bool on) async {
    await _step();
    _me = _changed(onBreak: on);
  }

  @override
  Future<void> setEmailReminders(bool on) async {
    await _step();
    _me = _changed(emailReminders: on);
  }

  @override
  Future<void> saveDevice(String token, {required bool messages}) => _step();

  @override
  Future<void> forgetDevice(String token) => _step();

  static final _cities = [
    CityChoice(id: 'montreal', name: 'Montréal', open: true),
    CityChoice(id: 'halifax', name: 'Halifax', open: false),
    CityChoice(id: 'quebec', name: 'Québec', open: false),
    CityChoice(id: 'sherbrooke', name: 'Sherbrooke', open: false),
  ];

  static City _city(String id) {
    final city = _cities.firstWhere((c) => c.id == id);
    return City(id: id, name: city.name, open: city.open, waiting: city.open ? 0 : 23, needed: 60);
  }

  @override
  Future<List<CityChoice>> getCities() async {
    await _step();
    return _cities;
  }

  @override
  Future<void> setCity(String cityId) async {
    await _step();
    _me = _changed(city: _city(cityId));
    _choices.clear();
  }

  Me _changed({bool? onBreak, bool? emailReminders, City? city}) {
    final me = _me!;
    return Me(
      id: me.id,
      firstName: me.firstName,
      languages: me.languages,
      interests: me.interests,
      womenOnly: me.womenOnly,
      onBreak: onBreak ?? me.onBreak,
      emailReminders: emailReminders ?? me.emailReminders,
      university: me.university,
      city: city ?? me.city,
    );
  }

  @override
  Future<void> setLocale(String locale) async {}

  @override
  Future<List<Slot>> getWeek() async {
    await _step();
    final closes = _start(0, 20);
    Slot slot(String id, DateTime starts) => Slot(
          id: id,
          startsAt: _at(starts),
          endsAt: _at(starts.add(const Duration(hours: 2))),
          closesAt: _at(closes),
          open: _now.isBefore(closes),
          status: _choices[id] == null
              ? null
              : _group != null && _group!.startsAt.local == starts
                  ? ChoiceStatus.matched
                  : _now.isBefore(closes)
                      ? ChoiceStatus.open
                      : ChoiceStatus.unmatched,
          activities: [...?_choices[id]],
        );
    return [
      slot('thursday-$_week', _start(4, 17, 30)),
      slot('saturday-$_week', _start(6, 14)),
    ].where((s) => s.startsAt.local.isAfter(_now)).toList();
  }

  @override
  Future<void> saveChoices(Set<String> slotIds, Set<String> activities) async {
    await _step();
    _choices
      ..clear()
      ..addAll({for (final id in slotIds) id: activities});
  }

  @override
  Future<List<Group>> getGroups() async {
    await _step();
    return [?_group, ..._past];
  }

  void _set({GroupStatus? status, SeatStatus? seat, bool? reconfirmed, bool? gaveFeedback}) {
    final g = _group!;
    final newSeat = seat ?? g.mySeat;
    _group = Group(
      id: g.id,
      status: status ?? g.status,
      mySeat: newSeat,
      startsAt: g.startsAt,
      endsAt: g.endsAt,
      respondBy: g.respondBy,
      reconfirmFrom: g.reconfirmFrom,
      reconfirmBy: g.reconfirmBy,
      reconfirmed: reconfirmed ?? g.reconfirmed,
      language: g.language,
      areaFr: g.areaFr,
      areaEn: g.areaEn,
      members: g.members,
      returning: g.returning,
      mutual: g.mutual,
      gaveFeedback: gaveFeedback ?? g.gaveFeedback,
      place: newSeat == SeatStatus.confirmed ? _place : null,
    );
  }

  void _invite(DateTime starts, {bool returning = false}) {
    final day = DateTime.utc(starts.year, starts.month, starts.day);
    _group = Group(
      id: 'group-$_week',
      status: GroupStatus.inviting,
      mySeat: SeatStatus.invited,
      startsAt: _at(starts),
      endsAt: _at(starts.add(const Duration(hours: 2))),
      respondBy: _at(_start(2, 12)),
      reconfirmFrom: _at(day.subtract(const Duration(days: 1))),
      reconfirmBy: _at(day.subtract(const Duration(hours: 4))),
      language: _me!.languages.contains('fr') ? 'fr' : 'en',
      areaFr: 'Un café près du métro',
      areaEn: 'A café near the metro',
      members: [
        for (final o in _others)
          if (!_blocked.any((b) => b.id == o.id)) o,
        Member(id: 'me', firstName: _me!.firstName, university: _me!.university),
      ],
      returning: returning,
      mutual: returning ? ['Inès'] : const [],
    );
  }

  /// Moves the demo to the next moment that changes something.
  void advance() {
    final g = _group;
    if (g == null || g.mySeat == SeatStatus.cancelled) {
      if (g != null) _past.insert(0, g);
      if (g != null || _choices.isEmpty) _choices['thursday-$_week'] = {'coffee'};
      _now = _start(1, 12);
      _invite(_choices.containsKey('thursday-$_week') ? _start(4, 17, 30) : _start(6, 14));
      return;
    }
    if (_now.isBefore(g.reconfirmFrom.local)) {
      _set(status: GroupStatus.confirmed, seat: SeatStatus.confirmed);
      _now = g.reconfirmFrom.local.add(const Duration(hours: 10));
    } else if (_now.isBefore(g.reconfirmBy.local)) {
      _set(status: GroupStatus.confirmed, seat: SeatStatus.confirmed, reconfirmed: true);
      _now = g.startsAt.local.subtract(const Duration(minutes: 20));
    } else if (g.status != GroupStatus.completed) {
      _set(status: GroupStatus.completed);
      _now = g.endsAt.local.add(const Duration(hours: 16));
    } else {
      final starts = g.startsAt.local.add(const Duration(days: 7));
      _set(gaveFeedback: true);
      _past.insert(0, _group!);
      _messages.clear();
      _choices.clear();
      _week++;
      _now = _start(1, 12);
      _choices[starts.weekday == DateTime.thursday ? 'thursday-$_week' : 'saturday-$_week'] = {'coffee'};
      _invite(starts, returning: true);
    }
  }

  @override
  Future<void> respond(String groupId, {required bool coming}) async {
    await _step();
    _set(
      seat: coming ? SeatStatus.confirmed : SeatStatus.cancelled,
      status: coming ? GroupStatus.confirmed : null,
    );
    if (coming && _messages.isEmpty) {
      _messages.addAll([
        Message(id: 'm1', from: 'ines', body: 'Salut tout le monde! Je suis arrivée en août.', sentAt: now()),
        Message(id: 'm2', from: 'mateo', body: 'Moi cette semaine! Je connais zéro café.', sentAt: now()),
      ]);
    }
  }

  @override
  Future<void> reconfirm(String groupId) async {
    await _step();
    _set(reconfirmed: true);
  }

  List<Message> get _visible => [
        for (final m in _messages)
          if (!_blocked.any((b) => b.id == m.from)) m,
      ];

  @override
  Stream<List<Message>> messages(String groupId) async* {
    yield _visible;
    yield* _chat.stream;
  }

  @override
  Future<void> sendMessage({required String id, required String groupId, required String body}) async {
    await _step();
    if (_messages.any((m) => m.id == id)) return;
    _messages.add(Message(id: id, from: 'me', body: body, sentAt: now()));
    _chat.add(_visible);
  }

  @override
  Future<void> saveFeedback(String groupId, FeedbackDraft draft) async {
    await _step();
    _set(gaveFeedback: true);
  }

  @override
  Future<void> contestNoShow(String groupId) => _step();

  @override
  Future<void> block(String personId) async {
    await _step();
    final person = _others.where((o) => o.id == personId).firstOrNull;
    _blocked.add(Person(id: personId, firstName: person?.firstName ?? 'Noé'));
    if (_group != null && _group!.status != GroupStatus.completed) _set(seat: SeatStatus.cancelled);
    _chat.add(_visible);
  }

  @override
  Future<void> unblock(String personId) async {
    await _step();
    _blocked.removeWhere((b) => b.id == personId);
  }

  @override
  Future<List<Person>> getBlocked() async {
    await _step();
    return [..._blocked];
  }

  @override
  Future<void> sendReport({
    required String id,
    required String groupId,
    required String reason,
    required String details,
    String? personId,
    String? messageId,
    bool block = false,
  }) async {
    await _step();
    _reports.insert(0, Report(id: id, reason: reason, status: ReportStatus.received));
    if (block && personId != null) await this.block(personId);
  }

  @override
  Future<void> addToReport(String reportId, String text) => _step();

  @override
  Future<List<Report>> getReports() async {
    await _step();
    return [..._reports];
  }

  @override
  Future<String> exportMyData() async {
    await _step();
    return '{"first_name": "${_me!.firstName}"}';
  }

  @override
  Future<void> deleteMyAccount() async {
    await _step();
    _signedIn = false;
    _me = null;
    _group = null;
    _past.clear();
    _choices.clear();
    _messages.clear();
    _blocked.clear();
    _reports.clear();
  }
}
