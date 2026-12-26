import 'package:intl/intl.dart';

import 'data/models.dart';
import 'l10n/l10n.dart';

/// Dates and names in the app's language.
extension Words on L10n {
  bool get _french => localeName.startsWith('fr');

  /// « jeudi », "Thursday".
  String day(CityTime t) => DateFormat.EEEE(localeName).format(t.local);

  String dayTitle(CityTime t) {
    final d = day(t);
    return d[0].toUpperCase() + d.substring(1);
  }

  /// « Jeudi », or « Jeudi 7 » when [among] holds another Thursday.
  String dayTitleAmong(CityTime t, Iterable<CityTime> among) =>
      among.where((other) => other.local.weekday == t.local.weekday).length > 1
          ? '${dayTitle(t)} ${t.local.day}'
          : dayTitle(t);

  /// « 1er février », "February 1".
  String date(DateTime d) {
    final words = DateFormat.MMMMd(localeName).format(d);
    return _french && d.day == 1 ? words.replaceFirst('1', '1er') : words;
  }

  /// « Jeudi 21 janvier », "Thursday, January 21".
  String dayAndDate(CityTime t) => '${dayTitle(t)}${_french ? '' : ','} ${date(t.local)}';

  /// « 17 h 30 », "5:30 pm". The spaces never break a line.
  String time(CityTime t) {
    final d = t.local;
    final minutes = d.minute.toString().padLeft(2, '0');
    if (_french) return d.minute == 0 ? '${d.hour}\u00A0h' : '${d.hour}\u00A0h\u00A0$minutes';
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$hour${d.minute == 0 ? '' : ':$minutes'}\u00A0${d.hour < 12 ? 'am' : 'pm'}';
  }

  String deadline(CityTime t) =>
      answerBy(day(t), t.local.hour == 12 && t.local.minute == 0 ? noon : time(t));

  String dayAndTime(CityTime t) => '${dayTitle(t)}, ${time(t)}';

  String area(Group g) => _french ? g.areaFr : g.areaEn;
  String landmark(Place p) => _french ? p.landmarkFr : p.landmarkEn;

  /// « Inès et Mateo », "Inès, Mateo and Aiko".
  String names(List<String> all) => all.length < 2
      ? all.join()
      : twoDays(all.sublist(0, all.length - 1).join(', '), all.last);

  String language(String code) => switch (code) {
        'fr' => langFr,
        'en' => langEn,
        'es' => langEs,
        'ar' => langAr,
        _ => langZh,
      };

  String inLanguage(String code) => switch (code) {
        'fr' => inFrench,
        'en' => inEnglish,
        'es' => inSpanish,
        'ar' => inArabic,
        _ => inMandarin,
      };

  String choice(String code) => switch (code) {
        'coffee' => coffee,
        'study_food' => studyFood,
        'board_games' => boardGames,
        'sports' => sports,
        'city' => exploreCity,
        _ => walk,
      };

  String reason(String code) => switch (code) {
        'harassment' => harassment,
        'dating_pressure' => datingPressure,
        'hate' => hate,
        'threat' => threat,
        'unsafe' => unsafe,
        'fake_account' => fakeAccount,
        'under_18' => under18,
        _ => other,
      };

  String error(String code) => switch (code) {
        'offline' => offline,
        'bad_code' => codeWrong,
        'unknown_domain' => emailUnknown,
        'no_account' => emailNoAccount,
        'signups_closed' => emailSignupsClosed,
        'bad_email' => emailInvalid,
        'bad_first_name' => firstNameInvalid,
        'slow_down' => slowDown,
        'email_limit' => emailLimit,
        'paused' => pausedNow,
        'city_busy' => cityBusy,
        'too_late' || 'slot_closed' || 'group_closed' || 'chat_closed' || 'no_feedback' => tooLate,
        _ => somethingWrong,
      };
}

const languageCodes = ['fr', 'en', 'es', 'ar', 'zh'];
const interestCodes = ['coffee', 'study_food', 'board_games', 'sports', 'city'];
const activityCodes = ['coffee', 'board_games', 'study_food', 'walk'];
const reasonCodes = [
  'harassment', 'dating_pressure', 'hate', 'threat', 'unsafe', 'fake_account', 'under_18', 'other'];

/// For searching: "montreal" finds "Montréal".
String withoutAccents(String text) {
  const plain = {'à': 'a', 'â': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i', 'ô': 'o', 'ù': 'u', 'û': 'u', 'ç': 'c', '’': "'"};
  return text.toLowerCase().split('').map((c) => plain[c] ?? c).join();
}
