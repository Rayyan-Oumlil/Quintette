import 'dart:async';

import 'package:campus_meetups/app.dart';
import 'package:campus_meetups/app_state.dart';
import 'package:campus_meetups/data/backend.dart';
import 'package:campus_meetups/data/demo_backend.dart';
import 'package:campus_meetups/data/models.dart';
import 'package:campus_meetups/l10n/l10n.dart';
import 'package:campus_meetups/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Drives the app as a person would, by the words on the screen.
class Robot {
  Robot(this.tester, this.l);

  final WidgetTester tester;
  final L10n l;
  final demo = DemoBackend();
  late AppState state;

  Future<void> launch({String locale = 'fr', Size size = const Size(390, 844), double textScale = 1}) async {
    SharedPreferences.setMockInitialValues({'locale': locale});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    state = AppState(demo, await SharedPreferences.getInstance());
    await tester.pumpWidget(CampusApp(state: state));
    unawaited(state.start());
    await settle();
  }

  /// The demo answers after a short delay, a few calls in a row.
  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(String label) async {
    final finder = find.text(label).last;
    await tester.ensureVisible(finder);
    await settle();
    await tester.tap(finder);
    await settle();
  }

  Future<void> type(String text, {int field = 0}) async {
    await tester.enterText(find.byType(TextField).at(field), text);
    await settle();
  }

  void sees(String text) => expect(find.textContaining(text), findsWidgets);
  void doesNotSee(String text) => expect(find.textContaining(text), findsNothing);

  Future<void> signUp({String email = 'camille@uqam.ca'}) async {
    await tap(l.start);
    await type(email);
    await tap(l.continueLabel);
    sees(l.consentTitle);
    for (final box in [l.consentAge, l.consentStudent, l.consentTerms, l.consentMatching]) {
      await tap(box);
    }
    await tap(l.sendCode);
    await type(DemoBackend.code);
    sees(l.nameTitle);
    await type('Camille');
    await tap(l.langFr);
    await tap(l.continueLabel);
    await tap(l.coffee);
    await tap(l.continueLabel);
    await tap(l.finish);
  }

  Future<void> advance() => tap(l.demoNext);

  Future<void> toInvitation() async {
    await signUp();
    await advance();
    await tap(l.tabGroup);
  }

  /// From the invitation to a confirmed seat.
  Future<void> toChat() async {
    await toInvitation();
    await tap(l.coming);
    await tap(l.openChat);
  }
}

void main() {
  final fr = lookupL10n(const Locale('fr'));
  final en = lookupL10n(const Locale('en'));

  // The main path in both languages, on a small phone, and with large text.
  for (final (name, locale, size, scale) in [
    ('French', 'fr', const Size(390, 844), 1.0),
    ('English', 'en', const Size(390, 844), 1.0),
    ('French on a small phone', 'fr', const Size(320, 568), 1.0),
    ('French with text at 200%', 'fr', const Size(390, 844), 2.0),
  ]) {
    testWidgets('sign-up to meeting again: $name', (tester) async {
      final l = locale == 'fr' ? fr : en;
      final r = Robot(tester, l);
      await r.launch(locale: locale, size: size, textScale: scale);
      await r.signUp();
      r.sees(l.weekTitle);
      await r.tap(locale == 'fr' ? 'Jeudi' : 'Thursday');
      await r.tap(l.coffee);
      await r.tap(l.saveSpot);
      r.sees(l.notedTitle);
      r.sees(l.notedBody(locale == 'fr' ? 'jeudi' : 'Thursday'));

      await r.advance();
      await r.tap(l.tabGroup);
      r.sees('Mateo');
      r.sees(locale == 'fr' ? 'mardi midi' : 'Tuesday noon');
      r.doesNotSee('Café Exemple');
      await r.tap(l.coming);
      r.sees('Café Exemple');

      await r.tap(l.openChat);
      r.sees('zéro café');
      await r.type('À jeudi!');
      await tester.tap(find.byTooltip(l.send));
      await r.settle();
      r.sees('À jeudi!');
      await tester.tap(find.byTooltip(l.back));
      await r.settle();

      await r.advance();
      r.sees(l.tomorrowTitle);
      await r.tap(l.stillComing);
      r.doesNotSee(l.stillComing);
      await r.advance();
      r.sees(l.nowTitle);
      await r.tap(l.openCards);
      for (var i = 0; i < 4; i++) {
        await r.tap(l.nextCard);
      }
      await r.tap(l.done);

      await r.advance();
      await r.tap(l.answerNow);
      await r.tap('Inès');
      await r.tap('Aiko');
      await r.tap(l.continueLabel);
      r.doesNotSee('Samuel');
      await r.tap('Inès');
      await r.tap(l.continueLabel);
      await r.tap(l.send);
      r.sees(l.feedbackSent);
      await r.tap(l.done);

      await r.advance();
      r.sees(l.againMutual('Inès'));
    });
  }

  testWidgets('every settings screen fits, in light mode with large text', (tester) async {
    final r = Robot(tester, fr);
    await r.launch(size: const Size(320, 568), textScale: 1.6);
    await r.signUp();
    await r.tap(fr.tabProfile);
    await r.tap(fr.appearance);
    await r.tap(fr.light);
    expect(r.state.themeMode, ThemeMode.light);
    await tester.tap(find.byTooltip(fr.back));
    await r.settle();
    for (final row in [
      fr.settingsProfile, fr.appLanguage, fr.emailReminders, fr.pastMeetups, fr.takeBreak, fr.blockedPeople, fr.myReports,
      fr.privacy, fr.deleteAccount,
    ]) {
      await r.tap(row);
      await tester.tap(find.byTooltip(fr.back));
      await r.settle();
    }
  });

  testWidgets('consents start unticked and all four are needed', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.tap(fr.start);
    await r.type('camille@uqam.ca');
    await r.tap(fr.continueLabel);
    for (final box in tester.widgetList<CheckRow>(find.byType(CheckRow))) {
      expect(box.value, isFalse);
    }
    AppButton button() => tester.widget(find.widgetWithText(AppButton, fr.sendCode));
    await r.tap(fr.consentAge);
    await r.tap(fr.consentStudent);
    await r.tap(fr.consentTerms);
    expect(button().onPressed, isNull);
    await r.tap(fr.consentMatching);
    expect(button().onPressed, isNotNull);
  });

  testWidgets('an unknown email can ask for a check, and a wrong code says so', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.tap(fr.start);
    await r.type('alex');
    await r.tap(fr.continueLabel);
    r.sees(fr.emailInvalid);
    await r.type('alex@gmail.com');
    await r.tap(fr.continueLabel);
    r.sees(fr.emailUnknown);
    await r.tap(fr.askCheck);
    await r.type('Mon école', field: 1);
    await r.tap(fr.askCheck);
    r.sees(fr.helpSentTitle);
    await r.tap(fr.done);
    await r.tap(fr.haveAccount);
    await r.type('alex@uqam.ca');
    await r.tap(fr.continueLabel);
    await r.type('000000');
    r.sees(fr.codeWrong);
  });

  testWidgets('women-only needs its own consent', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.signUp();
    await r.tap(fr.tabProfile);
    await r.tap(fr.settingsProfile);
    await r.tap(fr.continueLabel);
    await r.tap(fr.continueLabel);
    await r.tap(fr.womenOnly);
    AppButton save() => tester.widget(find.widgetWithText(AppButton, fr.save));
    expect(save().onPressed, isNull);
    await r.tap(fr.womenOnlyConsent);
    await r.tap(fr.save);
    expect(r.state.me!.womenOnly, isTrue);
  });

  testWidgets('a city that is not open shows its true count', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.signUp(email: 'sam@dal.ca');
    r.sees(fr.cityTitle('Halifax'));
    r.sees(fr.cityCount(23, 60));
  });

  testWidgets('someone in a city that is not open can move to one that is', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.signUp(email: 'sam@dal.ca');
    await r.tap(fr.changeCity);
    await tester.enterText(find.byType(TextField), 'montreal');
    await tester.pumpAndSettle();
    r.doesNotSee('Sherbrooke');
    await r.tap('Montréal');
    r.sees(fr.weekTitle);
    expect(r.state.me!.city.id, 'montreal');
    expect(r.state.me!.university, 'Dalhousie');
  });

  testWidgets('a failed answer keeps the invitation and can be retried', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.toInvitation();
    r.demo.failNext = 'offline';
    await r.tap(fr.coming);
    r.sees(fr.offline);
    await r.tap(fr.coming);
    r.doesNotSee(fr.offline);
    r.sees('Café Exemple');
  });

  testWidgets('a message that fails can be sent again, once', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.toChat();
    r.demo.failNext = 'offline';
    await r.type('Allo');
    await tester.tap(find.byTooltip(fr.send));
    await r.settle();
    await r.tap(fr.notSentRetry);
    r.doesNotSee(fr.notSentRetry);
    expect(find.text('Allo'), findsOneWidget);
  });

  testWidgets('reporting and blocking from a message leaves the group', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.toChat();
    await tester.longPress(find.textContaining('zéro café'));
    await r.settle();
    await r.tap(fr.reportMessage);
    r.sees(fr.danger);
    await r.tap(fr.harassment);
    r.demo.failNext = 'offline';
    await r.type('Voir le message');
    await r.tap(fr.alsoBlock('Mateo'));
    await r.tap(fr.sendReport);
    r.sees(fr.offline);
    r.sees('Voir le message');
    await r.tap(fr.sendReport);
    r.sees(fr.reportSentTitle);
    await r.tap(fr.done);
    r.sees(fr.declinedTitle);
    expect((await tester.runAsync(r.demo.getReports))!.length, 1);
    expect((await tester.runAsync(r.demo.getBlocked))!.single.firstName, 'Mateo');
  });

  testWidgets('email reminders can be turned off and stay off', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.signUp();
    await r.tap(fr.tabProfile);
    await r.tap(fr.emailReminders);
    await r.tap(fr.emailRemindersOff);
    await tester.tap(find.byTooltip(fr.back));
    await r.settle();
    r.sees(fr.emailRemindersOff);
    expect((await tester.runAsync(r.demo.getMe))!.emailReminders, isFalse);
  });

  testWidgets('deleting the account needs a tick and goes back to the start', (tester) async {
    final r = Robot(tester, fr);
    await r.launch();
    await r.signUp();
    await r.tap(fr.tabProfile);
    await r.tap(fr.deleteAccount);
    await r.tap(fr.deleteAccount);
    expect(r.state.stage, Stage.ready);
    await r.tap(fr.deleteConfirm);
    await r.tap(fr.deleteAccount);
    r.sees(fr.welcomeTitle);
  });

  test('times read the same on any phone', () {
    final slot = Slot.fromJson({
      'id': 'a', 'starts_at': '2027-01-21T22:30:00+00:00', 'ends_at': '2027-01-22T00:30:00+00:00',
      'closes_at': '2027-01-18T01:00:00+00:00', 'offset_min': -300, 'open': true, 'status': null, 'activities': <String>[],
    });
    expect(slot.startsAt.local.hour, 17);
    expect(slot.closesAt.local.weekday, DateTime.sunday);
  });

  test('ids are valid and different', () {
    final a = newId();
    expect(a, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(a, isNot(newId()));
  });
}
