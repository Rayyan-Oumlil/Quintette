import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../drawings.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Three short steps, used at sign-up and to edit the profile later.
class ProfileFlow extends StatefulWidget {
  const ProfileFlow({super.key, this.me});

  /// Null at sign-up.
  final Me? me;

  @override
  State<ProfileFlow> createState() => _ProfileFlowState();
}

class _ProfileFlowState extends State<ProfileFlow> with Acting {
  late final ProfileDraft _draft = widget.me == null ? ProfileDraft() : ProfileDraft.from(widget.me!);
  late final _name = TextEditingController(text: _draft.firstName);
  int _step = 0;
  bool _womenOnlyConsent = false;

  bool get _needsWomenOnlyConsent => _draft.womenOnly && !(widget.me?.womenOnly ?? false);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _next() {
    if (_step == 0) {
      final name = _name.text.trim();
      if (!RegExp(r"^\p{L}[\p{L} '’.\-]{0,29}$", unicode: true).hasMatch(name)) {
        setState(() => errorCode = 'bad_first_name');
        return;
      }
      _draft.firstName = name;
    }
    setState(() {
      errorCode = null;
      _step++;
    });
  }

  Future<void> _save() async {
    final state = AppScope.read(context);
    final l = L10n.of(context);
    _draft.consents = {...state.consents, if (_needsWomenOnlyConsent && _womenOnlyConsent) 'women_only'};
    if (!await act(() => state.backend.saveProfile(_draft, locale: l.localeName))) return;
    if (widget.me == null) {
      await state.start();
    } else {
      await state.refresh();
      if (mounted) {
        toast(context, l.saved);
        Navigator.pop(context);
      }
    }
  }

  void _toggle(Set<String> set, String code) =>
      setState(() => set.contains(code) ? set.remove(code) : set.add(code));

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step--);
      },
      child: switch (_step) {
        0 => ScreenFrame(
            key: const ValueKey(0),
            back: widget.me != null,
            step: (1, 3, l.profileStep(1)),
            actions: [AppButton(l.continueLabel, onPressed: _draft.languages.isEmpty ? null : _next)],
            children: [
              ScreenTitle(l.nameTitle),
              LabeledField(
                label: l.firstName,
                controller: _name,
                hint: l.firstNameHint,
                help: l.firstNameHelp,
                maxLength: 30,
                error: errorCode == null ? null : l.error(errorCode!),
              ),
              Text(l.languagesTitle, style: AppText.bodyStrong),
              ChoiceChips(
                options: languageCodes,
                label: l.language,
                chosen: _draft.languages,
                onTap: (code) => _toggle(_draft.languages, code),
              ),
              SupportText(l.languagesHelp, small: true),
            ],
          ),
        1 => ScreenFrame(
            key: const ValueKey(1),
            back: true,
            step: (2, 3, l.profileStep(2)),
            actions: [AppButton(l.continueLabel, onPressed: _next)],
            children: [
              ScreenTitle(l.interestsTitle),
              SupportText(l.interestsBody),
              CardGrid(
                columns: 2,
                children: [
                  for (final (code, thing) in const [
                    ('coffee', Thing.cup),
                    ('study_food', Thing.food),
                    ('board_games', Thing.games),
                    ('sports', Thing.ball),
                    ('city', Thing.walk),
                  ])
                    PictureTile(
                      big: true,
                      thing: thing,
                      label: l.choice(code),
                      chosen: _draft.interests.contains(code),
                      onTap: () => _toggle(_draft.interests, code),
                    ),
                ],
              ),
            ],
          ),
        _ => ScreenFrame(
            key: const ValueKey(2),
            back: true,
            step: (3, 3, l.profileStep(3)),
            actions: [
              ?errorLine,
              AppButton(
                widget.me == null ? l.finish : l.save,
                busy: busy,
                onPressed: _needsWomenOnlyConsent && !_womenOnlyConsent ? null : _save,
              ),
            ],
            children: [
              ScreenTitle(l.groupKindTitle),
              RadioCard(
                title: l.anyGroup,
                body: l.anyGroupBody,
                chosen: !_draft.womenOnly,
                onTap: () => setState(() => _draft.womenOnly = false),
              ),
              RadioCard(
                title: l.womenOnly,
                body: l.womenOnlyBody,
                chosen: _draft.womenOnly,
                onTap: () => setState(() => _draft.womenOnly = true),
              ),
              if (_needsWomenOnlyConsent)
                CheckRow(
                  label: l.womenOnlyConsent,
                  value: _womenOnlyConsent,
                  onChanged: (on) => setState(() => _womenOnlyConsent = on),
                ),
              SupportText(l.womenOnlyNote, small: true),
            ],
          ),
      },
    );
  }
}
