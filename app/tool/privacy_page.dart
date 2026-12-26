// The privacy policy as web pages, from the texts in privacy/. To see them, blanks included:
//
//   dart run tool/privacy_page.dart
import 'dart:convert';
import 'dart:io';

const _titles = {
  'fr': 'Politique de confidentialité de Quintette',
  'en': 'Quintette privacy policy',
};
const _names = {'fr': 'Français', 'en': 'English'};
const _months = {
  'fr': [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
  ],
  'en': [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ],
};

void main() {
  final details = readPrivacyDetails();
  writePrivacyPages('build/privacy', details);
  final blanks = privacyBlanks(details);
  stdout.writeln('Open build/privacy/fr/index.html');
  if (blanks.isNotEmpty) stdout.writeln('Still blank: ${blanks.join(', ')}');
}

Map<String, String> readPrivacyDetails() =>
    (jsonDecode(File('privacy/details.json').readAsStringSync()) as Map<String, dynamic>).cast();

/// What is missing or wrong in privacy/details.json. The policy can't go online before this is empty.
List<String> privacyBlanks(Map<String, String> details) => [
      if ((details['name'] ?? '').trim().isEmpty) 'name',
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(details['email'] ?? '')) 'email',
      if (_day(details['date'] ?? '') == null) 'date (such as 2027-01-31)',
    ];

DateTime? _day(String text) {
  final date = DateTime.tryParse(text);
  // DateTime turns February 31 into March 3.
  return date != null && date.toIso8601String().startsWith(text) && text.length == 10 ? date : null;
}

/// Writes fr/index.html and en/index.html into [folder].
void writePrivacyPages(String folder, Map<String, String> details) {
  for (final language in _titles.keys) {
    File('$folder/$language/index.html')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(privacyPage(language, File('privacy/$language.html').readAsStringSync(), details));
  }
}

String privacyPage(String language, String text, Map<String, String> details) {
  final date = _day(details['date'] ?? '');
  final values = {
    'name': details['name']?.trim(),
    'email': details['email'],
    'date': switch ((language, date)) {
      (_, null) => null,
      ('fr', final d?) => '${d.day == 1 ? '1er' : d.day} ${_months['fr']![d.month - 1]} ${d.year}',
      (_, final d?) => '${_months['en']![d.month - 1]} ${d.day}, ${d.year}',
    },
  };
  final body = text.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (match) {
    final value = values[match[1]];
    if (value == null || value.isEmpty) return '<mark>${match[1]}</mark>';
    final safe = const HtmlEscape().convert(value);
    return match[1] == 'email' ? '<a href="mailto:$safe">$safe</a>' : safe;
  });
  // On a phone, each table row becomes a card, so each cell carries the title of its column.
  final labelled = body.replaceAllMapped(RegExp(r'<table>.*?</table>', dotAll: true), (table) {
    final titles = [for (final m in RegExp('<th>(.*?)</th>').allMatches(table[0]!)) m[1]!];
    var cell = 0;
    return table[0]!.replaceAllMapped('<td>', (_) => '<td data-title="${titles[cell++ % titles.length]}">');
  });
  final other = _names.keys.firstWhere((l) => l != language);
  return '''
<!DOCTYPE html>
<html lang="$language">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_titles[language]}</title>
<link rel="icon" href="../../favicon.png">
<style>$_style</style>
</head>
<body>
<nav><a href="../../">Quintette</a><a href="../$other/" lang="$other" hreflang="$other">${_names[other]}</a></nav>
<main>
$labelled</main>
</body>
</html>
''';
}

// The colours are those of lib/theme.dart.
const _style = '''

@font-face { font-family: Inter; src: url(../../assets/fonts/Inter_400Regular.ttf); font-weight: 400; }
@font-face { font-family: Inter; src: url(../../assets/fonts/Inter_700Bold.ttf); font-weight: 700; }
@font-face { font-family: Bricolage; src: url(../../assets/fonts/BricolageGrotesque_700Bold.ttf); font-weight: 700; }
:root {
  color-scheme: light dark;
  --background: #FBFAF6; --surface: #FFFFFF; --text: #14262B; --soft: #51646A; --line: #DDE3DF; --link: #0B4F55;
}
@media (prefers-color-scheme: dark) {
  :root { --background: #0B1517; --surface: #152427; --text: #F2F5F1; --soft: #A9BCBE; --line: #26393D; --link: #FFB067; }
}
body { margin: 0; background: var(--background); color: var(--text); font: 17px/1.6 Inter, system-ui, sans-serif; }
nav, main { max-width: 760px; margin: 0 auto; padding: 0 20px; }
nav { display: flex; justify-content: space-between; padding-top: 12px; }
nav a { padding: 12px 0; }
main { padding-bottom: 64px; }
h1, h2 { font-family: Bricolage, Inter, sans-serif; line-height: 1.2; text-wrap: balance; }
h1 { margin: 24px 0 8px; font-size: 34px; }
h2 { margin: 48px 0 12px; font-size: 24px; }
a { color: var(--link); overflow-wrap: anywhere; }
.date { margin-top: 0; color: var(--soft); }
li { margin: 8px 0; }
mark { padding: 0 6px; border-radius: 4px; background: #FFB067; color: #1C1410; }
table { width: 100%; border-collapse: collapse; font-size: 16px; line-height: 1.5; }
th, td { padding: 12px 16px 12px 0; border-bottom: 1px solid var(--line); text-align: left; vertical-align: top; }
th { color: var(--soft); }
@media (min-width: 641px) { th { width: 33%; } }
@media (max-width: 640px) {
  h1 { font-size: 29px; }
  thead { position: absolute; clip-path: inset(50%); }
  table, tbody, tr, td { display: block; }
  tr { margin: 12px 0; padding: 16px; border: 1px solid var(--line); border-radius: 12px; background: var(--surface); }
  td { padding: 0; border: 0; }
  td:first-child { font-weight: 700; }
  td + td { margin-top: 8px; }
  td + td::before { content: attr(data-title); display: block; color: var(--soft); font-size: 14px; }
}
''';
