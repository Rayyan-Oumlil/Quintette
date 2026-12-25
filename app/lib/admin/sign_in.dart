import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'backend.dart';
import 'parts.dart';

/// First step: the code sent by email, as in the app.
class EmailStep extends StatefulWidget {
  const EmailStep({super.key, required this.backend, required this.onDone});

  final AdminBackend backend;
  final VoidCallback onDone;

  @override
  State<EmailStep> createState() => _EmailStepState();
}

class _EmailStepState extends State<EmailStep> with Acting {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (await act(() => widget.backend.sendCode(_email.text.trim())) && mounted) setState(() => _sent = true);
  }

  Future<void> _verify() async {
    if (await act(() => widget.backend.verifyCode(_email.text.trim(), _code.text.trim()))) return widget.onDone();
    _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return NarrowPage(
      title: 'Page de l’équipe',
      body: _sent ? l.codeBody(_email.text.trim()) : 'Entre avec le courriel de ton compte.',
      children: _sent
          ? [
              LabeledField(
                key: const ValueKey('code'),
                label: l.codeLabel,
                controller: _code,
                keyboard: TextInputType.number,
                autofill: AutofillHints.oneTimeCode,
                maxLength: 6,
                error: error,
                onSubmitted: (_) => _verify(),
              ),
              AppButton('Continuer', busy: busy, onPressed: _verify),
              AppButton('Changer de courriel', kind: ButtonKind.text, onPressed: () => setState(() => _sent = false)),
            ]
          : [
              LabeledField(
                key: const ValueKey('email'),
                label: 'Courriel',
                controller: _email,
                keyboard: TextInputType.emailAddress,
                autofill: AutofillHints.email,
                error: error,
                onSubmitted: (_) => _send(),
              ),
              AppButton(l.sendCode, busy: busy, onPressed: _send),
            ],
    );
  }
}

/// Second step: a code that changes every 30 seconds in an app on the phone.
class CodeAppStep extends StatefulWidget {
  const CodeAppStep(
      {super.key, required this.backend, required this.linked, required this.onDone, required this.onSignOut});

  final AdminBackend backend;
  final bool linked;
  final VoidCallback onDone, onSignOut;

  @override
  State<CodeAppStep> createState() => _CodeAppStepState();
}

class _CodeAppStepState extends State<CodeAppStep> with Acting {
  final _code = TextEditingController();
  ({String uri, String secret})? _link;

  @override
  void initState() {
    super.initState();
    if (!widget.linked) _start();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _start() => act(() async => _link = await widget.backend.linkCodeApp());

  Future<void> _verify() async {
    if (await act(() => widget.backend.verifyAppCode(_code.text.trim()))) return widget.onDone();
    _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    final signOut = AppButton('Me déconnecter', kind: ButtonKind.text, onPressed: widget.onSignOut);
    final link = _link;
    if (!widget.linked && link == null) {
      return NarrowPage(
        title: 'Ajoute une deuxième étape',
        children: [
          if (error == null) const LinearProgressIndicator() else ...[
            ErrorLine(error!),
            AppButton('Réessayer', onPressed: _start),
          ],
          signOut,
        ],
      );
    }
    return NarrowPage(
      title: link == null ? 'Deuxième étape' : 'Ajoute une deuxième étape',
      body: link == null
          ? 'Ouvre ton app de codes et entre le code affiché.'
          : 'Scanne ce code avec l’app Mots de passe de l’iPhone, ou une autre app de codes. Elle te donnera un code à chaque connexion.',
      children: [
        if (link != null) ...[
          Center(
            child: Semantics(
              label: 'Code QR à scanner',
              image: true,
              child: CustomPaint(size: const Size.square(220), painter: _QrPainter(link.uri)),
            ),
          ),
          SupportText('Ou entre cette clé à la main:', small: true),
          Copyable(link.secret, style: AppText.bodyStrong),
        ],
        LabeledField(
          label: L10n.of(context).codeLabel,
          controller: _code,
          keyboard: TextInputType.number,
          autofill: AutofillHints.oneTimeCode,
          maxLength: 6,
          // The shared words talk about an email.
          error: errorCode == 'bad_code'
              ? 'Ce code n’est pas bon ou a changé. Entre celui que ton app affiche maintenant.'
              : error,
          onSubmitted: (_) => _verify(),
        ),
        AppButton('Entrer', busy: busy, onPressed: _verify),
        signOut,
      ],
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data)
      : _image = QrImage(QrCode(
          payload: QrPayload.fromString(data), errorCorrectLevel: QrErrorCorrectLevel.medium));

  final String data;
  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
        Paint()..color = Colors.white);
    // Phones need four empty modules around the code.
    final module = size.width / (_image.moduleCount + 8);
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var row = 0; row < _image.moduleCount; row++) {
      for (var col = 0; col < _image.moduleCount; col++) {
        if (_image.isDark(row, col)) {
          canvas.drawRect(Rect.fromLTWH((col + 4) * module, (row + 4) * module, module, module), ink);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
