import '../data/backend.dart';
import 'backend.dart';

/// Invented groups, reports and places, kept in memory. Used by the tests, and
/// when the page is built without a server.
class DemoAdminBackend implements AdminBackend {
  DemoAdminBackend({this.now = DateTime.now, this.state = Access.signIn, this.codeAppLinked = false});

  final DateTime Function() now;
  Access state;
  bool codeAppLinked;

  /// Set by a test to make the next calls fail.
  String? failure;

  int unsentEmails = 0;

  /// Every action taken, for the tests.
  final actions = <String>[];

  String _ago(Duration d) => now().subtract(d).toUtc().toIso8601String();
  String _in(Duration d) => _ago(-d);

  /// Half past five in Montréal, some days from now.
  String _evening(int days) {
    final d = now().toUtc();
    return DateTime.utc(d.year, d.month, d.day + days, 21, 30).toIso8601String();
  }

  late final _groups = <Map<String, dynamic>>[
    for (final (i, (language, place, people)) in [
      ('fr', 'p1', ['Inès UdeM', 'Mateo McGill', 'Aiko Concordia', 'Samuel ÉTS', 'Lina UQAM', 'Noah UdeM']),
      ('en', 'p2', ['Priya McGill', 'Tom Concordia', 'Mei McGill', 'Omar UQAM', 'Sara UdeM', 'Leo HEC']),
      ('fr', null, ['Chloé UdeM', 'Yanis ÉTS', 'Zoé Polytechnique', 'Karim UQAM', 'Anna McGill']),
    ].indexed)
      {
        'id': 'g${i + 1}', 'city': 'montreal', 'offset_min': -240, 'starts_at': _evening(3 + i),
        'language': language, 'activity': i == 1 ? 'board_games' : 'coffee', 'place_id': place,
        'returning': false, 'standby': i, 'open_reports': i == 1 ? 1 : 0,
        'people': [for (final p in people) {'first_name': p.split(' ').first, 'university': p.split(' ').last}],
      },
  ];

  late final _reports = <Map<String, dynamic>>[
    for (final (id, reason, age, details, message) in [
      ('r3', 'fake_account', 70, 'Le prénom change à chaque fois.', null),
      ('r1', 'threat', 1, 'Cette personne a dit qu’elle m’attendrait dehors.', 'Je sais où tu étudies.'),
      ('r2', 'hate', 26, 'Des insultes sur l’accent de quelqu’un.', 'Message inventé pour la démo.'),
    ])
      {
        'id': id, 'reason': reason, 'created_at': _ago(Duration(hours: age)), 'answered': false,
        'details': details, 'message': message, 'reply': '', 'from': 'Aiko', 'from_locale': 'fr',
        'about': 'Tom', 'about_reports': id == 'r1' ? 1 : 0, 'suspended': false,
        'log': <Map<String, dynamic>>[],
      },
  ];

  late final _places = <Map<String, dynamic>>[
    for (final (id, name, days) in [('p1', 'Café Exemple', 12), ('p2', 'Bibliothèque Exemple', 20), ('p3', 'Parc Exemple', 90)])
      {
        'id': id, 'city_id': 'montreal', 'name': name, 'address': '1, rue de l’Exemple, Montréal',
        'area_fr': 'Près du métro', 'area_en': 'Near the metro', 'landmark_fr': '', 'landmark_en': '',
        'activities': ['coffee', 'board_games'], 'checked_at': _ago(Duration(days: days)), 'active': true,
      },
  ];

  final _messages = <Map<String, dynamic>>[
    {'id': 'm1', 'body': 'Message inventé, masqué par le filtre de mots.'},
  ];
  final _requests = <Map<String, dynamic>>[
    {'id': 's1', 'email': 'exemple@example.com', 'university': 'Université Exemple', 'kind': 'unknown_domain'},
  ];

  Future<void> _answer([String? action]) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (failure case final code?) throw BackendException(code);
    if (action != null) actions.add(action);
  }

  Map<String, dynamic> _report(String id) => _reports.firstWhere((r) => r['id'] == id);

  void _log(String id, String action) => (_report(id)['log'] as List).add({'action': action, 'at': _ago(Duration.zero)});

  @override
  Future<Access> access() async {
    await _answer();
    return state;
  }

  @override
  Future<void> sendCode(String email) => _answer();

  @override
  Future<void> verifyCode(String email, String code) async {
    await _answer();
    if (code != '123456') throw BackendException('bad_code');
    state = codeAppLinked ? Access.enterAppCode : Access.linkCodeApp;
  }

  @override
  Future<void> signOut() async => state = Access.signIn;

  @override
  Future<({String uri, String secret})> linkCodeApp() async {
    await _answer();
    return (uri: 'otpauth://totp/Demo?secret=DEMODEMODEMODEMO&issuer=Admin', secret: 'DEMODEMODEMODEMO');
  }

  @override
  Future<void> verifyAppCode(String code) async {
    await _answer();
    if (code != '123456') throw BackendException('bad_code');
    codeAppLinked = true;
    state = Access.open;
  }

  @override
  Future<Overview> overview() async {
    await _answer();
    return Overview.fromJson({
      'week': _in(const Duration(days: 2)),
      'totals': {'picked': 18, 'proposed': 17, 'confirmed': 14, 'came_last_week': 11},
      'groups': _groups,
      'reports': [for (final r in _reports) if (r['closed'] != true) r],
      'messages': _messages,
      'requests': _requests,
      'cities': [{'id': 'montreal', 'name': 'Montréal'}, {'id': 'quebec', 'name': 'Québec'}],
      'places': _places,
      'unsent_emails': unsentEmails,
    });
  }

  @override
  Future<void> approveGroup(String id, String placeId) async {
    await _answer('approve $id $placeId');
    _groups.removeWhere((g) => g['id'] == id);
  }

  @override
  Future<void> refuseGroup(String id) async {
    await _answer('refuse $id');
    _groups.removeWhere((g) => g['id'] == id);
  }

  @override
  Future<ReportDetail> report(String id) async {
    await _answer();
    final detail = ReportDetail.fromJson(_report(id));
    _log(id, 'opened');
    return detail;
  }

  @override
  Future<void> reply(String reportId, String text, {required bool close}) async {
    await _answer('${close ? 'close' : 'reply'} $reportId $text');
    _report(reportId).addAll({'reply': text, 'answered': true, 'closed': close});
    _log(reportId, close ? 'closed' : 'replied');
  }

  @override
  Future<void> setSuspended(String reportId, bool on) async {
    await _answer('suspend $reportId $on');
    _report(reportId)['suspended'] = on;
    _log(reportId, on ? 'suspended' : 'suspension_lifted');
  }

  @override
  Future<void> reviewMessage(String id, {required bool show}) async {
    await _answer('message $id $show');
    _messages.removeWhere((m) => m['id'] == id);
  }

  @override
  Future<void> closeRequest(String id) async {
    await _answer('request $id');
    _requests.removeWhere((r) => r['id'] == id);
  }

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
  }) async {
    await _answer('place ${id ?? 'new'} $name');
    final old = _places.where((p) => p['id'] == id).firstOrNull;
    final place = {
      'id': id ?? 'p${_places.length + 1}', 'city_id': cityId, 'name': name, 'address': address,
      'area_fr': areaFr, 'area_en': areaEn, 'landmark_fr': landmarkFr, 'landmark_en': landmarkEn,
      'activities': activities.toList(), 'active': active,
      'checked_at': visited ? _ago(Duration.zero) : old?['checked_at'],
    };
    old == null ? _places.add(place) : old.addAll(place);
  }
}
