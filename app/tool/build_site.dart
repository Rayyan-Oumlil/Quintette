// Builds one website, ready to upload, into build/site/<app|team>:
//
//   dart run tool/build_site.dart app live
//
// The first word is the site, the second the settings file in env/.
import 'dart:convert';
import 'dart:io';

import 'privacy_page.dart';

const _entryPoints = {'app': 'lib/main.dart', 'team': 'lib/admin/main.dart'};
const _fontHost = 'https://fonts.gstatic.com/s/';
const _fontFolder = 'fallback-fonts';
const _load = '_flutter.loader.load({';

Future<void> main(List<String> args) async {
  if (args.length != 2 || !_entryPoints.containsKey(args[0])) {
    _fail('Usage: dart run tool/build_site.dart <app|team> <live|demo>');
  }
  final [site, env] = args;
  final settings = File('env/$env.json');
  if (!settings.existsSync()) _fail('There is no ${settings.path}.');
  final values = jsonDecode(settings.readAsStringSync()) as Map<String, dynamic>;
  final server = values['SUPABASE_URL'] as String?;
  if (env != 'demo' && server == null) _fail('${settings.path} has no SUPABASE_URL.');
  if (server != null && !_isPublicKey('${values['SUPABASE_PUBLISHABLE_KEY']}')) {
    _fail('${settings.path} must hold the publishable key, never a secret one.');
  }

  // The policy goes online with the app, once its address is in the settings.
  final hasPolicy = site == 'app' && values['PRIVACY_URL'] != null;
  final details = readPrivacyDetails();
  if (hasPolicy && privacyBlanks(details).isNotEmpty) {
    _fail('privacy/details.json is not complete: ${privacyBlanks(details).join(', ')}.');
  }

  final out = 'build/site/$site';
  final flutter = await Process.start(
    'flutter',
    [
      'build', 'web', '--release', '--no-web-resources-cdn', '--no-wasm-dry-run', //
      '-t', _entryPoints[site]!, '--dart-define-from-file=${settings.path}', '-o', out,
    ],
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  if (await flutter.exitCode != 0) _fail('The build failed.');

  await _addFallbackFonts(out);
  _nameEngineFolder(out);
  _preloadFonts(out);
  if (site == 'team') _dropWelcome(out);
  if (hasPolicy) writePrivacyPages('$out/privacy', details);
  File('$out/_headers').writeAsStringSync(_headers(server));
  File('$out/vercel.json').writeAsStringSync(_vercel(_headers(server)));
  stdout.writeln('Ready: $out');
}

/// Supabase's publishable key, or the key our own server gives visitors: a token
/// whose role is `anon`. Anything else could be a secret.
bool _isPublicKey(String key) {
  if (key.startsWith('sb_publishable_')) return true;
  final parts = key.split('.');
  if (parts.length != 3) return false;
  final claims = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
  return (jsonDecode(claims) as Map)['role'] == 'anon';
}

/// The same headers as `_headers`, in the shape Vercel reads.
String _vercel(String headers) {
  final rules = <Map<String, Object>>[];
  for (final line in headers.split('\n')) {
    if (line.startsWith('/')) {
      rules.add({'source': line.replaceFirst('*', '(.*)'), 'headers': <Map<String, String>>[]});
    } else if (line.trim().isNotEmpty) {
      final colon = line.indexOf(':');
      (rules.last['headers']! as List<Map<String, String>>)
          .add({'key': line.substring(0, colon).trim(), 'value': line.substring(colon + 1).trim()});
    }
  }
  // The policy's links are relative to its folder.
  return jsonEncode({'trailingSlash': true, 'headers': rules});
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}

/// Flutter fetches the letters and emojis our fonts lack from Google, which would
/// then see each visitor's address. This puts those fonts on our own site.
Future<void> _addFallbackFonts(String out) async {
  final names = {
    for (final match in RegExp(r'"([a-z0-9]+/v\d+/[\w.-]+\.(?:woff2|ttf|otf))"')
        .allMatches(File('$out/main.dart.js').readAsStringSync()))
      match[1]!,
  };
  if (!names.any((name) => name.startsWith('notocoloremoji/'))) {
    _fail('The list of fallback fonts was not found. Flutter may have changed how it stores it.');
  }

  final bootstrap = File('$out/flutter_bootstrap.js');
  final script = bootstrap.readAsStringSync();
  if (_load.allMatches(script).length != 1) _fail('flutter_bootstrap.js has changed: fallback fonts cannot be set.');
  bootstrap.writeAsStringSync(
    script.replaceFirst(_load, '$_load\n  config: { fontFallbackBaseUrl: "$_fontFolder/" },'),
  );

  final client = HttpClient()..findProxy = HttpClient.findProxyFromEnvironment;
  final waiting = names.toList();
  Future<void> worker() async {
    while (waiting.isNotEmpty) {
      final name = waiting.removeLast();
      final response = await (await client.getUrl(Uri.parse('$_fontHost$name'))).close();
      if (response.statusCode != 200) _fail('Font $name: error ${response.statusCode}.');
      final file = File('$out/$_fontFolder/$name')..parent.createSync(recursive: true);
      await response.pipe(file.openWrite());
    }
  }

  await Future.wait([for (var i = 0; i < 16; i++) worker()]);
  client.close();
}

/// Puts the version in the name of the drawing engine's folder, by far the largest
/// download, so browsers can keep it for good and still get the next one.
void _nameEngineFolder(String out) {
  final bootstrap = File('$out/flutter_bootstrap.js');
  final script = bootstrap.readAsStringSync();
  final revision = RegExp(r'"engineRevision":"([0-9a-f]{40})"').firstMatch(script)?[1];
  const config = 'config: {';
  if (revision == null || config.allMatches(script).length != 1) {
    _fail('flutter_bootstrap.js has changed: the engine folder cannot be named.');
  }
  final folder = 'canvaskit-${revision.substring(0, 12)}';
  Directory('$out/canvaskit').renameSync('$out/$folder');
  bootstrap.writeAsStringSync(script.replaceFirst(config, '$config canvasKitBaseUrl: "$folder/",'));
}

/// The app asks for its fonts only once it runs, and draws nothing before they arrive.
/// This has the browser fetch them alongside the rest.
void _preloadFonts(String out) {
  const manifest = 'assets/FontManifest.json';
  final families = jsonDecode(File('$out/$manifest').readAsStringSync()) as List;
  final files = [
    manifest,
    for (final family in families)
      for (final font in (family as Map)['fonts'] as List) 'assets/${(font as Map)['asset']}',
  ];
  final page = File('$out/index.html');
  final html = page.readAsStringSync();
  const end = '</head>';
  if (end.allMatches(html).length != 1) _fail('index.html has changed: fonts cannot be preloaded.');
  final links = [
    for (final file in files) '  <link rel="preload" as="fetch" crossorigin href="${Uri.encodeFull(file)}">',
  ].join('\n');
  page.writeAsStringSync(html.replaceFirst(end, '$links\n$end'));
}

/// The team's page waits without the app's welcome.
void _dropWelcome(String out) {
  final page = File('$out/index.html');
  final html = page.readAsStringSync();
  const app = 'data-site="app"';
  if (app.allMatches(html).length != 1) _fail('index.html has changed: the welcome cannot be removed.');
  page.writeAsStringSync(html.replaceFirst(app, 'data-site="team"'));
}

/// The `_headers` file that Cloudflare Pages reads.
String _headers(String? server) {
  final connect = ["'self'", if (server != null) ...[server, server.replaceFirst('http', 'ws')]].join(' ');
  final policy = [
    "default-src 'none'",
    "script-src 'self' 'wasm-unsafe-eval'",
    // Flutter writes its styles into the page.
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data: blob:",
    "font-src 'self' data:",
    'connect-src $connect',
    "worker-src 'self' blob:",
    "manifest-src 'self'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
  ].join('; ');
  return '''
/*
  Content-Security-Policy: $policy
  Strict-Transport-Security: max-age=31536000
  X-Content-Type-Options: nosniff
  X-Frame-Options: DENY
  Referrer-Policy: no-referrer
  Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=(), usb=()
  Cross-Origin-Opener-Policy: same-origin
  X-Robots-Tag: noindex

/$_fontFolder/*
  Cache-Control: public, max-age=31536000, immutable

/canvaskit-*
  Cache-Control: public, max-age=31536000, immutable

/assets/fonts/*
  Cache-Control: public, max-age=604800
''';
}
