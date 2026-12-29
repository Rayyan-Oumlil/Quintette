// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class L10nFr extends L10n {
  L10nFr([String locale = 'fr']) : super(locale);

  @override
  String get switchLanguage => 'English';

  @override
  String get switchLanguageLabel => 'Switch to English';

  @override
  String get welcomeTitle => 'Une place t’attend.';

  @override
  String get welcomeBody =>
      'Un petit groupe, une heure, un lieu. Tu n’as qu’à venir.';

  @override
  String get signupsNotOpen =>
      'Un petit groupe, une heure, un lieu. Les inscriptions ne sont pas encore ouvertes, mais tu peux essayer l’app avec des personnes inventées.';

  @override
  String get tryDemo => 'Essayer la démo';

  @override
  String get start => 'Commencer';

  @override
  String get haveAccount => 'J’ai déjà un compte';

  @override
  String get back => 'Retour';

  @override
  String stepOf(int n, int total) {
    return 'Étape $n de $total';
  }

  @override
  String get emailTitle => 'Ton courriel universitaire';

  @override
  String get emailBody =>
      'Il montre que tu étudies ici. Ton groupe ne le voit jamais.';

  @override
  String get emailLabel => 'Courriel universitaire';

  @override
  String get emailHelp => 'On t’envoie un code à six chiffres.';

  @override
  String get emailHint => 'prenom.nom@universite.ca';

  @override
  String get emailInvalid => 'Vérifie ton courriel. Il manque peut-être le @.';

  @override
  String get emailUnknown => 'On ne connaît pas encore cette adresse.';

  @override
  String get emailNoAccount =>
      'Aucun compte avec ce courriel. Tu peux commencer par « Commencer ».';

  @override
  String get emailSignupsClosed =>
      'Les inscriptions ne sont pas encore ouvertes.';

  @override
  String get canCheckTitle => 'On peut vérifier';

  @override
  String get canCheckBody =>
      'Dis-nous ton université. Une personne regarde et t’écrit.';

  @override
  String get askCheck => 'Demander une vérification';

  @override
  String get noEmailYet => 'Je n’ai pas encore ce courriel';

  @override
  String get helpNoEmailTitle => 'On te garde une place';

  @override
  String get helpNoEmailBody =>
      'Laisse un autre courriel. On t’écrit pour finir l’inscription quand tu auras celui de ton université.';

  @override
  String get yourEmail => 'Ton courriel';

  @override
  String get yourUniversity => 'Ton université';

  @override
  String get otherEmailHint => 'toi@exemple.ca';

  @override
  String get universityHint => 'Université';

  @override
  String get saveSpot => 'Garder ma place';

  @override
  String get helpSentTitle => 'C’est noté';

  @override
  String get helpSentBody => 'On t’écrit à cette adresse.';

  @override
  String get done => 'Terminé';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get consentTitle => 'Avant de commencer';

  @override
  String get consentAge => 'J’ai 18 ans ou plus.';

  @override
  String get consentStudent => 'J’étudie à l’université en ce moment.';

  @override
  String get consentTerms =>
      'J’accepte les conditions et les règles des groupes.';

  @override
  String get consentMatching =>
      'J’accepte que mon courriel universitaire, mon prénom, mes langues, mes intérêts, ma ville et mes disponibilités servent à former des groupes et à organiser les sorties. Mon groupe voit mon prénom, mon université et mes langues.';

  @override
  String get consentDelete =>
      'Tu peux supprimer ton compte et tes données quand tu veux.';

  @override
  String get sendCode => 'Envoyer le code';

  @override
  String get codeTitle => 'Entre ton code';

  @override
  String codeBody(String email) {
    return 'On l’a envoyé à $email.';
  }

  @override
  String get codeLabel => 'Code à six chiffres';

  @override
  String get codeWrong =>
      'Ce code n’est pas bon ou a expiré. Vérifie ton dernier courriel.';

  @override
  String get verify => 'Vérifier';

  @override
  String get resendCode => 'Renvoyer le code';

  @override
  String get codeResent => 'Nouveau code envoyé.';

  @override
  String profileStep(int n) {
    return 'Profil, $n de 3';
  }

  @override
  String get nameTitle => 'Comment on t’appelle?';

  @override
  String get firstName => 'Prénom';

  @override
  String get firstNameHint => 'Ton prénom';

  @override
  String get firstNameHelp => 'Ton groupe voit ton prénom et ton université.';

  @override
  String get firstNameInvalid => 'Écris seulement ton prénom, en lettres.';

  @override
  String get languagesTitle => 'Tu parles avec aisance';

  @override
  String get languagesHelp =>
      'Tout le monde dans ton groupe partage au moins une langue.';

  @override
  String get langFr => 'Français';

  @override
  String get langEn => 'Anglais';

  @override
  String get langEs => 'Espagnol';

  @override
  String get langAr => 'Arabe';

  @override
  String get langZh => 'Mandarin';

  @override
  String get interestsTitle => 'Qu’est-ce qui te plaît?';

  @override
  String get interestsBody => 'Choisis ce que tu veux, même tout.';

  @override
  String get coffee => 'Café';

  @override
  String get studyFood => 'Étude et repas';

  @override
  String get boardGames => 'Jeux de société';

  @override
  String get sports => 'Sports';

  @override
  String get exploreCity => 'Explorer la ville';

  @override
  String get walk => 'Marche';

  @override
  String get groupKindTitle => 'Quel type de groupe?';

  @override
  String get anyGroup => 'N’importe quel groupe';

  @override
  String get anyGroupBody => 'Le plus de choix possible.';

  @override
  String get womenOnly => 'Groupe de femmes seulement';

  @override
  String get womenOnlyBody =>
      'Seulement avec des femmes qui ont fait ce choix.';

  @override
  String get womenOnlyNote => 'Ce choix n’apparaît jamais dans l’application.';

  @override
  String get womenOnlyConsent =>
      'J’accepte que ce choix serve uniquement à former mes groupes. Les personnes d’un groupe de femmes seulement savent que toutes ont fait ce choix.';

  @override
  String get finish => 'Terminer';

  @override
  String get save => 'Enregistrer';

  @override
  String get saved => 'Enregistré';

  @override
  String get tabWeek => 'Semaine';

  @override
  String get tabGroup => 'Groupe';

  @override
  String get tabProfile => 'Moi';

  @override
  String get weekTitle => 'Quand es-tu libre?';

  @override
  String timeRange(String start, String end) {
    return '$start à $end';
  }

  @override
  String closesAt(String day, String time) {
    return 'Ferme $day à $time';
  }

  @override
  String get slotClosed => 'Fermé. Les groupes se forment.';

  @override
  String get slotMatched => 'Tu as un groupe';

  @override
  String get slotStandby => 'Tu es en réserve';

  @override
  String get slotUnmatched => 'Pas de groupe cette fois';

  @override
  String get chosen => 'Choisi';

  @override
  String get activityTitle => 'Envie de quoi?';

  @override
  String get pickTime => 'Choisis un moment';

  @override
  String get notedTitle => 'Ta place est gardée';

  @override
  String twoDays(String a, String b) {
    return '$a et $b';
  }

  @override
  String notedBody(String day) {
    return 'Pour $day. On forme les groupes dimanche soir. Tu reçois ton invitation lundi à midi.';
  }

  @override
  String get changeChoice => 'Changer mon choix';

  @override
  String get weekEmptyTitle => 'Pas encore de moments';

  @override
  String get weekEmptyBody => 'Les prochains ouvrent jeudi.';

  @override
  String get weekErrorTitle => 'On n’arrive pas à charger la semaine';

  @override
  String get weekErrorBody => 'Tes choix sont gardés.';

  @override
  String get retry => 'Réessayer';

  @override
  String get loading => 'Chargement';

  @override
  String get offline => 'Pas de connexion. Ce que tu as écrit est gardé.';

  @override
  String get somethingWrong => 'Ça n’a pas marché. Réessaie dans un instant.';

  @override
  String get tooLate => 'Le délai est passé.';

  @override
  String get slowDown => 'Trop d’essais. Attends une minute.';

  @override
  String get emailLimit =>
      'On ne peut pas envoyer d’autre courriel pour l’instant. Réessaie plus tard.';

  @override
  String get pausedTitle => 'Tes groupes sont en pause';

  @override
  String get pausedNow => 'Tu es en pause. Reviens quand tu veux.';

  @override
  String get comeBack => 'Revenir';

  @override
  String pausedUntil(String date) {
    return 'Deux absences sans prévenir ont mis tes groupes en pause jusqu’au $date. Tu peux le contester dans Mes sorties passées.';
  }

  @override
  String cityTitle(String city) {
    return '$city ouvre bientôt';
  }

  @override
  String cityBody(int needed) {
    return 'Il n’y a pas encore de groupes ici. Ils commencent quand $needed personnes vérifiées attendent.';
  }

  @override
  String cityCount(int waiting, int needed) {
    String _temp0 = intl.Intl.pluralLogic(
      waiting,
      locale: localeName,
      other: 'places prises',
      one: 'place prise',
    );
    return '$_temp0 sur $needed';
  }

  @override
  String get cityNextTitle => 'Et après?';

  @override
  String get cityNextBody =>
      'On choisit des lieux publics avec quelqu’un de la ville, puis on t’écrit.';

  @override
  String get city => 'Ville';

  @override
  String get cityHelp =>
      'Tu vois les sorties de cette ville. Changer de ville retire les moments que tu as choisis.';

  @override
  String get citySearch => 'Chercher une ville';

  @override
  String get cityNotFound => 'Aucune ville avec ce nom.';

  @override
  String get cityOpen => 'Les groupes sont ouverts.';

  @override
  String get cityWaitlist => 'Liste d’attente.';

  @override
  String get changeCity => 'Changer de ville';

  @override
  String get cityBusy =>
      'Tes groupes se préparent. Tu pourras changer de ville après ta sortie.';

  @override
  String tableTitle(String day) {
    return 'La table de $day';
  }

  @override
  String get freeSeat => 'Place libre';

  @override
  String get you => 'Toi';

  @override
  String get inFrench => 'En français';

  @override
  String get inEnglish => 'En anglais';

  @override
  String get inSpanish => 'En espagnol';

  @override
  String get inArabic => 'En arabe';

  @override
  String get inMandarin => 'En mandarin';

  @override
  String answerBy(String day, String time) {
    return 'Réponds avant $day $time';
  }

  @override
  String get noon => 'midi';

  @override
  String get coming => 'Je viens';

  @override
  String get notComing => 'Je ne peux pas venir';

  @override
  String get notComingAnymore => 'Je ne peux plus venir';

  @override
  String seeYou(String day, String name) {
    return 'À $day, $name';
  }

  @override
  String get openChat => 'Ouvrir la discussion';

  @override
  String get chatOpensAtFour =>
      'La discussion ouvre quand quatre personnes ont dit oui.';

  @override
  String get tomorrowTitle => 'C’est demain';

  @override
  String get iceTitle => 'Pour briser la glace';

  @override
  String reconfirmBody(String time) {
    return 'Tu viens toujours? Réponds avant $time, sinon ta place va à quelqu’un d’autre.';
  }

  @override
  String get stillComing => 'Je viens toujours';

  @override
  String get nowTitle => 'C’est maintenant';

  @override
  String get directions => 'Voir le trajet';

  @override
  String get runningLate => 'Je suis en retard';

  @override
  String get runningLateMessage => 'Je suis en retard, j’arrive bientôt.';

  @override
  String get safety => 'Sécurité';

  @override
  String get openCards => 'Ouvrir les cartes de discussion';

  @override
  String get standbyTitle => 'Tu es en réserve';

  @override
  String standbyBody(String day) {
    return 'Le groupe de $day est complet pour l’instant. Si une place se libère, elle est pour toi.';
  }

  @override
  String get leaveStandby => 'Me retirer de la réserve';

  @override
  String cancelledTitle(String day) {
    return 'Le groupe de $day est annulé';
  }

  @override
  String get cancelledBody =>
      'Il restait moins de quatre personnes. Tu passes en premier la semaine prochaine.';

  @override
  String get expiredTitle => 'Ta place est partie';

  @override
  String get expiredBody =>
      'On n’a pas eu ta réponse à temps. Tu peux choisir un autre moment.';

  @override
  String get declinedTitle => 'Merci de nous le dire';

  @override
  String get declinedBody =>
      'On offre ta place à quelqu’un d’autre. Tu peux choisir un autre moment.';

  @override
  String get seeWeek => 'Voir la semaine';

  @override
  String get noGroupTitle => 'Pas de groupe cette semaine';

  @override
  String get noGroupBody => 'Tu passes en premier la semaine prochaine.';

  @override
  String get notYetTitle => 'Pas encore de groupe';

  @override
  String get notYetBody => 'Choisis un moment, et on te trouve une table.';

  @override
  String get pickMyTimes => 'Choisir mes moments';

  @override
  String get groupErrorTitle => 'On n’arrive pas à charger ton groupe';

  @override
  String get againTitle => 'Vous voulez vous revoir';

  @override
  String againMutual(String names) {
    return 'Toi et $names vouliez vous retrouver. Vous êtes à la même table.';
  }

  @override
  String get notThisTime => 'Pas cette fois';

  @override
  String get howWasIt => 'C’était comment?';

  @override
  String get howWasItBody =>
      'Trois questions rapides. Tes réponses restent privées.';

  @override
  String get answerNow => 'Répondre';

  @override
  String get feedbackDoneBody => 'On te dit bientôt si le groupe se revoit.';

  @override
  String get messageHint => 'Écris au groupe';

  @override
  String get messageLabel => 'Ton message';

  @override
  String get send => 'Envoyer';

  @override
  String get sending => 'Envoi…';

  @override
  String get notSentRetry => 'Pas envoyé. Toucher pour réessayer';

  @override
  String get messageHidden =>
      'Message masqué pendant qu’une personne le vérifie.';

  @override
  String get chatEmpty =>
      'Dis bonjour. Tout le monde attend le premier message.';

  @override
  String messageFrom(String name) {
    return 'Message de $name';
  }

  @override
  String get reportMessage => 'Signaler ce message';

  @override
  String blockName(String name) {
    return 'Bloquer $name';
  }

  @override
  String get close => 'Fermer';

  @override
  String cardOf(int n, int total) {
    return '$n sur $total';
  }

  @override
  String get cardHelp => 'À tour de rôle. On peut passer son tour.';

  @override
  String get nextCard => 'Carte suivante';

  @override
  String get card1 => 'Qu’est-ce qui t’a le plus surpris ici?';

  @override
  String get card2 =>
      'Quel endroit d’ici est-ce que tout le monde devrait connaître?';

  @override
  String get card3 => 'Quel plat te manque le plus?';

  @override
  String get card4 => 'Qu’est-ce que tu veux essayer cette année?';

  @override
  String get card5 => 'À quoi jouais-tu dans ton enfance?';

  @override
  String countOf(int n, int total) {
    return '$n de $total';
  }

  @override
  String whoCame(String day) {
    return 'Qui est venu $day?';
  }

  @override
  String get whoAgain => 'Qui aimerais-tu revoir?';

  @override
  String get whoAgainBody =>
      'Il n’y a que toi qui vois ta réponse. Vous l’apprenez si c’est réciproque.';

  @override
  String get nobodyThisTime => 'Personne cette fois';

  @override
  String get nobodyCame => 'Personne n’est venu';

  @override
  String get someoneWhoLeft => 'quelqu’un qui est parti';

  @override
  String get sameGroup => 'Refaire une sortie avec ce groupe?';

  @override
  String get yesSameTime => 'Oui, au même moment';

  @override
  String nextSame(String day, String time) {
    return '$day prochain, $time.';
  }

  @override
  String get nobodyKnows => 'Personne ne saura ta réponse.';

  @override
  String get noteLabel => 'Un mot pour nous (facultatif)';

  @override
  String get feedbackSent => 'Merci, c’est envoyé';

  @override
  String get reportProblem => 'Signaler un problème';

  @override
  String get danger => 'En danger immédiat, appelle le 911.';

  @override
  String get whatHappened => 'Que s’est-il passé?';

  @override
  String get aboutWho => 'C’est à propos de qui?';

  @override
  String get aboutNobody => 'Personne en particulier';

  @override
  String get harassment => 'Harcèlement';

  @override
  String get datingPressure => 'Pression amoureuse ou sexuelle';

  @override
  String get hate => 'Propos haineux';

  @override
  String get threat => 'Menace';

  @override
  String get unsafe => 'Comportement dangereux';

  @override
  String get fakeAccount => 'Faux compte';

  @override
  String get under18 => 'Moins de 18 ans';

  @override
  String get other => 'Autre';

  @override
  String get addDetailsTitle => 'Tu veux ajouter quelque chose?';

  @override
  String get details => 'Détails (facultatif)';

  @override
  String alsoBlock(String name) {
    return 'Bloquer aussi $name. Vous ne serez plus jamais dans le même groupe, et tu quittes votre prochaine sortie.';
  }

  @override
  String get reportPrivacy =>
      'Une personne va lire ton signalement. La personne signalée ne sait pas que c’est toi.';

  @override
  String get sendReport => 'Envoyer le signalement';

  @override
  String get reportSentTitle => 'Merci. Une personne va lire ton signalement.';

  @override
  String get nextSteps => 'La suite';

  @override
  String get reportSentBody => 'On te répond ici, dans Moi, Mes signalements.';

  @override
  String get reportSentBlocked => 'Vous ne serez plus dans le même groupe.';

  @override
  String get leaveGroupHint =>
      'Tu peux quitter le groupe maintenant, sans explication.';

  @override
  String get leaveGroup => 'Quitter ce groupe';

  @override
  String blockTitle(String name) {
    return 'Bloquer $name?';
  }

  @override
  String blockBody(String name) {
    return 'Vous ne serez plus jamais dans le même groupe, et tu quittes votre prochaine sortie. $name ne reçoit aucun avis.';
  }

  @override
  String get block => 'Bloquer';

  @override
  String get alsoReport => 'Signaler aussi';

  @override
  String get cancel => 'Annuler';

  @override
  String get myReports => 'Mes signalements';

  @override
  String get reportReceived => 'Reçu';

  @override
  String get reportReading => 'En cours de lecture';

  @override
  String get reportClosed => 'Fermé';

  @override
  String get reportWaiting => 'Une personne va le lire et te répondre ici.';

  @override
  String get addInfo => 'Ajouter une information';

  @override
  String get noReports => 'Tu n’as rien signalé.';

  @override
  String get settingsProfile => 'Prénom, langues, intérêts';

  @override
  String get appLanguage => 'Langue';

  @override
  String get appearance => 'Apparence';

  @override
  String get dark => 'Sombre';

  @override
  String get darkBody => 'Pour le soir. C’est le choix de départ.';

  @override
  String get light => 'Clair';

  @override
  String get lightBody => 'Pour le jour ou en plein soleil.';

  @override
  String get pastMeetups => 'Mes sorties passées';

  @override
  String get noPast => 'Pas encore de sortie.';

  @override
  String get markedAbsent => 'Une absence est notée à ton nom.';

  @override
  String get contest => 'C’est une erreur';

  @override
  String get contested => 'Correction enregistrée.';

  @override
  String get suspendedTitle => 'Ton compte est suspendu';

  @override
  String get suspendedBody =>
      'Une personne de l’équipe a mis tes groupes en pause après un signalement.';

  @override
  String get takeBreak => 'Prendre une pause';

  @override
  String get breakTitle => 'Faire une pause?';

  @override
  String get breakBody =>
      'On arrête de te proposer des groupes. Tu reviens quand tu veux, rien n’est perdu.';

  @override
  String get blockedPeople => 'Personnes bloquées';

  @override
  String get blockedBody =>
      'Vous n’êtes jamais dans le même groupe. Personne n’est averti.';

  @override
  String get noBlocked => 'Tu n’as bloqué personne.';

  @override
  String get unblock => 'Débloquer';

  @override
  String get privacy => 'Confidentialité et données';

  @override
  String get dataTitle => 'Tes données';

  @override
  String get dataBody =>
      'On garde ton prénom, ton courriel, tes choix et tes messages. Pas de photo, pas d’âge exact, pas de position.';

  @override
  String get copyData => 'Copier mes données';

  @override
  String get dataCopied => 'Tes données sont copiées. Colle-les où tu veux.';

  @override
  String get signOut => 'Me déconnecter';

  @override
  String get deleteAccount => 'Supprimer mon compte';

  @override
  String get deleteTitle => 'Supprimer ton compte?';

  @override
  String get deleteBody =>
      'On efface ton profil, tes choix et tes messages. Ton groupe voit que ta place est libre.';

  @override
  String get deleteSuspended =>
      'Ton compte est suspendu. Une copie brouillée de ton courriel est gardée 24 mois, pour que la suspension compte encore si tu reviens.';

  @override
  String get deleteReports =>
      'Un signalement encore ouvert, ou qui parle de toi, est gardé jusqu’à 24 mois après sa fermeture, sans lien avec ton compte.';

  @override
  String get deleteConfirm => 'Je comprends que c’est définitif.';

  @override
  String get keepAccount => 'Garder mon compte';

  @override
  String get demoNotice => 'Démo, personnes inventées.';

  @override
  String get demoCode => 'Code : 123456';

  @override
  String get demoNext => 'Avancer le temps';

  @override
  String get todayTitle => 'C’est aujourd’hui';

  @override
  String get games => 'Jeux';

  @override
  String get food => 'Repas';

  @override
  String get firstQuestion => 'Première question pour la table';

  @override
  String youAndOthers(int n) {
    return 'Toi et $n autres';
  }

  @override
  String get today => 'Aujourd’hui';

  @override
  String get addressLater => 'L’adresse arrive quand tu confirmes.';

  @override
  String get chat => 'Messages';

  @override
  String get emailReminders => 'Rappels par courriel';

  @override
  String get emailRemindersOn => 'Activés';

  @override
  String get emailRemindersOff => 'Désactivés';

  @override
  String get emailRemindersOnBody =>
      'Ton invitation, la confirmation de la veille et la question d’après sortie.';

  @override
  String get emailRemindersOffBody =>
      'Pense à ouvrir l’app lundi midi et la veille d’une sortie, sinon tu peux perdre ta place.';

  @override
  String get emailRemindersAlways =>
      'On t’écrit toujours si une sortie est annulée ou si quelque chose touche ton compte.';

  @override
  String get privacyPolicy => 'Politique de confidentialité';

  @override
  String get privacyPolicySoon => 'La politique n’est pas encore publiée.';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsOn => 'Activées';

  @override
  String get notificationsOff => 'Désactivées';

  @override
  String get notificationsOnBody =>
      'Ton invitation, la confirmation de la veille, une sortie annulée et la question d’après sortie.';

  @override
  String get notificationsOffBody =>
      'Ce téléphone reste silencieux. Tu reçois toujours les courriels que tu as choisis.';

  @override
  String get notificationsMessages => 'Les nouveaux messages de mon groupe';

  @override
  String get notificationsRefused => 'Ton iPhone les bloque';

  @override
  String get notificationsRefusedBody =>
      'Autorise les notifications de Quintette dans les réglages de l’iPhone.';

  @override
  String get openPhoneSettings => 'Ouvrir les réglages de l’iPhone';

  @override
  String get notificationsPrivate =>
      'Elles ne montrent jamais un nom, un lieu ou le contenu d’un message.';

  @override
  String get notifyMe => 'Me prévenir quand c’est prêt';
}
