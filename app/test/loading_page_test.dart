import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The page shown while the web app downloads repeats the first screen of the app.
void main() {
  final script = File('web/loading.js').readAsStringSync();

  for (final language in ['fr', 'en']) {
    test('the $language words are those of the welcome', () {
      final words = jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync()) as Map<String, dynamic>;
      expect(script, contains("title: '${words['welcomeTitle']}'"));
      // The part that is true whether or not sign-ups are open.
      final pitch = '${(words['welcomeBody'] as String).split('.').first}.';
      expect(words['signupsNotOpen'], startsWith(pitch));
      expect(script, contains("pitch: '$pitch'"));
      // The rest is there unseen, so the title does not move when the app takes over.
      expect(script, contains("rest: '${(words['signupsNotOpen'] as String).substring(pitch.length)}'"));
    });
  }

  test('its title font is the one of the app', () {
    final file = RegExp(r'url\(assets/(fonts/[^)]+)\)').firstMatch(File('web/index.html').readAsStringSync())![1]!;
    expect(File(file).existsSync(), isTrue);
    expect(File('pubspec.yaml').readAsStringSync(), contains('asset: $file'));
  });
}
