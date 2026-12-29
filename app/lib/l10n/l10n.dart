import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'l10n_en.dart';
import 'l10n_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/l10n.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @switchLanguage.
  ///
  /// In fr, this message translates to:
  /// **'English'**
  String get switchLanguage;

  /// No description provided for @switchLanguageLabel.
  ///
  /// In fr, this message translates to:
  /// **'Switch to English'**
  String get switchLanguageLabel;

  /// No description provided for @welcomeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Une place t’attend.'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In fr, this message translates to:
  /// **'Un petit groupe, une heure, un lieu. Tu n’as qu’à venir.'**
  String get welcomeBody;

  /// No description provided for @signupsNotOpen.
  ///
  /// In fr, this message translates to:
  /// **'Un petit groupe, une heure, un lieu. Les inscriptions ne sont pas encore ouvertes, mais tu peux essayer l’app avec des personnes inventées.'**
  String get signupsNotOpen;

  /// No description provided for @tryDemo.
  ///
  /// In fr, this message translates to:
  /// **'Essayer la démo'**
  String get tryDemo;

  /// No description provided for @start.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get start;

  /// No description provided for @haveAccount.
  ///
  /// In fr, this message translates to:
  /// **'J’ai déjà un compte'**
  String get haveAccount;

  /// No description provided for @back.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get back;

  /// No description provided for @stepOf.
  ///
  /// In fr, this message translates to:
  /// **'Étape {n} de {total}'**
  String stepOf(int n, int total);

  /// No description provided for @emailTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ton courriel universitaire'**
  String get emailTitle;

  /// No description provided for @emailBody.
  ///
  /// In fr, this message translates to:
  /// **'Il montre que tu étudies ici. Ton groupe ne le voit jamais.'**
  String get emailBody;

  /// No description provided for @emailLabel.
  ///
  /// In fr, this message translates to:
  /// **'Courriel universitaire'**
  String get emailLabel;

  /// No description provided for @emailHelp.
  ///
  /// In fr, this message translates to:
  /// **'On t’envoie un code à six chiffres.'**
  String get emailHelp;

  /// No description provided for @emailHint.
  ///
  /// In fr, this message translates to:
  /// **'prenom.nom@universite.ca'**
  String get emailHint;

  /// No description provided for @emailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Vérifie ton courriel. Il manque peut-être le @.'**
  String get emailInvalid;

  /// No description provided for @emailUnknown.
  ///
  /// In fr, this message translates to:
  /// **'On ne connaît pas encore cette adresse.'**
  String get emailUnknown;

  /// No description provided for @emailNoAccount.
  ///
  /// In fr, this message translates to:
  /// **'Aucun compte avec ce courriel. Tu peux commencer par « Commencer ».'**
  String get emailNoAccount;

  /// No description provided for @emailSignupsClosed.
  ///
  /// In fr, this message translates to:
  /// **'Les inscriptions ne sont pas encore ouvertes.'**
  String get emailSignupsClosed;

  /// No description provided for @canCheckTitle.
  ///
  /// In fr, this message translates to:
  /// **'On peut vérifier'**
  String get canCheckTitle;

  /// No description provided for @canCheckBody.
  ///
  /// In fr, this message translates to:
  /// **'Dis-nous ton université. Une personne regarde et t’écrit.'**
  String get canCheckBody;

  /// No description provided for @askCheck.
  ///
  /// In fr, this message translates to:
  /// **'Demander une vérification'**
  String get askCheck;

  /// No description provided for @noEmailYet.
  ///
  /// In fr, this message translates to:
  /// **'Je n’ai pas encore ce courriel'**
  String get noEmailYet;

  /// No description provided for @helpNoEmailTitle.
  ///
  /// In fr, this message translates to:
  /// **'On te garde une place'**
  String get helpNoEmailTitle;

  /// No description provided for @helpNoEmailBody.
  ///
  /// In fr, this message translates to:
  /// **'Laisse un autre courriel. On t’écrit pour finir l’inscription quand tu auras celui de ton université.'**
  String get helpNoEmailBody;

  /// No description provided for @yourEmail.
  ///
  /// In fr, this message translates to:
  /// **'Ton courriel'**
  String get yourEmail;

  /// No description provided for @yourUniversity.
  ///
  /// In fr, this message translates to:
  /// **'Ton université'**
  String get yourUniversity;

  /// No description provided for @otherEmailHint.
  ///
  /// In fr, this message translates to:
  /// **'toi@exemple.ca'**
  String get otherEmailHint;

  /// No description provided for @universityHint.
  ///
  /// In fr, this message translates to:
  /// **'Université'**
  String get universityHint;

  /// No description provided for @saveSpot.
  ///
  /// In fr, this message translates to:
  /// **'Garder ma place'**
  String get saveSpot;

  /// No description provided for @helpSentTitle.
  ///
  /// In fr, this message translates to:
  /// **'C’est noté'**
  String get helpSentTitle;

  /// No description provided for @helpSentBody.
  ///
  /// In fr, this message translates to:
  /// **'On t’écrit à cette adresse.'**
  String get helpSentBody;

  /// No description provided for @done.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get done;

  /// No description provided for @continueLabel.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get continueLabel;

  /// No description provided for @consentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Avant de commencer'**
  String get consentTitle;

  /// No description provided for @consentAge.
  ///
  /// In fr, this message translates to:
  /// **'J’ai 18 ans ou plus.'**
  String get consentAge;

  /// No description provided for @consentStudent.
  ///
  /// In fr, this message translates to:
  /// **'J’étudie à l’université en ce moment.'**
  String get consentStudent;

  /// No description provided for @consentTerms.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte les conditions et les règles des groupes.'**
  String get consentTerms;

  /// No description provided for @consentMatching.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte que mon courriel universitaire, mon prénom, mes langues, mes intérêts, ma ville et mes disponibilités servent à former des groupes et à organiser les sorties. Mon groupe voit mon prénom, mon université et mes langues.'**
  String get consentMatching;

  /// No description provided for @consentDelete.
  ///
  /// In fr, this message translates to:
  /// **'Tu peux supprimer ton compte et tes données quand tu veux.'**
  String get consentDelete;

  /// No description provided for @sendCode.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le code'**
  String get sendCode;

  /// No description provided for @codeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Entre ton code'**
  String get codeTitle;

  /// No description provided for @codeBody.
  ///
  /// In fr, this message translates to:
  /// **'On l’a envoyé à {email}.'**
  String codeBody(String email);

  /// No description provided for @codeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Code à six chiffres'**
  String get codeLabel;

  /// No description provided for @codeWrong.
  ///
  /// In fr, this message translates to:
  /// **'Ce code n’est pas bon ou a expiré. Vérifie ton dernier courriel.'**
  String get codeWrong;

  /// No description provided for @verify.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier'**
  String get verify;

  /// No description provided for @resendCode.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code'**
  String get resendCode;

  /// No description provided for @codeResent.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau code envoyé.'**
  String get codeResent;

  /// No description provided for @profileStep.
  ///
  /// In fr, this message translates to:
  /// **'Profil, {n} de 3'**
  String profileStep(int n);

  /// No description provided for @nameTitle.
  ///
  /// In fr, this message translates to:
  /// **'Comment on t’appelle?'**
  String get nameTitle;

  /// No description provided for @firstName.
  ///
  /// In fr, this message translates to:
  /// **'Prénom'**
  String get firstName;

  /// No description provided for @firstNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ton prénom'**
  String get firstNameHint;

  /// No description provided for @firstNameHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ton groupe voit ton prénom et ton université.'**
  String get firstNameHelp;

  /// No description provided for @firstNameInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Écris seulement ton prénom, en lettres.'**
  String get firstNameInvalid;

  /// No description provided for @languagesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Tu parles avec aisance'**
  String get languagesTitle;

  /// No description provided for @languagesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Tout le monde dans ton groupe partage au moins une langue.'**
  String get languagesHelp;

  /// No description provided for @langFr.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get langFr;

  /// No description provided for @langEn.
  ///
  /// In fr, this message translates to:
  /// **'Anglais'**
  String get langEn;

  /// No description provided for @langEs.
  ///
  /// In fr, this message translates to:
  /// **'Espagnol'**
  String get langEs;

  /// No description provided for @langAr.
  ///
  /// In fr, this message translates to:
  /// **'Arabe'**
  String get langAr;

  /// No description provided for @langZh.
  ///
  /// In fr, this message translates to:
  /// **'Mandarin'**
  String get langZh;

  /// No description provided for @interestsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Qu’est-ce qui te plaît?'**
  String get interestsTitle;

  /// No description provided for @interestsBody.
  ///
  /// In fr, this message translates to:
  /// **'Choisis ce que tu veux, même tout.'**
  String get interestsBody;

  /// No description provided for @coffee.
  ///
  /// In fr, this message translates to:
  /// **'Café'**
  String get coffee;

  /// No description provided for @studyFood.
  ///
  /// In fr, this message translates to:
  /// **'Étude et repas'**
  String get studyFood;

  /// No description provided for @boardGames.
  ///
  /// In fr, this message translates to:
  /// **'Jeux de société'**
  String get boardGames;

  /// No description provided for @sports.
  ///
  /// In fr, this message translates to:
  /// **'Sports'**
  String get sports;

  /// No description provided for @exploreCity.
  ///
  /// In fr, this message translates to:
  /// **'Explorer la ville'**
  String get exploreCity;

  /// No description provided for @walk.
  ///
  /// In fr, this message translates to:
  /// **'Marche'**
  String get walk;

  /// No description provided for @groupKindTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quel type de groupe?'**
  String get groupKindTitle;

  /// No description provided for @anyGroup.
  ///
  /// In fr, this message translates to:
  /// **'N’importe quel groupe'**
  String get anyGroup;

  /// No description provided for @anyGroupBody.
  ///
  /// In fr, this message translates to:
  /// **'Le plus de choix possible.'**
  String get anyGroupBody;

  /// No description provided for @womenOnly.
  ///
  /// In fr, this message translates to:
  /// **'Groupe de femmes seulement'**
  String get womenOnly;

  /// No description provided for @womenOnlyBody.
  ///
  /// In fr, this message translates to:
  /// **'Seulement avec des femmes qui ont fait ce choix.'**
  String get womenOnlyBody;

  /// No description provided for @womenOnlyNote.
  ///
  /// In fr, this message translates to:
  /// **'Ce choix n’apparaît jamais dans l’application.'**
  String get womenOnlyNote;

  /// No description provided for @womenOnlyConsent.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte que ce choix serve uniquement à former mes groupes. Les personnes d’un groupe de femmes seulement savent que toutes ont fait ce choix.'**
  String get womenOnlyConsent;

  /// No description provided for @finish.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get finish;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré'**
  String get saved;

  /// No description provided for @tabWeek.
  ///
  /// In fr, this message translates to:
  /// **'Semaine'**
  String get tabWeek;

  /// No description provided for @tabGroup.
  ///
  /// In fr, this message translates to:
  /// **'Groupe'**
  String get tabGroup;

  /// No description provided for @tabProfile.
  ///
  /// In fr, this message translates to:
  /// **'Moi'**
  String get tabProfile;

  /// No description provided for @weekTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quand es-tu libre?'**
  String get weekTitle;

  /// No description provided for @timeRange.
  ///
  /// In fr, this message translates to:
  /// **'{start} à {end}'**
  String timeRange(String start, String end);

  /// No description provided for @closesAt.
  ///
  /// In fr, this message translates to:
  /// **'Ferme {day} à {time}'**
  String closesAt(String day, String time);

  /// No description provided for @slotClosed.
  ///
  /// In fr, this message translates to:
  /// **'Fermé. Les groupes se forment.'**
  String get slotClosed;

  /// No description provided for @slotMatched.
  ///
  /// In fr, this message translates to:
  /// **'Tu as un groupe'**
  String get slotMatched;

  /// No description provided for @slotStandby.
  ///
  /// In fr, this message translates to:
  /// **'Tu es en réserve'**
  String get slotStandby;

  /// No description provided for @slotUnmatched.
  ///
  /// In fr, this message translates to:
  /// **'Pas de groupe cette fois'**
  String get slotUnmatched;

  /// No description provided for @chosen.
  ///
  /// In fr, this message translates to:
  /// **'Choisi'**
  String get chosen;

  /// No description provided for @activityTitle.
  ///
  /// In fr, this message translates to:
  /// **'Envie de quoi?'**
  String get activityTitle;

  /// No description provided for @pickTime.
  ///
  /// In fr, this message translates to:
  /// **'Choisis un moment'**
  String get pickTime;

  /// No description provided for @notedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ta place est gardée'**
  String get notedTitle;

  /// No description provided for @twoDays.
  ///
  /// In fr, this message translates to:
  /// **'{a} et {b}'**
  String twoDays(String a, String b);

  /// No description provided for @notedBody.
  ///
  /// In fr, this message translates to:
  /// **'Pour {day}. On forme les groupes dimanche soir. Tu reçois ton invitation lundi à midi.'**
  String notedBody(String day);

  /// No description provided for @changeChoice.
  ///
  /// In fr, this message translates to:
  /// **'Changer mon choix'**
  String get changeChoice;

  /// No description provided for @weekEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de moments'**
  String get weekEmptyTitle;

  /// No description provided for @weekEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les prochains ouvrent jeudi.'**
  String get weekEmptyBody;

  /// No description provided for @weekErrorTitle.
  ///
  /// In fr, this message translates to:
  /// **'On n’arrive pas à charger la semaine'**
  String get weekErrorTitle;

  /// No description provided for @weekErrorBody.
  ///
  /// In fr, this message translates to:
  /// **'Tes choix sont gardés.'**
  String get weekErrorBody;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement'**
  String get loading;

  /// No description provided for @offline.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion. Ce que tu as écrit est gardé.'**
  String get offline;

  /// No description provided for @somethingWrong.
  ///
  /// In fr, this message translates to:
  /// **'Ça n’a pas marché. Réessaie dans un instant.'**
  String get somethingWrong;

  /// No description provided for @tooLate.
  ///
  /// In fr, this message translates to:
  /// **'Le délai est passé.'**
  String get tooLate;

  /// No description provided for @slowDown.
  ///
  /// In fr, this message translates to:
  /// **'Trop d’essais. Attends une minute.'**
  String get slowDown;

  /// No description provided for @emailLimit.
  ///
  /// In fr, this message translates to:
  /// **'On ne peut pas envoyer d’autre courriel pour l’instant. Réessaie plus tard.'**
  String get emailLimit;

  /// No description provided for @pausedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Tes groupes sont en pause'**
  String get pausedTitle;

  /// No description provided for @pausedNow.
  ///
  /// In fr, this message translates to:
  /// **'Tu es en pause. Reviens quand tu veux.'**
  String get pausedNow;

  /// No description provided for @comeBack.
  ///
  /// In fr, this message translates to:
  /// **'Revenir'**
  String get comeBack;

  /// No description provided for @pausedUntil.
  ///
  /// In fr, this message translates to:
  /// **'Deux absences sans prévenir ont mis tes groupes en pause jusqu’au {date}. Tu peux le contester dans Mes sorties passées.'**
  String pausedUntil(String date);

  /// No description provided for @cityTitle.
  ///
  /// In fr, this message translates to:
  /// **'{city} ouvre bientôt'**
  String cityTitle(String city);

  /// No description provided for @cityBody.
  ///
  /// In fr, this message translates to:
  /// **'Il n’y a pas encore de groupes ici. Ils commencent quand {needed} personnes vérifiées attendent.'**
  String cityBody(int needed);

  /// No description provided for @cityCount.
  ///
  /// In fr, this message translates to:
  /// **'{waiting, plural, =1{place prise} other{places prises}} sur {needed}'**
  String cityCount(int waiting, int needed);

  /// No description provided for @cityNextTitle.
  ///
  /// In fr, this message translates to:
  /// **'Et après?'**
  String get cityNextTitle;

  /// No description provided for @cityNextBody.
  ///
  /// In fr, this message translates to:
  /// **'On choisit des lieux publics avec quelqu’un de la ville, puis on t’écrit.'**
  String get cityNextBody;

  /// No description provided for @city.
  ///
  /// In fr, this message translates to:
  /// **'Ville'**
  String get city;

  /// No description provided for @cityHelp.
  ///
  /// In fr, this message translates to:
  /// **'Tu vois les sorties de cette ville. Changer de ville retire les moments que tu as choisis.'**
  String get cityHelp;

  /// No description provided for @citySearch.
  ///
  /// In fr, this message translates to:
  /// **'Chercher une ville'**
  String get citySearch;

  /// No description provided for @cityNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucune ville avec ce nom.'**
  String get cityNotFound;

  /// No description provided for @cityOpen.
  ///
  /// In fr, this message translates to:
  /// **'Les groupes sont ouverts.'**
  String get cityOpen;

  /// No description provided for @cityWaitlist.
  ///
  /// In fr, this message translates to:
  /// **'Liste d’attente.'**
  String get cityWaitlist;

  /// No description provided for @changeCity.
  ///
  /// In fr, this message translates to:
  /// **'Changer de ville'**
  String get changeCity;

  /// No description provided for @cityBusy.
  ///
  /// In fr, this message translates to:
  /// **'Tes groupes se préparent. Tu pourras changer de ville après ta sortie.'**
  String get cityBusy;

  /// No description provided for @tableTitle.
  ///
  /// In fr, this message translates to:
  /// **'La table de {day}'**
  String tableTitle(String day);

  /// No description provided for @freeSeat.
  ///
  /// In fr, this message translates to:
  /// **'Place libre'**
  String get freeSeat;

  /// No description provided for @you.
  ///
  /// In fr, this message translates to:
  /// **'Toi'**
  String get you;

  /// No description provided for @inFrench.
  ///
  /// In fr, this message translates to:
  /// **'En français'**
  String get inFrench;

  /// No description provided for @inEnglish.
  ///
  /// In fr, this message translates to:
  /// **'En anglais'**
  String get inEnglish;

  /// No description provided for @inSpanish.
  ///
  /// In fr, this message translates to:
  /// **'En espagnol'**
  String get inSpanish;

  /// No description provided for @inArabic.
  ///
  /// In fr, this message translates to:
  /// **'En arabe'**
  String get inArabic;

  /// No description provided for @inMandarin.
  ///
  /// In fr, this message translates to:
  /// **'En mandarin'**
  String get inMandarin;

  /// No description provided for @answerBy.
  ///
  /// In fr, this message translates to:
  /// **'Réponds avant {day} {time}'**
  String answerBy(String day, String time);

  /// No description provided for @noon.
  ///
  /// In fr, this message translates to:
  /// **'midi'**
  String get noon;

  /// No description provided for @coming.
  ///
  /// In fr, this message translates to:
  /// **'Je viens'**
  String get coming;

  /// No description provided for @notComing.
  ///
  /// In fr, this message translates to:
  /// **'Je ne peux pas venir'**
  String get notComing;

  /// No description provided for @notComingAnymore.
  ///
  /// In fr, this message translates to:
  /// **'Je ne peux plus venir'**
  String get notComingAnymore;

  /// No description provided for @seeYou.
  ///
  /// In fr, this message translates to:
  /// **'À {day}, {name}'**
  String seeYou(String day, String name);

  /// No description provided for @openChat.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la discussion'**
  String get openChat;

  /// No description provided for @chatOpensAtFour.
  ///
  /// In fr, this message translates to:
  /// **'La discussion ouvre quand quatre personnes ont dit oui.'**
  String get chatOpensAtFour;

  /// No description provided for @tomorrowTitle.
  ///
  /// In fr, this message translates to:
  /// **'C’est demain'**
  String get tomorrowTitle;

  /// No description provided for @iceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pour briser la glace'**
  String get iceTitle;

  /// No description provided for @reconfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Tu viens toujours? Réponds avant {time}, sinon ta place va à quelqu’un d’autre.'**
  String reconfirmBody(String time);

  /// No description provided for @stillComing.
  ///
  /// In fr, this message translates to:
  /// **'Je viens toujours'**
  String get stillComing;

  /// No description provided for @nowTitle.
  ///
  /// In fr, this message translates to:
  /// **'C’est maintenant'**
  String get nowTitle;

  /// No description provided for @directions.
  ///
  /// In fr, this message translates to:
  /// **'Voir le trajet'**
  String get directions;

  /// No description provided for @runningLate.
  ///
  /// In fr, this message translates to:
  /// **'Je suis en retard'**
  String get runningLate;

  /// No description provided for @runningLateMessage.
  ///
  /// In fr, this message translates to:
  /// **'Je suis en retard, j’arrive bientôt.'**
  String get runningLateMessage;

  /// No description provided for @safety.
  ///
  /// In fr, this message translates to:
  /// **'Sécurité'**
  String get safety;

  /// No description provided for @openCards.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir les cartes de discussion'**
  String get openCards;

  /// No description provided for @standbyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Tu es en réserve'**
  String get standbyTitle;

  /// No description provided for @standbyBody.
  ///
  /// In fr, this message translates to:
  /// **'Le groupe de {day} est complet pour l’instant. Si une place se libère, elle est pour toi.'**
  String standbyBody(String day);

  /// No description provided for @leaveStandby.
  ///
  /// In fr, this message translates to:
  /// **'Me retirer de la réserve'**
  String get leaveStandby;

  /// No description provided for @cancelledTitle.
  ///
  /// In fr, this message translates to:
  /// **'Le groupe de {day} est annulé'**
  String cancelledTitle(String day);

  /// No description provided for @cancelledBody.
  ///
  /// In fr, this message translates to:
  /// **'Il restait moins de quatre personnes. Tu passes en premier la semaine prochaine.'**
  String get cancelledBody;

  /// No description provided for @expiredTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ta place est partie'**
  String get expiredTitle;

  /// No description provided for @expiredBody.
  ///
  /// In fr, this message translates to:
  /// **'On n’a pas eu ta réponse à temps. Tu peux choisir un autre moment.'**
  String get expiredBody;

  /// No description provided for @declinedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Merci de nous le dire'**
  String get declinedTitle;

  /// No description provided for @declinedBody.
  ///
  /// In fr, this message translates to:
  /// **'On offre ta place à quelqu’un d’autre. Tu peux choisir un autre moment.'**
  String get declinedBody;

  /// No description provided for @seeWeek.
  ///
  /// In fr, this message translates to:
  /// **'Voir la semaine'**
  String get seeWeek;

  /// No description provided for @noGroupTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pas de groupe cette semaine'**
  String get noGroupTitle;

  /// No description provided for @noGroupBody.
  ///
  /// In fr, this message translates to:
  /// **'Tu passes en premier la semaine prochaine.'**
  String get noGroupBody;

  /// No description provided for @notYetTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de groupe'**
  String get notYetTitle;

  /// No description provided for @notYetBody.
  ///
  /// In fr, this message translates to:
  /// **'Choisis un moment, et on te trouve une table.'**
  String get notYetBody;

  /// No description provided for @pickMyTimes.
  ///
  /// In fr, this message translates to:
  /// **'Choisir mes moments'**
  String get pickMyTimes;

  /// No description provided for @groupErrorTitle.
  ///
  /// In fr, this message translates to:
  /// **'On n’arrive pas à charger ton groupe'**
  String get groupErrorTitle;

  /// No description provided for @againTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous voulez vous revoir'**
  String get againTitle;

  /// No description provided for @againMutual.
  ///
  /// In fr, this message translates to:
  /// **'Toi et {names} vouliez vous retrouver. Vous êtes à la même table.'**
  String againMutual(String names);

  /// No description provided for @notThisTime.
  ///
  /// In fr, this message translates to:
  /// **'Pas cette fois'**
  String get notThisTime;

  /// No description provided for @howWasIt.
  ///
  /// In fr, this message translates to:
  /// **'C’était comment?'**
  String get howWasIt;

  /// No description provided for @howWasItBody.
  ///
  /// In fr, this message translates to:
  /// **'Trois questions rapides. Tes réponses restent privées.'**
  String get howWasItBody;

  /// No description provided for @answerNow.
  ///
  /// In fr, this message translates to:
  /// **'Répondre'**
  String get answerNow;

  /// No description provided for @feedbackDoneBody.
  ///
  /// In fr, this message translates to:
  /// **'On te dit bientôt si le groupe se revoit.'**
  String get feedbackDoneBody;

  /// No description provided for @messageHint.
  ///
  /// In fr, this message translates to:
  /// **'Écris au groupe'**
  String get messageHint;

  /// No description provided for @messageLabel.
  ///
  /// In fr, this message translates to:
  /// **'Ton message'**
  String get messageLabel;

  /// No description provided for @send.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get send;

  /// No description provided for @sending.
  ///
  /// In fr, this message translates to:
  /// **'Envoi…'**
  String get sending;

  /// No description provided for @notSentRetry.
  ///
  /// In fr, this message translates to:
  /// **'Pas envoyé. Toucher pour réessayer'**
  String get notSentRetry;

  /// No description provided for @messageHidden.
  ///
  /// In fr, this message translates to:
  /// **'Message masqué pendant qu’une personne le vérifie.'**
  String get messageHidden;

  /// No description provided for @chatEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Dis bonjour. Tout le monde attend le premier message.'**
  String get chatEmpty;

  /// No description provided for @messageFrom.
  ///
  /// In fr, this message translates to:
  /// **'Message de {name}'**
  String messageFrom(String name);

  /// No description provided for @reportMessage.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce message'**
  String get reportMessage;

  /// No description provided for @blockName.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer {name}'**
  String blockName(String name);

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @cardOf.
  ///
  /// In fr, this message translates to:
  /// **'{n} sur {total}'**
  String cardOf(int n, int total);

  /// No description provided for @cardHelp.
  ///
  /// In fr, this message translates to:
  /// **'À tour de rôle. On peut passer son tour.'**
  String get cardHelp;

  /// No description provided for @nextCard.
  ///
  /// In fr, this message translates to:
  /// **'Carte suivante'**
  String get nextCard;

  /// No description provided for @card1.
  ///
  /// In fr, this message translates to:
  /// **'Qu’est-ce qui t’a le plus surpris ici?'**
  String get card1;

  /// No description provided for @card2.
  ///
  /// In fr, this message translates to:
  /// **'Quel endroit d’ici est-ce que tout le monde devrait connaître?'**
  String get card2;

  /// No description provided for @card3.
  ///
  /// In fr, this message translates to:
  /// **'Quel plat te manque le plus?'**
  String get card3;

  /// No description provided for @card4.
  ///
  /// In fr, this message translates to:
  /// **'Qu’est-ce que tu veux essayer cette année?'**
  String get card4;

  /// No description provided for @card5.
  ///
  /// In fr, this message translates to:
  /// **'À quoi jouais-tu dans ton enfance?'**
  String get card5;

  /// No description provided for @countOf.
  ///
  /// In fr, this message translates to:
  /// **'{n} de {total}'**
  String countOf(int n, int total);

  /// No description provided for @whoCame.
  ///
  /// In fr, this message translates to:
  /// **'Qui est venu {day}?'**
  String whoCame(String day);

  /// No description provided for @whoAgain.
  ///
  /// In fr, this message translates to:
  /// **'Qui aimerais-tu revoir?'**
  String get whoAgain;

  /// No description provided for @whoAgainBody.
  ///
  /// In fr, this message translates to:
  /// **'Il n’y a que toi qui vois ta réponse. Vous l’apprenez si c’est réciproque.'**
  String get whoAgainBody;

  /// No description provided for @nobodyThisTime.
  ///
  /// In fr, this message translates to:
  /// **'Personne cette fois'**
  String get nobodyThisTime;

  /// No description provided for @nobodyCame.
  ///
  /// In fr, this message translates to:
  /// **'Personne n’est venu'**
  String get nobodyCame;

  /// No description provided for @someoneWhoLeft.
  ///
  /// In fr, this message translates to:
  /// **'quelqu’un qui est parti'**
  String get someoneWhoLeft;

  /// No description provided for @sameGroup.
  ///
  /// In fr, this message translates to:
  /// **'Refaire une sortie avec ce groupe?'**
  String get sameGroup;

  /// No description provided for @yesSameTime.
  ///
  /// In fr, this message translates to:
  /// **'Oui, au même moment'**
  String get yesSameTime;

  /// No description provided for @nextSame.
  ///
  /// In fr, this message translates to:
  /// **'{day} prochain, {time}.'**
  String nextSame(String day, String time);

  /// No description provided for @nobodyKnows.
  ///
  /// In fr, this message translates to:
  /// **'Personne ne saura ta réponse.'**
  String get nobodyKnows;

  /// No description provided for @noteLabel.
  ///
  /// In fr, this message translates to:
  /// **'Un mot pour nous (facultatif)'**
  String get noteLabel;

  /// No description provided for @feedbackSent.
  ///
  /// In fr, this message translates to:
  /// **'Merci, c’est envoyé'**
  String get feedbackSent;

  /// No description provided for @reportProblem.
  ///
  /// In fr, this message translates to:
  /// **'Signaler un problème'**
  String get reportProblem;

  /// No description provided for @danger.
  ///
  /// In fr, this message translates to:
  /// **'En danger immédiat, appelle le 911.'**
  String get danger;

  /// No description provided for @whatHappened.
  ///
  /// In fr, this message translates to:
  /// **'Que s’est-il passé?'**
  String get whatHappened;

  /// No description provided for @aboutWho.
  ///
  /// In fr, this message translates to:
  /// **'C’est à propos de qui?'**
  String get aboutWho;

  /// No description provided for @aboutNobody.
  ///
  /// In fr, this message translates to:
  /// **'Personne en particulier'**
  String get aboutNobody;

  /// No description provided for @harassment.
  ///
  /// In fr, this message translates to:
  /// **'Harcèlement'**
  String get harassment;

  /// No description provided for @datingPressure.
  ///
  /// In fr, this message translates to:
  /// **'Pression amoureuse ou sexuelle'**
  String get datingPressure;

  /// No description provided for @hate.
  ///
  /// In fr, this message translates to:
  /// **'Propos haineux'**
  String get hate;

  /// No description provided for @threat.
  ///
  /// In fr, this message translates to:
  /// **'Menace'**
  String get threat;

  /// No description provided for @unsafe.
  ///
  /// In fr, this message translates to:
  /// **'Comportement dangereux'**
  String get unsafe;

  /// No description provided for @fakeAccount.
  ///
  /// In fr, this message translates to:
  /// **'Faux compte'**
  String get fakeAccount;

  /// No description provided for @under18.
  ///
  /// In fr, this message translates to:
  /// **'Moins de 18 ans'**
  String get under18;

  /// No description provided for @other.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get other;

  /// No description provided for @addDetailsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Tu veux ajouter quelque chose?'**
  String get addDetailsTitle;

  /// No description provided for @details.
  ///
  /// In fr, this message translates to:
  /// **'Détails (facultatif)'**
  String get details;

  /// No description provided for @alsoBlock.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer aussi {name}. Vous ne serez plus jamais dans le même groupe, et tu quittes votre prochaine sortie.'**
  String alsoBlock(String name);

  /// No description provided for @reportPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Une personne va lire ton signalement. La personne signalée ne sait pas que c’est toi.'**
  String get reportPrivacy;

  /// No description provided for @sendReport.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le signalement'**
  String get sendReport;

  /// No description provided for @reportSentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Merci. Une personne va lire ton signalement.'**
  String get reportSentTitle;

  /// No description provided for @nextSteps.
  ///
  /// In fr, this message translates to:
  /// **'La suite'**
  String get nextSteps;

  /// No description provided for @reportSentBody.
  ///
  /// In fr, this message translates to:
  /// **'On te répond ici, dans Moi, Mes signalements.'**
  String get reportSentBody;

  /// No description provided for @reportSentBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne serez plus dans le même groupe.'**
  String get reportSentBlocked;

  /// No description provided for @leaveGroupHint.
  ///
  /// In fr, this message translates to:
  /// **'Tu peux quitter le groupe maintenant, sans explication.'**
  String get leaveGroupHint;

  /// No description provided for @leaveGroup.
  ///
  /// In fr, this message translates to:
  /// **'Quitter ce groupe'**
  String get leaveGroup;

  /// No description provided for @blockTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer {name}?'**
  String blockTitle(String name);

  /// No description provided for @blockBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne serez plus jamais dans le même groupe, et tu quittes votre prochaine sortie. {name} ne reçoit aucun avis.'**
  String blockBody(String name);

  /// No description provided for @block.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer'**
  String get block;

  /// No description provided for @alsoReport.
  ///
  /// In fr, this message translates to:
  /// **'Signaler aussi'**
  String get alsoReport;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @myReports.
  ///
  /// In fr, this message translates to:
  /// **'Mes signalements'**
  String get myReports;

  /// No description provided for @reportReceived.
  ///
  /// In fr, this message translates to:
  /// **'Reçu'**
  String get reportReceived;

  /// No description provided for @reportReading.
  ///
  /// In fr, this message translates to:
  /// **'En cours de lecture'**
  String get reportReading;

  /// No description provided for @reportClosed.
  ///
  /// In fr, this message translates to:
  /// **'Fermé'**
  String get reportClosed;

  /// No description provided for @reportWaiting.
  ///
  /// In fr, this message translates to:
  /// **'Une personne va le lire et te répondre ici.'**
  String get reportWaiting;

  /// No description provided for @addInfo.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une information'**
  String get addInfo;

  /// No description provided for @noReports.
  ///
  /// In fr, this message translates to:
  /// **'Tu n’as rien signalé.'**
  String get noReports;

  /// No description provided for @settingsProfile.
  ///
  /// In fr, this message translates to:
  /// **'Prénom, langues, intérêts'**
  String get settingsProfile;

  /// No description provided for @appLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get appLanguage;

  /// No description provided for @appearance.
  ///
  /// In fr, this message translates to:
  /// **'Apparence'**
  String get appearance;

  /// No description provided for @dark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get dark;

  /// No description provided for @darkBody.
  ///
  /// In fr, this message translates to:
  /// **'Pour le soir. C’est le choix de départ.'**
  String get darkBody;

  /// No description provided for @light.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get light;

  /// No description provided for @lightBody.
  ///
  /// In fr, this message translates to:
  /// **'Pour le jour ou en plein soleil.'**
  String get lightBody;

  /// No description provided for @pastMeetups.
  ///
  /// In fr, this message translates to:
  /// **'Mes sorties passées'**
  String get pastMeetups;

  /// No description provided for @noPast.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de sortie.'**
  String get noPast;

  /// No description provided for @markedAbsent.
  ///
  /// In fr, this message translates to:
  /// **'Une absence est notée à ton nom.'**
  String get markedAbsent;

  /// No description provided for @contest.
  ///
  /// In fr, this message translates to:
  /// **'C’est une erreur'**
  String get contest;

  /// No description provided for @contested.
  ///
  /// In fr, this message translates to:
  /// **'Correction enregistrée.'**
  String get contested;

  /// No description provided for @suspendedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ton compte est suspendu'**
  String get suspendedTitle;

  /// No description provided for @suspendedBody.
  ///
  /// In fr, this message translates to:
  /// **'Une personne de l’équipe a mis tes groupes en pause après un signalement.'**
  String get suspendedBody;

  /// No description provided for @takeBreak.
  ///
  /// In fr, this message translates to:
  /// **'Prendre une pause'**
  String get takeBreak;

  /// No description provided for @breakTitle.
  ///
  /// In fr, this message translates to:
  /// **'Faire une pause?'**
  String get breakTitle;

  /// No description provided for @breakBody.
  ///
  /// In fr, this message translates to:
  /// **'On arrête de te proposer des groupes. Tu reviens quand tu veux, rien n’est perdu.'**
  String get breakBody;

  /// No description provided for @blockedPeople.
  ///
  /// In fr, this message translates to:
  /// **'Personnes bloquées'**
  String get blockedPeople;

  /// No description provided for @blockedBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’êtes jamais dans le même groupe. Personne n’est averti.'**
  String get blockedBody;

  /// No description provided for @noBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Tu n’as bloqué personne.'**
  String get noBlocked;

  /// No description provided for @unblock.
  ///
  /// In fr, this message translates to:
  /// **'Débloquer'**
  String get unblock;

  /// No description provided for @privacy.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité et données'**
  String get privacy;

  /// No description provided for @dataTitle.
  ///
  /// In fr, this message translates to:
  /// **'Tes données'**
  String get dataTitle;

  /// No description provided for @dataBody.
  ///
  /// In fr, this message translates to:
  /// **'On garde ton prénom, ton courriel, tes choix et tes messages. Pas de photo, pas d’âge exact, pas de position.'**
  String get dataBody;

  /// No description provided for @copyData.
  ///
  /// In fr, this message translates to:
  /// **'Copier mes données'**
  String get copyData;

  /// No description provided for @dataCopied.
  ///
  /// In fr, this message translates to:
  /// **'Tes données sont copiées. Colle-les où tu veux.'**
  String get dataCopied;

  /// No description provided for @signOut.
  ///
  /// In fr, this message translates to:
  /// **'Me déconnecter'**
  String get signOut;

  /// No description provided for @deleteAccount.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get deleteAccount;

  /// No description provided for @deleteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ton compte?'**
  String get deleteTitle;

  /// No description provided for @deleteBody.
  ///
  /// In fr, this message translates to:
  /// **'On efface ton profil, tes choix et tes messages. Ton groupe voit que ta place est libre.'**
  String get deleteBody;

  /// No description provided for @deleteSuspended.
  ///
  /// In fr, this message translates to:
  /// **'Ton compte est suspendu. Une copie brouillée de ton courriel est gardée 24 mois, pour que la suspension compte encore si tu reviens.'**
  String get deleteSuspended;

  /// No description provided for @deleteReports.
  ///
  /// In fr, this message translates to:
  /// **'Un signalement encore ouvert, ou qui parle de toi, est gardé jusqu’à 24 mois après sa fermeture, sans lien avec ton compte.'**
  String get deleteReports;

  /// No description provided for @deleteConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Je comprends que c’est définitif.'**
  String get deleteConfirm;

  /// No description provided for @keepAccount.
  ///
  /// In fr, this message translates to:
  /// **'Garder mon compte'**
  String get keepAccount;

  /// No description provided for @demoNotice.
  ///
  /// In fr, this message translates to:
  /// **'Démo, personnes inventées.'**
  String get demoNotice;

  /// No description provided for @demoCode.
  ///
  /// In fr, this message translates to:
  /// **'Code : 123456'**
  String get demoCode;

  /// No description provided for @demoNext.
  ///
  /// In fr, this message translates to:
  /// **'Avancer le temps'**
  String get demoNext;

  /// No description provided for @todayTitle.
  ///
  /// In fr, this message translates to:
  /// **'C’est aujourd’hui'**
  String get todayTitle;

  /// No description provided for @games.
  ///
  /// In fr, this message translates to:
  /// **'Jeux'**
  String get games;

  /// No description provided for @food.
  ///
  /// In fr, this message translates to:
  /// **'Repas'**
  String get food;

  /// No description provided for @firstQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Première question pour la table'**
  String get firstQuestion;

  /// No description provided for @youAndOthers.
  ///
  /// In fr, this message translates to:
  /// **'Toi et {n} autres'**
  String youAndOthers(int n);

  /// No description provided for @today.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd’hui'**
  String get today;

  /// No description provided for @addressLater.
  ///
  /// In fr, this message translates to:
  /// **'L’adresse arrive quand tu confirmes.'**
  String get addressLater;

  /// No description provided for @chat.
  ///
  /// In fr, this message translates to:
  /// **'Messages'**
  String get chat;

  /// No description provided for @emailReminders.
  ///
  /// In fr, this message translates to:
  /// **'Rappels par courriel'**
  String get emailReminders;

  /// No description provided for @emailRemindersOn.
  ///
  /// In fr, this message translates to:
  /// **'Activés'**
  String get emailRemindersOn;

  /// No description provided for @emailRemindersOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivés'**
  String get emailRemindersOff;

  /// No description provided for @emailRemindersOnBody.
  ///
  /// In fr, this message translates to:
  /// **'Ton invitation, la confirmation de la veille et la question d’après sortie.'**
  String get emailRemindersOnBody;

  /// No description provided for @emailRemindersOffBody.
  ///
  /// In fr, this message translates to:
  /// **'Pense à ouvrir l’app lundi midi et la veille d’une sortie, sinon tu peux perdre ta place.'**
  String get emailRemindersOffBody;

  /// No description provided for @emailRemindersAlways.
  ///
  /// In fr, this message translates to:
  /// **'On t’écrit toujours si une sortie est annulée ou si quelque chose touche ton compte.'**
  String get emailRemindersAlways;

  /// No description provided for @privacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Politique de confidentialité'**
  String get privacyPolicy;

  /// No description provided for @privacyPolicySoon.
  ///
  /// In fr, this message translates to:
  /// **'La politique n’est pas encore publiée.'**
  String get privacyPolicySoon;

  /// No description provided for @notifications.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsOn.
  ///
  /// In fr, this message translates to:
  /// **'Activées'**
  String get notificationsOn;

  /// No description provided for @notificationsOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivées'**
  String get notificationsOff;

  /// No description provided for @notificationsOnBody.
  ///
  /// In fr, this message translates to:
  /// **'Ton invitation, la confirmation de la veille, une sortie annulée et la question d’après sortie.'**
  String get notificationsOnBody;

  /// No description provided for @notificationsOffBody.
  ///
  /// In fr, this message translates to:
  /// **'Ce téléphone reste silencieux. Tu reçois toujours les courriels que tu as choisis.'**
  String get notificationsOffBody;

  /// No description provided for @notificationsMessages.
  ///
  /// In fr, this message translates to:
  /// **'Les nouveaux messages de mon groupe'**
  String get notificationsMessages;

  /// No description provided for @notificationsRefused.
  ///
  /// In fr, this message translates to:
  /// **'Ton iPhone les bloque'**
  String get notificationsRefused;

  /// No description provided for @notificationsRefusedBody.
  ///
  /// In fr, this message translates to:
  /// **'Autorise les notifications de Quintette dans les réglages de l’iPhone.'**
  String get notificationsRefusedBody;

  /// No description provided for @openPhoneSettings.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir les réglages de l’iPhone'**
  String get openPhoneSettings;

  /// No description provided for @notificationsPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Elles ne montrent jamais un nom, un lieu ou le contenu d’un message.'**
  String get notificationsPrivate;

  /// No description provided for @notifyMe.
  ///
  /// In fr, this message translates to:
  /// **'Me prévenir quand c’est prêt'**
  String get notifyMe;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'fr':
      return L10nFr();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
