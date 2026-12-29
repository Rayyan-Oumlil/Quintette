// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get switchLanguage => 'Français';

  @override
  String get switchLanguageLabel => 'Passer en français';

  @override
  String get welcomeTitle => 'There’s a seat for you.';

  @override
  String get welcomeBody =>
      'A small group, a time, a place. All you have to do is show up.';

  @override
  String get signupsNotOpen =>
      'A small group, a time, a place. Sign-ups are not open yet, but you can try the app with invented people.';

  @override
  String get tryDemo => 'Try the demo';

  @override
  String get start => 'Get started';

  @override
  String get haveAccount => 'I already have an account';

  @override
  String get back => 'Back';

  @override
  String stepOf(int n, int total) {
    return 'Step $n of $total';
  }

  @override
  String get emailTitle => 'Your university email';

  @override
  String get emailBody =>
      'It shows that you study here. Your group never sees it.';

  @override
  String get emailLabel => 'University email';

  @override
  String get emailHelp => 'We’ll send you a six-digit code.';

  @override
  String get emailHint => 'first.last@university.ca';

  @override
  String get emailInvalid => 'Check your email. The @ may be missing.';

  @override
  String get emailUnknown => 'We don’t know this address yet.';

  @override
  String get emailNoAccount =>
      'No account with this email. You can start with “Get started”.';

  @override
  String get emailSignupsClosed => 'Sign-ups are not open yet.';

  @override
  String get canCheckTitle => 'We can check';

  @override
  String get canCheckBody =>
      'Tell us your university. A person will look and write to you.';

  @override
  String get askCheck => 'Ask for a check';

  @override
  String get noEmailYet => 'I don’t have this email yet';

  @override
  String get helpNoEmailTitle => 'We’ll save you a seat';

  @override
  String get helpNoEmailBody =>
      'Leave another email. We’ll write to you to finish signing up once you have your university one.';

  @override
  String get yourEmail => 'Your email';

  @override
  String get yourUniversity => 'Your university';

  @override
  String get otherEmailHint => 'you@example.ca';

  @override
  String get universityHint => 'University';

  @override
  String get saveSpot => 'Save my seat';

  @override
  String get helpSentTitle => 'Got it';

  @override
  String get helpSentBody => 'We’ll write to you at this address.';

  @override
  String get done => 'Done';

  @override
  String get continueLabel => 'Continue';

  @override
  String get consentTitle => 'Before you start';

  @override
  String get consentAge => 'I’m 18 or older.';

  @override
  String get consentStudent => 'I’m a university student right now.';

  @override
  String get consentTerms => 'I accept the terms and the group rules.';

  @override
  String get consentMatching =>
      'I agree that my university email, first name, languages, interests, city and free times are used to form groups and organize meetups. My group sees my first name, university and languages.';

  @override
  String get consentDelete =>
      'You can delete your account and data whenever you want.';

  @override
  String get sendCode => 'Send the code';

  @override
  String get codeTitle => 'Enter your code';

  @override
  String codeBody(String email) {
    return 'We sent it to $email.';
  }

  @override
  String get codeLabel => 'Six-digit code';

  @override
  String get codeWrong =>
      'That code is wrong or has expired. Check your latest email.';

  @override
  String get verify => 'Verify';

  @override
  String get resendCode => 'Resend the code';

  @override
  String get codeResent => 'New code sent.';

  @override
  String profileStep(int n) {
    return 'Profile, $n of 3';
  }

  @override
  String get nameTitle => 'What should we call you?';

  @override
  String get firstName => 'First name';

  @override
  String get firstNameHint => 'Your first name';

  @override
  String get firstNameHelp => 'Your group sees your first name and university.';

  @override
  String get firstNameInvalid => 'Write only your first name, in letters.';

  @override
  String get languagesTitle => 'You’re comfortable speaking';

  @override
  String get languagesHelp =>
      'Everyone in your group shares at least one language.';

  @override
  String get langFr => 'French';

  @override
  String get langEn => 'English';

  @override
  String get langEs => 'Spanish';

  @override
  String get langAr => 'Arabic';

  @override
  String get langZh => 'Mandarin';

  @override
  String get interestsTitle => 'What do you like?';

  @override
  String get interestsBody => 'Pick what you want, even all of it.';

  @override
  String get coffee => 'Coffee';

  @override
  String get studyFood => 'Study and food';

  @override
  String get boardGames => 'Board games';

  @override
  String get sports => 'Sports';

  @override
  String get exploreCity => 'Explore the city';

  @override
  String get walk => 'A walk';

  @override
  String get groupKindTitle => 'What kind of group?';

  @override
  String get anyGroup => 'Any group';

  @override
  String get anyGroupBody => 'The most options.';

  @override
  String get womenOnly => 'Women-only group';

  @override
  String get womenOnlyBody => 'Only with women who made this choice.';

  @override
  String get womenOnlyNote => 'This choice never shows in the app.';

  @override
  String get womenOnlyConsent =>
      'I agree that this choice is used only to form my groups. People in a women-only group know that everyone in it made this choice.';

  @override
  String get finish => 'Finish';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved';

  @override
  String get tabWeek => 'Week';

  @override
  String get tabGroup => 'Group';

  @override
  String get tabProfile => 'Me';

  @override
  String get weekTitle => 'When are you free?';

  @override
  String timeRange(String start, String end) {
    return '$start to $end';
  }

  @override
  String closesAt(String day, String time) {
    return 'Closes $day at $time';
  }

  @override
  String get slotClosed => 'Closed. Groups are being formed.';

  @override
  String get slotMatched => 'You have a group';

  @override
  String get slotStandby => 'You’re on standby';

  @override
  String get slotUnmatched => 'No group this time';

  @override
  String get chosen => 'Chosen';

  @override
  String get activityTitle => 'What do you feel like?';

  @override
  String get pickTime => 'Pick a time';

  @override
  String get notedTitle => 'Your seat is saved';

  @override
  String twoDays(String a, String b) {
    return '$a and $b';
  }

  @override
  String notedBody(String day) {
    return 'For $day. We form the groups on Sunday evening. Your invitation comes on Monday at noon.';
  }

  @override
  String get changeChoice => 'Change my choice';

  @override
  String get weekEmptyTitle => 'No times yet';

  @override
  String get weekEmptyBody => 'The next ones open on Thursday.';

  @override
  String get weekErrorTitle => 'We can’t load the week';

  @override
  String get weekErrorBody => 'Your choices are saved.';

  @override
  String get retry => 'Try again';

  @override
  String get loading => 'Loading';

  @override
  String get offline => 'No connection. What you typed is saved.';

  @override
  String get somethingWrong => 'That didn’t work. Try again in a moment.';

  @override
  String get tooLate => 'The deadline has passed.';

  @override
  String get slowDown => 'Too many tries. Wait a minute.';

  @override
  String get emailLimit =>
      'We can’t send another email right now. Try again later.';

  @override
  String get pausedTitle => 'Your groups are paused';

  @override
  String get pausedNow => 'You’re on a break. Come back whenever you want.';

  @override
  String get comeBack => 'Come back';

  @override
  String pausedUntil(String date) {
    return 'Two no-shows without notice paused your groups until $date. You can contest this in My past meetups.';
  }

  @override
  String cityTitle(String city) {
    return '$city opens soon';
  }

  @override
  String cityBody(int needed) {
    return 'There are no groups here yet. They start when $needed verified people are waiting.';
  }

  @override
  String cityCount(int waiting, int needed) {
    return 'of $needed seats taken';
  }

  @override
  String get cityNextTitle => 'What’s next?';

  @override
  String get cityNextBody =>
      'We pick public places with someone from the city, then we write to you.';

  @override
  String get city => 'City';

  @override
  String get cityHelp =>
      'You see the meetups in this city. Changing city removes the times you picked.';

  @override
  String get citySearch => 'Search for a city';

  @override
  String get cityNotFound => 'No city with that name.';

  @override
  String get cityOpen => 'Groups are open.';

  @override
  String get cityWaitlist => 'Waitlist.';

  @override
  String get changeCity => 'Change city';

  @override
  String get cityBusy =>
      'Your groups are being arranged. You can change city after your meetup.';

  @override
  String tableTitle(String day) {
    return '$day’s table';
  }

  @override
  String get freeSeat => 'Open seat';

  @override
  String get you => 'You';

  @override
  String get inFrench => 'In French';

  @override
  String get inEnglish => 'In English';

  @override
  String get inSpanish => 'In Spanish';

  @override
  String get inArabic => 'In Arabic';

  @override
  String get inMandarin => 'In Mandarin';

  @override
  String answerBy(String day, String time) {
    return 'Answer by $day $time';
  }

  @override
  String get noon => 'noon';

  @override
  String get coming => 'I’m coming';

  @override
  String get notComing => 'I can’t make it';

  @override
  String get notComingAnymore => 'I can’t come anymore';

  @override
  String seeYou(String day, String name) {
    return 'See you $day, $name';
  }

  @override
  String get openChat => 'Open the chat';

  @override
  String get chatOpensAtFour =>
      'The chat opens when four people have said yes.';

  @override
  String get tomorrowTitle => 'It’s tomorrow';

  @override
  String get iceTitle => 'To break the ice';

  @override
  String reconfirmBody(String time) {
    return 'Still coming? Answer by $time, or your seat goes to someone else.';
  }

  @override
  String get stillComing => 'I’m still coming';

  @override
  String get nowTitle => 'It’s now';

  @override
  String get directions => 'Get directions';

  @override
  String get runningLate => 'I’m running late';

  @override
  String get runningLateMessage => 'I’m running late, I’ll be there soon.';

  @override
  String get safety => 'Safety';

  @override
  String get openCards => 'Open the conversation cards';

  @override
  String get standbyTitle => 'You’re on standby';

  @override
  String standbyBody(String day) {
    return 'The $day group is full for now. If a seat opens, it’s yours.';
  }

  @override
  String get leaveStandby => 'Leave standby';

  @override
  String cancelledTitle(String day) {
    return 'The $day group is cancelled';
  }

  @override
  String get cancelledBody =>
      'Fewer than four people were left. You go first next week.';

  @override
  String get expiredTitle => 'Your seat is gone';

  @override
  String get expiredBody =>
      'We didn’t get your answer in time. You can pick another time.';

  @override
  String get declinedTitle => 'Thanks for telling us';

  @override
  String get declinedBody =>
      'We’ll offer your seat to someone else. You can pick another time.';

  @override
  String get seeWeek => 'See the week';

  @override
  String get noGroupTitle => 'No group this week';

  @override
  String get noGroupBody => 'You go first next week.';

  @override
  String get notYetTitle => 'No group yet';

  @override
  String get notYetBody => 'Pick a time, and we’ll find you a table.';

  @override
  String get pickMyTimes => 'Pick my times';

  @override
  String get groupErrorTitle => 'We can’t load your group';

  @override
  String get againTitle => 'You want to meet again';

  @override
  String againMutual(String names) {
    return 'You and $names wanted to meet again. You’re at the same table.';
  }

  @override
  String get notThisTime => 'Not this time';

  @override
  String get howWasIt => 'How did it go?';

  @override
  String get howWasItBody =>
      'Three quick questions. Your answers stay private.';

  @override
  String get answerNow => 'Answer';

  @override
  String get feedbackDoneBody =>
      'We’ll tell you soon if the group meets again.';

  @override
  String get messageHint => 'Write to the group';

  @override
  String get messageLabel => 'Your message';

  @override
  String get send => 'Send';

  @override
  String get sending => 'Sending…';

  @override
  String get notSentRetry => 'Not sent. Tap to try again';

  @override
  String get messageHidden => 'Message hidden while a person checks it.';

  @override
  String get chatEmpty => 'Say hi. Everyone is waiting for the first message.';

  @override
  String messageFrom(String name) {
    return 'Message from $name';
  }

  @override
  String get reportMessage => 'Report this message';

  @override
  String blockName(String name) {
    return 'Block $name';
  }

  @override
  String get close => 'Close';

  @override
  String cardOf(int n, int total) {
    return '$n of $total';
  }

  @override
  String get cardHelp => 'Take turns. Anyone can skip.';

  @override
  String get nextCard => 'Next card';

  @override
  String get card1 => 'What surprised you most here?';

  @override
  String get card2 => 'Which place here should everyone know?';

  @override
  String get card3 => 'Which dish do you miss most?';

  @override
  String get card4 => 'What do you want to try this year?';

  @override
  String get card5 => 'What did you play as a kid?';

  @override
  String countOf(int n, int total) {
    return '$n of $total';
  }

  @override
  String whoCame(String day) {
    return 'Who came on $day?';
  }

  @override
  String get whoAgain => 'Who would you like to see again?';

  @override
  String get whoAgainBody =>
      'Only you see your answer. You both find out if it’s mutual.';

  @override
  String get nobodyThisTime => 'Nobody this time';

  @override
  String get nobodyCame => 'Nobody came';

  @override
  String get someoneWhoLeft => 'someone who left';

  @override
  String get sameGroup => 'Meet up with this group again?';

  @override
  String get yesSameTime => 'Yes, same time';

  @override
  String nextSame(String day, String time) {
    return 'Next $day, $time.';
  }

  @override
  String get nobodyKnows => 'Nobody will know your answer.';

  @override
  String get noteLabel => 'A note for us (optional)';

  @override
  String get feedbackSent => 'Thanks, it’s sent';

  @override
  String get reportProblem => 'Report a problem';

  @override
  String get danger => 'In immediate danger, call 911.';

  @override
  String get whatHappened => 'What happened?';

  @override
  String get aboutWho => 'Who is this about?';

  @override
  String get aboutNobody => 'Nobody in particular';

  @override
  String get harassment => 'Harassment';

  @override
  String get datingPressure => 'Romantic or sexual pressure';

  @override
  String get hate => 'Hateful comments';

  @override
  String get threat => 'Threat';

  @override
  String get unsafe => 'Dangerous behaviour';

  @override
  String get fakeAccount => 'Fake account';

  @override
  String get under18 => 'Under 18';

  @override
  String get other => 'Other';

  @override
  String get addDetailsTitle => 'Want to add anything?';

  @override
  String get details => 'Details (optional)';

  @override
  String alsoBlock(String name) {
    return 'Also block $name. You’ll never be in the same group again, and you leave your next meetup together.';
  }

  @override
  String get reportPrivacy =>
      'A person will read your report. The person you report isn’t told it was you.';

  @override
  String get sendReport => 'Send the report';

  @override
  String get reportSentTitle => 'Thank you. A person will read your report.';

  @override
  String get nextSteps => 'What’s next';

  @override
  String get reportSentBody => 'We’ll reply here, in Me, My reports.';

  @override
  String get reportSentBlocked => 'You won’t be in the same group anymore.';

  @override
  String get leaveGroupHint =>
      'You can leave the group now, no explanation needed.';

  @override
  String get leaveGroup => 'Leave this group';

  @override
  String blockTitle(String name) {
    return 'Block $name?';
  }

  @override
  String blockBody(String name) {
    return 'You’ll never be in the same group again, and you leave your next meetup together. $name isn’t notified.';
  }

  @override
  String get block => 'Block';

  @override
  String get alsoReport => 'Report too';

  @override
  String get cancel => 'Cancel';

  @override
  String get myReports => 'My reports';

  @override
  String get reportReceived => 'Received';

  @override
  String get reportReading => 'Being read';

  @override
  String get reportClosed => 'Closed';

  @override
  String get reportWaiting => 'A person will read it and reply here.';

  @override
  String get addInfo => 'Add information';

  @override
  String get noReports => 'You haven’t reported anything.';

  @override
  String get settingsProfile => 'First name, languages, interests';

  @override
  String get appLanguage => 'Language';

  @override
  String get appearance => 'Appearance';

  @override
  String get dark => 'Dark';

  @override
  String get darkBody => 'For the evening. This is the default.';

  @override
  String get light => 'Light';

  @override
  String get lightBody => 'For daytime or bright sun.';

  @override
  String get pastMeetups => 'My past meetups';

  @override
  String get noPast => 'No meetups yet.';

  @override
  String get markedAbsent => 'You were marked as absent.';

  @override
  String get contest => 'That’s a mistake';

  @override
  String get contested => 'Correction saved.';

  @override
  String get suspendedTitle => 'Your account is suspended';

  @override
  String get suspendedBody =>
      'Someone from the team paused your groups after a report.';

  @override
  String get takeBreak => 'Take a break';

  @override
  String get breakTitle => 'Take a break?';

  @override
  String get breakBody =>
      'We stop suggesting groups. Come back whenever you want, nothing is lost.';

  @override
  String get blockedPeople => 'Blocked people';

  @override
  String get blockedBody =>
      'You’re never in the same group. Nobody is notified.';

  @override
  String get noBlocked => 'You haven’t blocked anyone.';

  @override
  String get unblock => 'Unblock';

  @override
  String get privacy => 'Privacy and data';

  @override
  String get dataTitle => 'Your data';

  @override
  String get dataBody =>
      'We keep your first name, email, choices and messages. No photo, no exact age, no location.';

  @override
  String get copyData => 'Copy my data';

  @override
  String get dataCopied => 'Your data is copied. Paste it anywhere.';

  @override
  String get signOut => 'Sign out';

  @override
  String get deleteAccount => 'Delete my account';

  @override
  String get deleteTitle => 'Delete your account?';

  @override
  String get deleteBody =>
      'We erase your profile, choices and messages. Your group sees that your seat is open.';

  @override
  String get deleteSuspended =>
      'Your account is suspended. A scrambled copy of your email is kept for 24 months, so that the suspension still counts if you join again.';

  @override
  String get deleteReports =>
      'A report that is still open, or that is about you, is kept until 24 months after it is closed, with no link to your account.';

  @override
  String get deleteConfirm => 'I understand this is permanent.';

  @override
  String get keepAccount => 'Keep my account';

  @override
  String get demoNotice => 'Demo, invented people.';

  @override
  String get demoCode => 'Code: 123456';

  @override
  String get demoNext => 'Move time forward';

  @override
  String get todayTitle => 'It’s today';

  @override
  String get games => 'Games';

  @override
  String get food => 'Food';

  @override
  String get firstQuestion => 'First question for the table';

  @override
  String youAndOthers(int n) {
    return 'You and $n others';
  }

  @override
  String get today => 'Today';

  @override
  String get addressLater => 'You get the address once you confirm.';

  @override
  String get chat => 'Messages';

  @override
  String get emailReminders => 'Email reminders';

  @override
  String get emailRemindersOn => 'On';

  @override
  String get emailRemindersOff => 'Off';

  @override
  String get emailRemindersOnBody =>
      'Your invitation, the check the day before and the question afterwards.';

  @override
  String get emailRemindersOffBody =>
      'Remember to open the app on Monday at noon and the day before a meetup, or you may lose your seat.';

  @override
  String get emailRemindersAlways =>
      'We always write to you if a meetup is cancelled or something affects your account.';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get privacyPolicySoon => 'The policy is not published yet.';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsOn => 'On';

  @override
  String get notificationsOff => 'Off';

  @override
  String get notificationsOnBody =>
      'Your invitation, the check the day before, a cancelled meetup and the question afterwards.';

  @override
  String get notificationsOffBody =>
      'This phone stays quiet. You still get the emails you chose.';

  @override
  String get notificationsMessages => 'New messages in my group';

  @override
  String get notificationsRefused => 'Your iPhone blocks them';

  @override
  String get notificationsRefusedBody =>
      'Allow notifications for Quintette in the iPhone’s settings.';

  @override
  String get openPhoneSettings => 'Open the iPhone’s settings';

  @override
  String get notificationsPrivate =>
      'They never show a name, a place or what a message says.';

  @override
  String get notifyMe => 'Notify me when it’s ready';
}
