import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/privacy_page.dart';

void main() {
  const details = {'name': 'Alex <Test>', 'email': 'privacy@example.com', 'date': '2027-02-01'};

  test('the policy waits for every blank', () {
    expect(privacyBlanks(details), isEmpty);
    expect(privacyBlanks({'name': ' ', 'email': 'example.com', 'date': '2027-02-31'}), hasLength(3));
    expect(privacyBlanks({}), hasLength(3));
  });

  test('nothing is missing from the published policy', () {
    expect(privacyBlanks(readPrivacyDetails()), isEmpty);
  });

  for (final (language, date) in [('fr', '1er février 2027'), ('en', 'February 1, 2027')]) {
    test('the $language page is filled in', () {
      final text = File('privacy/$language.html').readAsStringSync();
      final page = privacyPage(language, text, details);
      expect(page, contains(date));
      expect(page, contains('Alex &lt;Test&gt;'));
      expect(page, contains('href="mailto:privacy@example.com"'));
      expect(page, isNot(contains('{{')));
      expect(page, isNot(contains('<mark>')));
      expect(privacyPage(language, text, {}), contains('<mark>name</mark>'));
    });
  }

  test('both languages have the same parts', () {
    List<int> parts(String language) => [
          for (final tag in ['<h2', '<p', '<li', '<tr', '<td', '{{email}}'])
            tag.allMatches(File('privacy/$language.html').readAsStringSync()).length,
        ];
    expect(parts('fr'), parts('en'));
  });
}
