import 'dart:async';

import 'package:campus_meetups/app.dart';
import 'package:campus_meetups/app_state.dart';
import 'package:campus_meetups/config.dart';
import 'package:campus_meetups/data/backend.dart';
import 'package:campus_meetups/data/demo_backend.dart';
import 'package:campus_meetups/data/models.dart';
import 'package:campus_meetups/format.dart';
import 'package:campus_meetups/l10n/l10n.dart';
import 'package:campus_meetups/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test/flutter_test.dart' as tests show group;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _longName = 'Marie-Antoinette-Élisabeth';

/// A signed-in person in whatever situation the test sets up. All invented.
class FakeBackend extends Backend {
  Me person = me();
  List<Slot> slots = [slot('thu', 7), slot('sat', 9)];
  List<Group> list = [];
  List<Message> chat = [];
  List<Report> reports = [];
  bool offline = false;
  bool open = true;
  int groupLoads = 0;
  final calls = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  static final time = DateTime.utc(2027, 1, 4, 17);

  void _check() {
    if (offline) throw BackendException('offline');
  }

  @override
  DateTime now() => time;
  @override
  bool get signedIn => true;
  @override
  Stream<void> get signedOut => const Stream.empty();

  final linkOpened = StreamController<void>.broadcast();

  @override
  Stream<void> get sessionStarted => linkOpened.stream;
  @override
  Future<void> setLocale(String locale) async {}
  @override
  Future<void> signOut() async => _check();
  @override
  Future<bool> signupsOpen() async {
    _check();
    return open;
  }

  @override
  Future<bool> isUniversityEmail(String email) async {
    calls.add('check $email');
    return false;
  }
  @override
  Future<Me?> getMe() async {
    _check();
    return person;
  }

  @override
  Future<List<Slot>> getWeek() async {
    _check();
    return slots;
  }

  @override
  Future<List<Group>> getGroups() async {
    _check();
    groupLoads++;
    return list;
  }

  @override
  Stream<List<Message>> messages(String groupId) => Stream.value(chat);
  @override
  Future<List<Report>> getReports() async => reports;
  @override
  Future<List<Person>> getBlocked() async => [Person(id: 'x', firstName: _longName)];
  @override
  Future<List<CityChoice>> getCities() async => [
        CityChoice(id: 'montreal', name: 'Montréal', open: true),
        CityChoice(id: 'rouyn-noranda', name: 'Rouyn-Noranda', open: false),
      ];
  @override
  Future<void> setCity(String cityId) async => throw BackendException('city_busy');
  @override
  Future<void> saveDevice(String token, {required bool messages}) async => calls.add('save $token $messages');
  @override
  Future<void> forgetDevice(String token) async => calls.add('forget $token');
  @override
  Future<void> contestNoShow(String groupId) async => calls.add('contest $groupId');
  @override
  Future<void> block(String personId) async => calls.add('block $personId');
  @override
  Future<void> sendReport({
    required String id,
    required String groupId,
    required String reason,
    required String details,
    String? personId,
    String? messageId,
    bool block = false,
  }) async => calls.add('report $groupId $personId $messageId');
}

Me me({bool onBreak = false, bool suspended = false, DateTime? pausedUntil, City? city}) => Me(
      id: 'me',
      firstName: _longName,
      languages: ['fr', 'en'],
      interests: ['coffee'],
      womenOnly: false,
      onBreak: onBreak,
      suspended: suspended,
      pausedUntil: pausedUntil,
      university: 'Université Sainte-Anne',
      city: city ?? City(id: 'montreal', name: 'Montréal', open: true, waiting: 0, needed: 60),
    );

/// Days are in January 2027, on Montréal's clock.
CityTime at(int day, int hour) => CityTime(DateTime.utc(2027, 1, day, hour + 5), -300);

Slot slot(String id, int day, {bool open = true, ChoiceStatus? status}) => Slot(
      id: id,
      startsAt: at(day, 17),
      endsAt: at(day, 19),
      closesAt: at(day - 3, 20),
      open: open,
      status: status,
      activities: const ['coffee'],
    );

final people = [
  Member(id: 'me', firstName: _longName, university: 'Université Sainte-Anne'),
  Member(id: 'a', firstName: 'Bartholomé-Alexandre', university: 'Université de l’Ontario français'),
  Member(id: 'b', firstName: 'Li', university: 'McGill'),
  Member(id: 'c', firstName: 'Noé', university: 'UdeM'),
  Member(id: 'd', firstName: 'Aïcha', university: 'Concordia'),
  Member(id: 'e', firstName: 'Zoé', university: 'ÉTS'),
];

Group group(
  int day,
  GroupStatus status,
  SeatStatus seat, {
  String? id,
  List<Member>? members,
  bool returning = false,
  bool contested = false,
}) =>
    Group(
      id: id ?? 'g$day',
      status: status,
      mySeat: seat,
      startsAt: at(day, 17),
      endsAt: at(day, 19),
      respondBy: at(day - 2, 12),
      reconfirmFrom: at(day - 1, 0),
      reconfirmBy: at(day - 1, 20),
      language: 'fr',
      areaFr: 'Un café près de la station Université-de-Montréal',
      areaEn: 'A café near Université-de-Montréal station',
      members: members ?? people,
      returning: returning,
      contested: contested,
      mutual: returning ? ['Bartholomé-Alexandre', 'Li'] : const [],
      place: seat == SeatStatus.confirmed
          ? Place(
              name: 'Café de l’Exemple très long du quartier',
              address: '12345, boulevard de l’Exemple Ouest, Montréal',
              landmarkFr: 'La table est au fond, à côté de la fenêtre.',
              landmarkEn: 'The table is at the back, next to the window.')
          : null,
    );

/// Every situation a person can be in, with the tab where it shows.
final situations = <String, (int, String Function(L10n), void Function(FakeBackend))>{
  'week': (0, (l) => l.weekTitle, (_) {}),
  'week with all kinds of times': (
    0,
    (l) => l.weekTitle,
    (b) => b.slots = [
          slot('1', 7, open: false, status: ChoiceStatus.matched),
          slot('2', 9, open: false, status: ChoiceStatus.standby),
          slot('3', 10, open: false, status: ChoiceStatus.unmatched),
          slot('4', 11, open: false),
          slot('5', 14),
        ]
  ),
  'week noted': (0, (l) => l.notedTitle, (b) => b.slots = [slot('1', 7, status: ChoiceStatus.open)]),
  'week empty': (0, (l) => l.weekEmptyTitle, (b) => b.slots = []),
  'week paused': (0, (l) => l.pausedTitle, (b) => b.person = me(pausedUntil: DateTime.utc(2027, 2, 1))),
  'on a break': (0, (l) => l.pausedNow, (b) => b.person = me(onBreak: true)),
  'suspended': (0, (l) => l.suspendedTitle, (b) => b.person = me(suspended: true)),
  'city not open': (
    0,
    (l) => l.cityTitle('Trois-Rivières'),
    (b) => b.person = me(city: City(id: 'trois-rivieres', name: 'Trois-Rivières', open: false, waiting: 59, needed: 60))
  ),
  'no group yet': (1, (l) => l.notYetTitle, (_) {}),
  'no group found': (
    1, (l) => l.noGroupTitle, (b) => b.slots = [slot('1', 7, open: false, status: ChoiceStatus.unmatched)]),
  'invited': (1, (l) => l.coming, (b) => b.list = [group(7, GroupStatus.inviting, SeatStatus.invited)]),
  'invited again': (
    1,
    (l) => l.againTitle,
    (b) => b.list = [group(7, GroupStatus.inviting, SeatStatus.invited, returning: true)]
  ),
  'standby': (1, (l) => l.standbyTitle, (b) => b.list = [group(7, GroupStatus.confirmed, SeatStatus.standby)]),
  'confirmed, group not full': (
    1, (l) => l.chatOpensAtFour, (b) => b.list = [group(7, GroupStatus.inviting, SeatStatus.confirmed)]),
  'confirmed': (1, (l) => l.openChat, (b) => b.list = [group(7, GroupStatus.confirmed, SeatStatus.confirmed)]),
  'tomorrow': (1, (l) => l.stillComing, (b) => b.list = [group(5, GroupStatus.confirmed, SeatStatus.confirmed)]),
  'today': (1, (l) => l.todayTitle, (b) => b.list = [group(4, GroupStatus.confirmed, SeatStatus.confirmed)]),
  'two groups': (
    1,
    (l) => l.openChat,
    (b) => b.list = [
          group(14, GroupStatus.inviting, SeatStatus.invited),
          group(7, GroupStatus.confirmed, SeatStatus.confirmed),
        ]
  ),
  'expired': (
    1, (l) => l.expiredTitle, (b) => b.list = [group(7, GroupStatus.inviting, SeatStatus.expired, members: [])]),
  'left': (
    1, (l) => l.declinedTitle, (b) => b.list = [group(7, GroupStatus.confirmed, SeatStatus.cancelled, members: [])]),
  'group cancelled': (
    1, (l) => l.cancelledBody, (b) => b.list = [group(7, GroupStatus.cancelled, SeatStatus.confirmed)]),
  'feedback': (1, (l) => l.howWasIt, (b) => b.list = [group(3, GroupStatus.completed, SeatStatus.attended)]),
  'profile': (2, (l) => l.deleteAccount, (_) {}),
  'profile, city with a long name': (
    2,
    (l) => l.city,
    (b) => b.person =
        me(city: City(id: 'pointe-de-leglise', name: 'Pointe-de-l’Église', open: false, waiting: 1, needed: 60))
  ),
};

void main() {
  late AppState state;

  // The test font is much wider than the real ones.
  setUpAll(() async {
    for (final (family, files) in [
      ('Bricolage Grotesque', ['BricolageGrotesque_700Bold']),
      ('Inter', ['Inter_400Regular', 'Inter_600SemiBold', 'Inter_700Bold']),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('fonts/$file.ttf'));
      }
      await loader.load();
    }
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pumpAndSettle();
  }

  Future<L10n> launch(
    WidgetTester tester,
    FakeBackend backend, {
    int tab = 1,
    String locale = 'fr',
    Size size = const Size(390, 844),
    double scale = 1,
    bool light = false,
    bool demo = false,
  }) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final prefs = await SharedPreferences.getInstance();
    state = AppState(backend, prefs, openDemo: demo ? ({required inside}) => openDemo(prefs, inside: inside) : null);
    if (light) state.setTheme(ThemeMode.light);
    await tester.pumpWidget(CampusApp(state: state));
    unawaited(state.start());
    await settle(tester);
    final l = lookupL10n(Locale(locale));
    await tester.tap(find.text([l.tabWeek, l.tabGroup, l.tabProfile][tab]).last);
    await settle(tester);
    return l;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await settle(tester);
  }

  // Text that does not fit fails the test by itself.
  for (final MapEntry(key: name, value: (tab, title, arrange)) in situations.entries) {
    testWidgets('fits: $name', (tester) async {
      for (final locale in ['fr', 'en']) {
        for (final (size, scale) in [
          (const Size(390, 844), 1.0),
          (const Size(320, 568), 1.0),
          (const Size(320, 568), 2.0),
          (const Size(844, 390), 1.0),
        ]) {
          await tester.pumpWidget(const SizedBox());
          final backend = FakeBackend();
          arrange(backend);
          final l = await launch(
            tester, backend, tab: tab, locale: locale, size: size, scale: scale, light: locale == 'en');
          expect(find.textContaining(title(l)), findsWidgets, reason: '$locale $size $scale');
          expect(tester.takeException()?.toString(), isNull, reason: '$locale $size $scale');
        }
      }
    });
  }

  testWidgets('a pause after two absences says so', (tester) async {
    final l = await launch(tester, FakeBackend()..person = me(pausedUntil: DateTime.utc(2027, 2, 1, 17)), tab: 0);
    expect(find.text(l.pausedTitle), findsOneWidget);
    expect(find.textContaining('1er février'), findsOneWidget);
  });

  testWidgets('a day that comes twice shows its number', (tester) async {
    final backend = FakeBackend()..slots = [slot('1', 7), slot('2', 9), slot('3', 14)];
    await launch(tester, backend, tab: 0);
    expect(find.text('Jeudi 7'), findsOneWidget);
    expect(find.text('Jeudi 14'), findsOneWidget);
    expect(find.text('Samedi'), findsOneWidget);
  });

  testWidgets('saying that nobody came has to be meant', (tester) async {
    final l = await launch(
      tester, FakeBackend()..list = [group(3, GroupStatus.completed, SeatStatus.attended)]);
    await tap(tester, l.answerNow);
    expect(find.text(l.nobodyCame), findsOneWidget);
    expect(find.text(l.continueLabel), findsNothing);
    await tap(tester, 'Li');
    expect(find.text(l.nobodyCame), findsNothing);
    expect(find.text(l.continueLabel), findsOneWidget);
  });

  testWidgets('someone who joins during the chat gets their name', (tester) async {
    final backend = FakeBackend()
      ..list = [group(7, GroupStatus.confirmed, SeatStatus.confirmed, members: people.sublist(0, 5))]
      ..chat = [Message(id: 'm', from: 'e', body: 'Allo!', sentAt: FakeBackend.time)];
    final l = await launch(tester, backend);
    backend.list = [group(7, GroupStatus.confirmed, SeatStatus.confirmed)];
    await tap(tester, l.openChat);
    expect(find.textContaining('Zoé'), findsWidgets);
  });

  testWidgets('someone who left can still be reported and blocked, and is asked about once', (tester) async {
    final backend = FakeBackend()
      ..list = [group(7, GroupStatus.confirmed, SeatStatus.confirmed)]
      ..chat = [Message(id: 'm', from: 'gone', body: 'Allo!', sentAt: FakeBackend.time)];
    final l = await launch(tester, backend);
    final before = backend.groupLoads;
    await tap(tester, l.openChat);
    expect(backend.groupLoads, before + 1);
    await tester.longPress(find.text('Allo!'));
    await settle(tester);
    await tap(tester, l.reportMessage);
    await tap(tester, l.harassment);
    await tap(tester, l.sendReport);
    expect(backend.calls, ['report g7 gone m']);
    await tap(tester, l.done);
    await tap(tester, l.openChat);
    await tester.longPress(find.text('Allo!'));
    await settle(tester);
    await tap(tester, l.blockName(l.someoneWhoLeft));
    await tap(tester, l.block);
    expect(backend.calls.last, 'block gone');
  });

  testWidgets('the message menu fits on a small phone with large text', (tester) async {
    final backend = FakeBackend()
      ..list = [group(7, GroupStatus.confirmed, SeatStatus.confirmed)]
      ..chat = [Message(id: 'm', from: 'a', body: 'Allo!', sentAt: FakeBackend.time)];
    final l = await launch(tester, backend, size: const Size(320, 568), scale: 2);
    await tap(tester, l.openChat);
    await tester.longPress(find.text('Allo!'));
    await settle(tester);
    await tap(tester, l.blockName('Bartholomé-Alexandre'));
    await tap(tester, l.block);
    expect(backend.calls, ['block a']);
  });

  test('French dates', () {
    final l = lookupL10n(const Locale('fr'));
    expect(l.date(DateTime(2027, 2, 1)), '1er février');
    expect(l.date(DateTime(2027, 2, 11)), '11 février');
    expect(l.dayAndDate(at(21, 17)), 'Jeudi 21 janvier');
  });

  testWidgets('a problem can be reported after leaving the group', (tester) async {
    final backend = FakeBackend()
      ..list = [group(7, GroupStatus.confirmed, SeatStatus.cancelled, members: [])];
    final l = await launch(tester, backend);
    await tap(tester, l.reportProblem);
    await tap(tester, l.harassment);
    expect(find.text(l.aboutWho), findsNothing);
    await tap(tester, l.sendReport);
    expect(backend.calls, ['report g7 null null']);
    expect(find.text(l.leaveGroup), findsNothing);
  });

  testWidgets('an absence can be contested from past meetups', (tester) async {
    final backend = FakeBackend()..list = [group(3, GroupStatus.completed, SeatStatus.noShow)];
    final l = await launch(tester, backend, tab: 2, size: const Size(320, 568), scale: 2);
    await tap(tester, l.pastMeetups);
    expect(find.text(l.markedAbsent), findsOneWidget);
    await tap(tester, l.contest);
    expect(backend.calls, ['contest g3']);
  });

  testWidgets('a person waiting for their groups cannot change city yet', (tester) async {
    final l = await launch(tester, FakeBackend(), tab: 2, size: const Size(320, 568), scale: 2);
    await tap(tester, l.city);
    await tap(tester, 'Rouyn-Noranda');
    expect(find.text(l.cityBusy), findsOneWidget);
  });

  testWidgets('the link in a sign-in email opens the app signed in', (tester) async {
    final backend = FakeBackend();
    final l = await launch(tester, backend, tab: 2);
    await tap(tester, l.signOut);
    expect(find.text(l.welcomeTitle), findsOneWidget);
    backend.linkOpened.add(null);
    await tester.pumpAndSettle();
    expect(find.text(l.welcomeTitle), findsNothing);
  });

  testWidgets('the reviewers’ address opens the demo, without a word to the server', (tester) async {
    for (final newAccount in [true, false]) {
      final server = FakeBackend();
      final l = await launch(tester, server, tab: 2, demo: true);
      await tap(tester, l.signOut);
      await tap(tester, newAccount ? l.start : l.haveAccount);
      await tester.enterText(find.byType(TextField), ' Review@quintette.example ');
      await tap(tester, l.continueLabel);
      expect(find.text('${l.demoNotice} ${l.demoCode}'), findsOneWidget);
      expect(find.text(l.welcomeTitle), findsOneWidget);
      expect(server.calls, isEmpty);
      expect(tester.widget<CampusApp>(find.byType(CampusApp)).state.backend, isA<DemoBackend>());
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('while sign-ups are closed, the first screen says so and offers the demo', (tester) async {
    for (final locale in ['fr', 'en']) {
      for (final (size, scale) in [
        (const Size(390, 844), 1.0),
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 2.0),
        (const Size(1440, 900), 1.0),
      ]) {
        final server = FakeBackend()..open = false;
        final l = await launch(tester, server, tab: 2, demo: true, locale: locale, size: size, scale: scale);
        await tap(tester, l.signOut);
        expect(find.text(l.signupsNotOpen), findsOneWidget);
        expect(find.text(l.start), findsNothing);
        expect(find.text(l.haveAccount), findsOneWidget);
        expect(tester.takeException()?.toString(), isNull, reason: '$locale $size $scale');
        await tap(tester, l.tryDemo);
        expect(tester.widget<CampusApp>(find.byType(CampusApp)).state.backend, isA<DemoBackend>());
        expect(find.text(l.tabGroup), findsOneWidget);
        expect(find.text(l.demoNext), findsOneWidget);
        expect(tester.takeException()?.toString(), isNull, reason: '$locale $size $scale');
        expect(server.calls, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('without an answer about sign-ups, the first screen stays as it was', (tester) async {
    final server = FakeBackend();
    final l = await launch(tester, server, tab: 2, demo: true);
    server.offline = true;
    await tap(tester, l.signOut);
    expect(find.text(l.start), findsOneWidget);
    expect(find.text(l.tryDemo), findsNothing);
  });

  testWidgets('any other address, or an app without a demo, asks the server', (tester) async {
    for (final (demo, email) in [(true, 'review@quintette.example.com'), (false, reviewEmail)]) {
      final server = FakeBackend();
      final l = await launch(tester, server, tab: 2, demo: demo);
      await tap(tester, l.signOut);
      await tap(tester, l.start);
      await tester.enterText(find.byType(TextField), email);
      await tap(tester, l.continueLabel);
      expect(server.calls, ['check $email']);
      expect(find.text(l.emailUnknown), findsOneWidget);
      expect(find.textContaining(l.demoNotice), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('signing out works without a connection', (tester) async {
    final backend = FakeBackend();
    final l = await launch(tester, backend, tab: 2);
    backend.offline = true;
    await tap(tester, l.signOut);
    expect(find.text(l.welcomeTitle), findsOneWidget);
    expect(state.stage, Stage.signedOut);
  });

  testWidgets('a suspended person is told what stays after deleting', (tester) async {
    for (final suspended in [true, false]) {
      final backend = FakeBackend()..person = me(suspended: suspended);
      final l = await launch(tester, backend, tab: 2, size: const Size(320, 568), scale: 2);
      await tap(tester, l.deleteAccount);
      expect(find.text(l.deleteSuspended), suspended ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a lost connection keeps what is on the screen', (tester) async {
    final backend = FakeBackend()..list = [group(7, GroupStatus.confirmed, SeatStatus.confirmed)];
    final l = await launch(tester, backend);
    backend.offline = true;
    await state.refresh();
    await settle(tester);
    expect(find.text(l.openChat), findsOneWidget);
  });

  testWidgets('settings lists fit with long names and answers', (tester) async {
    final backend = FakeBackend()
      ..reports = [
        for (final s in ReportStatus.values)
          Report(id: s.name, reason: 'harassment', status: s, reply: s == ReportStatus.closed ? 'Merci. ' * 60 : ''),
      ];
    final l = await launch(tester, backend, tab: 2, size: const Size(320, 568), scale: 2, locale: 'en');
    for (final row in [l.blockedPeople, l.myReports, l.privacy, l.deleteAccount]) {
      await tap(tester, row);
      await tester.tap(find.byTooltip(l.back));
      await settle(tester);
    }
    expect(find.byType(LinkRow), findsWidgets);
  });

  tests.group('iPhone notifications', () {
    late List<String> asked;
    late String permission;
    int? launchTab;
    const channel = MethodChannel('quintette/notifications');

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      asked = [];
      permission = 'unasked';
      launchTab = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call.method);
        switch (call.method) {
          case 'request':
            permission = permission == 'unasked' ? 'allowed' : permission;
            return permission;
          case 'status':
            return permission;
          case 'register':
            return 'abc';
          case 'launchTab':
            final tab = launchTab;
            launchTab = null;
            return tab;
        }
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    // The override must be gone before the test ends, not in tearDown.
    void iPhoneTest(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (tester) async {
          try {
            await body(tester);
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        });

    iPhoneTest('are proposed while waiting for a group, once', (tester) async {
      final backend = FakeBackend()..slots = [slot('thu', 7, status: ChoiceStatus.open)];
      final l = await launch(tester, backend, tab: 0, size: const Size(320, 568), scale: 2);
      expect(asked, isNot(contains('request')));
      await tap(tester, l.notifyMe);
      expect(backend.calls, ['save abc true']);
      expect(find.text(l.notifyMe), findsNothing);
    });

    iPhoneTest('can be changed in the settings', (tester) async {
      final backend = FakeBackend();
      final l = await launch(tester, backend, tab: 2, size: const Size(320, 568), scale: 2);
      await tap(tester, l.notifications);
      await tap(tester, l.notificationsOn);
      await tap(tester, l.notificationsMessages);
      await tap(tester, l.notificationsOff);
      expect(backend.calls, ['save abc true', 'save abc false', 'forget abc']);
      expect(asked.last, 'unregister');
      expect(find.text(l.notificationsMessages), findsNothing);
    });

    iPhoneTest('refused in the phone lead to its settings', (tester) async {
      permission = 'refused';
      final backend = FakeBackend();
      final l = await launch(tester, backend, tab: 2, size: const Size(320, 568), scale: 2);
      await tap(tester, l.notifications);
      expect(find.text(l.openPhoneSettings), findsNothing);
      await tap(tester, l.notificationsOn);
      expect(find.text(l.notificationsRefused), findsOneWidget);
      await tap(tester, l.openPhoneSettings);
      expect(asked.last, 'openSettings');
      expect(backend.calls, isEmpty);
    });

    iPhoneTest('open their tab when tapped, and stop after signing out', (tester) async {
      final backend = FakeBackend();
      final l = await launch(tester, backend, tab: 0);
      launchTab = 2;
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name, const StandardMethodCodec().encodeMethodCall(const MethodCall('opened')), (_) {});
      await settle(tester);
      expect(find.text(l.signOut), findsOneWidget);
      await tap(tester, l.signOut);
      expect(asked.last, 'unregister');
    });
  });
}
