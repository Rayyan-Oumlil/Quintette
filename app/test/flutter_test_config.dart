import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uses the real fonts, so a label that does not fit fails the test.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fonts = {
    'Inter': ['Inter_400Regular', 'Inter_600SemiBold', 'Inter_700Bold'],
    'Bricolage Grotesque': ['BricolageGrotesque_700Bold'],
  };
  for (final MapEntry(key: family, value: files) in fonts.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('fonts/$file.ttf').readAsBytesSync())));
    }
    await loader.load();
  }
  await testMain();
}
