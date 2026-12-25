import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';

class _Danger extends StatelessWidget {
  const _Danger();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(border: Border.all(color: c.error, width: 2), borderRadius: AppRadius.card),
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(L10n.of(context).danger, style: AppText.bodyStrong)),
          FilledButton(
            onPressed: () => launchUrl(Uri.parse('tel:911')),
            style: FilledButton.styleFrom(
              backgroundColor: c.error, foregroundColor: c.background, minimumSize: const Size(72, 52)),
            child: const Text('911', style: AppText.bodyStrong),
          ),
        ],
      ),
    );
  }
}

/// Reason, person, details, sent. What is written stays after a failure.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.group, this.person, this.messageId});

  final Group group;
  final Member? person;
  final String? messageId;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> with Acting {
  final _id = newId();
  final _details = TextEditingController();
  late Member? _person = widget.person;
  String? _reason;
  bool _block = false;
  bool _sent = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final state = AppScope.read(context);
    final ok = await act(() => state.backend.sendReport(
          id: _id,
          groupId: widget.group.id,
          reason: _reason!,
          details: _details.text,
          personId: _person?.id,
          messageId: widget.messageId,
          block: _block && _person != null,
        ));
    if (ok && mounted) setState(() => _sent = true);
    if (ok) await state.refresh();
  }

  void _close() => Navigator.of(context).popUntil((route) => route.isFirst);

  Future<void> _leave() async {
    final state = AppScope.read(context);
    if (!await act(() => state.backend.respond(widget.group.id, coming: false))) return;
    await state.refresh();
    if (mounted) _close();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = L10n.of(context);
    if (_sent) {
      final blocked = _block && _person != null;
      const seated = {SeatStatus.invited, SeatStatus.standby, SeatStatus.confirmed};
      final canLeave = !blocked &&
          seated.contains(widget.group.mySeat) &&
          widget.group.status != GroupStatus.cancelled &&
          state.backend.now().isBefore(widget.group.startsAt.instant);
      return ScreenFrame(
        actions: [
          ?errorLine,
          if (canLeave) AppButton(l.leaveGroup, kind: ButtonKind.secondary, busy: busy, onPressed: _leave),
          AppButton(l.done, onPressed: _close),
        ],
        children: [
          const SizedBox(height: 24),
          const IconBadge(Icons.check_rounded),
          ScreenTitle(l.reportSentTitle, size: 36),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.nextSteps, style: AppText.bodyStrong),
                SupportText(l.reportSentBody),
                if (blocked) SupportText(l.reportSentBlocked),
              ],
            ),
          ),
          if (canLeave) Text(l.leaveGroupHint),
        ],
      );
    }
    final reason = _reason;
    if (reason == null) {
      return ScreenFrame(
        back: true,
        children: [
          ScreenTitle(l.whatHappened, size: 36),
          const _Danger(),
          RowsCard(
            children: [
              for (final code in reasonCodes) LinkRow(l.reason(code), onTap: () => setState(() => _reason = code)),
            ],
          ),
        ],
      );
    }
    final others = [for (final m in widget.group.members) if (m.id != state.me?.id) m];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _reason = null);
      },
      child: ScreenFrame(
        back: true,
        actions: [?errorLine, AppButton(l.sendReport, busy: busy, onPressed: _send)],
        children: [
          SupportText(l.reason(reason)),
          // Someone who has left the group is no longer shown its people.
          if (widget.person == null && others.isNotEmpty) ...[
            Text(l.aboutWho, style: AppText.bodyStrong),
            ChoiceChips(
              options: [for (final m in others) m.id, ''],
              label: (id) =>
                  id.isEmpty ? l.aboutNobody : others.firstWhere((m) => m.id == id).firstName,
              chosen: {_person?.id ?? ''},
              onTap: (id) => setState(() {
                _person = others.where((m) => m.id == id).firstOrNull;
                _block = false;
              }),
            ),
          ],
          ScreenTitle(l.addDetailsTitle, size: 36),
          LabeledField(label: l.details, controller: _details, lines: 5, maxLength: 4000),
          if (_person != null)
            CheckRow(
              label: l.alsoBlock(_person!.firstName),
              value: _block,
              onChanged: (on) => setState(() => _block = on),
            ),
          SupportText(l.reportPrivacy, small: true),
        ],
      ),
    );
  }
}

class BlockScreen extends StatefulWidget {
  const BlockScreen({super.key, required this.group, required this.person});

  final Group group;
  final Member person;

  @override
  State<BlockScreen> createState() => _BlockScreenState();
}

class _BlockScreenState extends State<BlockScreen> with Acting {
  Future<void> _block() async {
    final state = AppScope.read(context);
    if (!await act(() => state.backend.block(widget.person.id))) return;
    await state.refresh();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final name = widget.person.firstName;
    return StateScreen(
      icon: Icons.shield_outlined,
      title: l.blockTitle(name),
      body: l.blockBody(name),
      back: true,
      actions: [
        ?errorLine,
        AppButton(l.block, kind: ButtonKind.danger, busy: busy, onPressed: _block),
        AppButton(l.alsoReport,
            kind: ButtonKind.secondary,
            onPressed: () => open(context, ReportScreen(group: widget.group, person: widget.person))),
        AppButton(l.cancel, kind: ButtonKind.text, onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}
