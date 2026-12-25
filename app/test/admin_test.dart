import 'package:campus_meetups/admin/app.dart';
import 'package:campus_meetups/admin/backend.dart';
import 'package:campus_meetups/admin/demo_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime.utc(2026, 7, 14, 16);

Future<DemoAdminBackend> _launch(
  WidgetTester tester, {
  Access state = Access.open,
  Size size = const Size(1280, 1000),
  double textScale = 1,
  String? failure,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final backend = DemoAdminBackend(now: () => _now, state: state);
  await tester.pumpWidget(AdminApp(backend: backend, now: () => _now));
  await tester.pump(const Duration(milliseconds: 300));
  backend.failure = failure;
  await _settle(tester);
  return backend;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _tap(WidgetTester tester, String label, {int at = 0}) async {
  final finder = find.text(label).at(at);
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  testWidgets('email code, then a second step, then the page', (tester) async {
    await _launch(tester, state: Access.signIn);
    await tester.enterText(find.byType(TextField), 'equipe@example.com');
    await _tap(tester, 'Envoyer le code');
    await tester.enterText(find.byType(TextField), '000000');
    await _tap(tester, 'Continuer');
    expect(find.textContaining('n’est pas bon'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await _tap(tester, 'Continuer');
    expect(find.text('DEMODEMODEMODEMO'), findsOneWidget);
    expect(find.text('Groupes à approuver'), findsNothing);
    await tester.enterText(find.byType(TextField), '000000');
    await _tap(tester, 'Entrer');
    expect(find.textContaining('celui que ton app affiche'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await _tap(tester, 'Entrer');
    expect(find.text('Groupes à approuver'), findsOneWidget);
  });

  testWidgets('someone who is not on the team is refused', (tester) async {
    await _launch(tester, state: Access.refused);
    expect(find.text('Ce compte n’a pas accès'), findsOneWidget);
  });

  testWidgets('approve a group, and refuse one after a second question', (tester) async {
    final backend = await _launch(tester);
    expect(find.text('3 en attente'), findsOneWidget);
    await _tap(tester, 'Approuver');
    expect(backend.actions, ['approve g1 p1']);

    // The last group has no suggested place, so it cannot be approved yet.
    await _tap(tester, 'Approuver', at: 1);
    expect(backend.actions, hasLength(1));

    await _tap(tester, 'Refuser');
    await _tap(tester, 'Annuler');
    expect(backend.actions, hasLength(1));
    await _tap(tester, 'Refuser');
    await _tap(tester, 'Refuser le groupe');
    expect(backend.actions.last, 'refuse g2');
    expect(find.text('1 en attente'), findsOneWidget);
  });

  testWidgets('the most urgent report comes first and gets a reply', (tester) async {
    final backend = await _launch(tester);
    final order = [for (final t in ['Haute', 'Moyenne', 'Basse']) tester.getTopLeft(find.text(t)).dy];
    expect(order, [...order]..sort());

    await _tap(tester, 'Ouvrir');
    expect(find.text('Je sais où tu étudies.'), findsOneWidget);
    await _tap(tester, 'Répondre et fermer');
    expect(find.textContaining('Écris d’abord une réponse'), findsOneWidget);
    await _tap(tester, 'Suspendre Tom');
    await _tap(tester, 'Suspendre');
    expect(find.text('Lever la suspension'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Merci. On a suspendu cette personne.');
    await _tap(tester, 'Répondre et fermer');
    expect(backend.actions, ['suspend r1 true', 'close r1 Merci. On a suspendu cette personne.']);
    expect(find.text('Haute'), findsNothing);
  });

  testWidgets('a failed reply keeps what was written', (tester) async {
    final backend = await _launch(tester);
    await _tap(tester, 'Ouvrir');
    await tester.enterText(find.byType(TextField), 'On regarde.');
    backend.failure = 'offline';
    await _tap(tester, 'Répondre, garder ouvert');
    expect(find.text('On regarde.'), findsOneWidget);
    backend.failure = null;
    await _tap(tester, 'Répondre, garder ouvert');
    expect(backend.actions, ['reply r1 On regarde.']);
  });

  testWidgets('hidden messages, sign-up requests and places', (tester) async {
    final backend = await _launch(tester);
    await _tap(tester, 'Laisser masqué');
    await _tap(tester, 'Répondu, effacer');
    expect(find.text('Messages masqués'), findsNothing);
    expect(find.text('Demandes d’inscription'), findsNothing);
    expect(find.text('À revérifier'), findsOneWidget);
    await _tap(tester, 'Modifier', at: 2);
    await _tap(tester, 'Quelqu’un de l’équipe vient de visiter ce lieu');
    await _tap(tester, 'Enregistrer');
    expect(backend.actions, ['message m1 false', 'request s1', 'place p3 Parc Exemple']);
    expect(find.text('À revérifier'), findsNothing);

    await _tap(tester, 'Ajouter un lieu');
    await _tap(tester, 'Enregistrer');
    expect(find.textContaining('Il manque'), findsOneWidget);
  });

  testWidgets('a failed load says that reports may be urgent', (tester) async {
    final backend = await _launch(tester, failure: 'offline');
    expect(find.textContaining('Il peut y en avoir d’urgents'), findsOneWidget);
    backend.failure = null;
    await _tap(tester, 'Réessayer');
    expect(find.text('Groupes à approuver'), findsOneWidget);
  });

  testWidgets('says when emails do not go out', (tester) async {
    final backend = await _launch(tester);
    expect(find.textContaining('Courriels en attente'), findsNothing);
    backend.unsentEmails = 4;
    await _tap(tester, 'Actualiser');
    expect(find.textContaining('Courriels en attente: 4'), findsOneWidget);
  });

  testWidgets('fits a phone with large text', (tester) async {
    await _launch(tester, size: const Size(375, 667), textScale: 1.6);
    await _tap(tester, 'Ouvrir');
    await _tap(tester, 'Fermer la fenêtre');
    await _tap(tester, 'Ajouter un lieu');
    expect(find.text('Enregistrer'), findsOneWidget);
  });
}
