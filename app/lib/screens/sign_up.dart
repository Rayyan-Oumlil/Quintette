import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../config.dart';
import '../drawings.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final AppState(:signupsClosed, :openDemo) = AppScope.of(context);
    final demoOnly = signupsClosed && openDemo != null;
    final screen = MediaQuery.sizeOf(context);
    // The words need about 330 at the bottom. The table hangs just above them.
    final table = min(620.0, screen.height * 0.75);
    final chairEnd = table * 1.055;
    return ScreenFrame(
      align: MainAxisAlignment.end,
      gap: 12,
      behind: MediaQuery.textScalerOf(context).scale(10) > 13
          ? null
          : Stack(
              children: [
                Positioned(
                  top: min(0, screen.height - 340 - chairEnd),
                  left: (screen.width - table) / 2,
                  child: TableArt(
                    size: table,
                    // On the web, web/index.html draws this table while the app downloads.
                    still: kIsWeb,
                    taken: const [0, 60, 120, 240, 300],
                    mine: const [180],
                    things: [
                      Placed(Thing.tea, 120, 112, scale: 1.15, turn: 20),
                      Placed(Thing.cup, 238, 108, scale: 1.15, turn: 80),
                      Placed(Thing.tea, 182, 60, turn: 130),
                      Placed(Thing.cookies, 300, 96, scale: 1.15),
                      const Placed.at(Thing.cards, Offset(196, 176), scale: 1.25, turn: -18),
                    ],
                  ),
                ),
              ],
            ),
      trailing: Semantics(
        label: l.switchLanguageLabel,
        button: true,
        excludeSemantics: true,
        child: PillButton(
          l.switchLanguage,
          onPressed: () => AppScope.read(context).setLocale(l.localeName == 'fr' ? 'en' : 'fr'),
        ),
      ),
      actions: [
        if (demoOnly)
          AppButton(l.tryDemo, onPressed: () => openDemo(inside: true))
        else
          AppButton(l.start, onPressed: () => open(context, const EmailScreen(newAccount: true))),
        AppButton(l.haveAccount,
            kind: ButtonKind.text, onPressed: () => open(context, const EmailScreen(newAccount: false))),
      ],
      children: [ScreenTitle(l.welcomeTitle, size: 50), SupportText(demoOnly ? l.signupsNotOpen : l.welcomeBody)],
    );
  }
}

class EmailScreen extends StatefulWidget {
  const EmailScreen({super.key, required this.newAccount});

  final bool newAccount;

  @override
  State<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends State<EmailScreen> with Acting {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final email = _email.text.trim().toLowerCase();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => errorCode = 'bad_email');
      return;
    }
    final AppState(:backend, :openDemo) = AppScope.read(context);
    if (email == reviewEmail && openDemo != null) {
      openDemo(inside: false);
      return;
    }
    if (widget.newAccount) {
      var known = false;
      if (!await act(() async => known = await backend.isUniversityEmail(email))) return;
      if (!mounted) return;
      if (!known) {
        setState(() => errorCode = 'unknown_domain');
        return;
      }
      open(context, ConsentScreen(email: email));
    } else if (await act(() => backend.sendCode(email, newAccount: false)) && mounted) {
      open(context, CodeScreen(email: email, newAccount: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final unknown = errorCode == 'unknown_domain';
    return ScreenFrame(
      back: true,
      step: widget.newAccount ? (1, 3, l.stepOf(1, 3)) : null,
      actions: [
        AppButton(l.continueLabel, busy: busy, onPressed: _continue),
        if (unknown)
          AppButton(l.askCheck,
              kind: ButtonKind.secondary,
              onPressed: () => open(context, SignupHelpScreen(kind: 'unknown_domain', email: _email.text.trim())))
        else if (widget.newAccount)
          AppButton(l.noEmailYet,
              kind: ButtonKind.text, onPressed: () => open(context, const SignupHelpScreen(kind: 'no_email_yet'))),
      ],
      children: [
        ScreenTitle(l.emailTitle),
        SupportText(l.emailBody),
        LabeledField(
          label: l.emailLabel,
          controller: _email,
          hint: l.emailHint,
          help: l.emailHelp,
          error: errorCode == null ? null : l.error(errorCode!),
          keyboard: TextInputType.emailAddress,
          autofill: AutofillHints.email,
          onSubmitted: (_) => _continue(),
        ),
        if (unknown) Notice(title: l.canCheckTitle, body: l.canCheckBody),
      ],
    );
  }
}

/// For people whose university email does not exist yet or is not on our list.
class SignupHelpScreen extends StatefulWidget {
  const SignupHelpScreen({super.key, required this.kind, this.email = ''});

  final String kind;
  final String email;

  @override
  State<SignupHelpScreen> createState() => _SignupHelpScreenState();
}

class _SignupHelpScreenState extends State<SignupHelpScreen> with Acting {
  late final _email = TextEditingController(text: widget.email);
  final _university = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    _university.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_emailPattern.hasMatch(_email.text.trim())) {
      setState(() => errorCode = 'bad_email');
      return;
    }
    final ok = await act(() => AppScope.read(context).backend.requestSignupHelp(
        email: _email.text.trim(), university: _university.text.trim(), kind: widget.kind));
    if (ok && mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    if (_sent) {
      return StateScreen(
        scene: Scene.waiting,
        title: l.helpSentTitle,
        body: l.helpSentBody,
        actions: [
          AppButton(l.done, onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst)),
        ],
      );
    }
    final noEmail = widget.kind == 'no_email_yet';
    return ScreenFrame(
      back: true,
      actions: [
        ListenableBuilder(
          listenable: _university,
          builder: (context, _) => AppButton(
            noEmail ? l.saveSpot : l.askCheck,
            busy: busy,
            onPressed: _university.text.trim().length < 2 ? null : _send,
          ),
        ),
      ],
      children: [
        ScreenTitle(noEmail ? l.helpNoEmailTitle : l.canCheckTitle),
        SupportText(noEmail ? l.helpNoEmailBody : l.canCheckBody),
        LabeledField(
          label: l.yourEmail,
          controller: _email,
          hint: l.otherEmailHint,
          keyboard: TextInputType.emailAddress,
          autofill: AutofillHints.email,
          error: errorCode == null ? null : l.error(errorCode!),
        ),
        LabeledField(
          label: l.yourUniversity, controller: _university, hint: l.universityHint, maxLength: 120),
      ],
    );
  }
}

/// Four separate boxes, none ticked in advance. Without an email, the person is
/// already signed in and only the profile is missing.
class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key, this.email});

  final String? email;

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> with Acting {
  final Set<String> _given = {};

  Future<void> _continue() async {
    final state = AppScope.read(context);
    final email = widget.email;
    if (email == null) {
      state.giveConsents(_given);
      return;
    }
    if (await act(() => state.backend.sendCode(email, newAccount: true)) && mounted) {
      state.giveConsents(_given);
      open(context, CodeScreen(email: email, newAccount: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final boxes = {
      'age_18': l.consentAge,
      'student': l.consentStudent,
      'terms': l.consentTerms,
      'matching': l.consentMatching,
    };
    return ScreenFrame(
      back: widget.email != null,
      step: widget.email == null ? null : (2, 3, l.stepOf(2, 3)),
      actions: [
        ?errorLine,
        AppButton(
          widget.email == null ? l.continueLabel : l.sendCode,
          busy: busy,
          onPressed: _given.length == boxes.length ? _continue : null,
        ),
        if (widget.email == null)
          AppButton(l.signOut, kind: ButtonKind.text, onPressed: () => act(AppScope.read(context).signOut)),
      ],
      children: [
        ScreenTitle(l.consentTitle),
        Column(
          spacing: 10,
          children: [
            for (final MapEntry(key: type, value: label) in boxes.entries)
              CheckRow(
                label: label,
                value: _given.contains(type),
                onChanged: (on) => setState(() => on ? _given.add(type) : _given.remove(type)),
              ),
          ],
        ),
        SupportText(l.consentDelete, small: true),
        const PrivacyLink(),
      ],
    );
  }
}

class CodeScreen extends StatefulWidget {
  const CodeScreen({super.key, required this.email, required this.newAccount});

  final String email;
  final bool newAccount;

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> with Acting {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final state = AppScope.read(context);
    // Once verified, the app leaves this screen by itself.
    if (await act(() => state.backend.verifyCode(widget.email, _code.text))) {
      await state.start();
    } else if (errorCode == 'bad_code') {
      _code.clear();
    }
  }

  Future<void> _resend() async {
    final l = L10n.of(context);
    final backend = AppScope.read(context).backend;
    _code.clear();
    if (await act(() => backend.sendCode(widget.email, newAccount: widget.newAccount)) && mounted) {
      toast(context, l.codeResent);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ScreenFrame(
      back: true,
      step: widget.newAccount ? (3, 3, l.stepOf(3, 3)) : null,
      actions: [
        ListenableBuilder(
          listenable: _code,
          builder: (context, _) =>
              AppButton(l.verify, busy: busy, onPressed: _code.text.length == 6 ? _verify : null),
        ),
        AppButton(l.resendCode, kind: ButtonKind.text, onPressed: busy ? null : _resend),
      ],
      children: [
        ScreenTitle(l.codeTitle),
        SupportText(l.codeBody(widget.email)),
        _CodeField(controller: _code, label: l.codeLabel, failed: errorCode != null, onComplete: _verify),
        ?errorLine,
      ],
    );
  }
}

/// Six boxes that show one hidden field, so pasting and the phone's code
/// suggestion both work.
class _CodeField extends StatefulWidget {
  const _CodeField({required this.controller, required this.label, required this.failed, required this.onComplete});

  final TextEditingController controller;
  final String label;
  final bool failed;
  final VoidCallback onComplete;

  @override
  State<_CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<_CodeField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 70,
      child: Stack(
        children: [
          ExcludeSemantics(
            child: ListenableBuilder(
              listenable: Listenable.merge([widget.controller, _focus]),
              builder: (context, _) {
                final code = widget.controller.text;
                return Row(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < 6; i++)
                      Expanded(
                        child: Container(
                          height: 70,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: AppRadius.field,
                            border: widget.failed
                                ? Border.all(color: c.error, width: 2)
                                : _focus.hasFocus && i == code.length
                                    ? Border.all(color: c.action, width: 2.5)
                                    : Border.all(color: c.border, width: 1.5)),
                          child: Text(i < code.length ? code[i] : '',
                              textScaler: TextScaler.noScaling, style: AppText.title.copyWith(fontSize: 30)),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          Positioned.fill(
            child: Semantics(
              label: widget.label,
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                autofocus: true,
                showCursor: false,
                expands: true,
                maxLines: null,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                style: const TextStyle(color: Colors.transparent),
                decoration: const InputDecoration(
                  filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
                onChanged: (value) {
                  if (value.length == 6) widget.onComplete();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
