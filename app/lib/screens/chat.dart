import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'cards.dart';
import 'safety.dart';

/// A message written here that the server has not confirmed yet.
class _Outgoing {
  _Outgoing(this.body);

  final String id = newId();
  final String body;
  String? errorCode;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.group, this.draft = ''});

  final Group group;
  final String draft;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final _input = TextEditingController(text: widget.draft);
  late final AppState _state = AppScope.read(context);
  StreamSubscription<List<Message>>? _subscription;
  Timer? _reconnect;
  List<Message>? _messages;
  bool _failed = false;
  final List<_Outgoing> _outgoing = [];

  /// People who were not in the group when their message came in.
  final Set<String> _asked = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_subscription == null) _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = _state.backend.messages(widget.group.id).listen(
      (messages) {
        setState(() {
          _messages = messages;
          _failed = false;
          _outgoing.removeWhere((o) => messages.any((m) => m.id == o.id));
        });
        _askWhoIsNew(messages);
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _failed = true);
        _reconnect?.cancel();
        _reconnect = Timer(const Duration(seconds: 5), _listen);
      },
    );
  }

  /// Someone from standby can write before the app has heard of them.
  void _askWhoIsNew(List<Message> messages) {
    final known = {..._asked, for (final m in _groupIn(_state).members) m.id};
    final unknown = {for (final m in messages) m.from}.difference(known);
    if (unknown.isEmpty) return;
    _asked.addAll(unknown);
    _state.refresh();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _reconnect?.cancel();
    _input.dispose();
    super.dispose();
  }

  /// The group as it is now: a seat can change hands while the chat is open.
  Group _groupIn(AppState state) =>
      state.groups?.where((g) => g.id == widget.group.id && g.members.isNotEmpty).firstOrNull ?? widget.group;

  void _submit() {
    final body = _input.text.trim();
    if (body.isEmpty) return;
    _input.clear();
    final message = _Outgoing(body);
    setState(() => _outgoing.add(message));
    _send(message);
  }

  Future<void> _send(_Outgoing message) async {
    setState(() => message.errorCode = null);
    try {
      await _state.backend.sendMessage(id: message.id, groupId: widget.group.id, body: message.body);
    } on BackendException catch (e) {
      if (mounted) setState(() => message.errorCode = e.code);
    }
  }

  void _showActions(Message message, Member? member) {
    final l = L10n.of(context);
    final group = _groupIn(_state);
    // People who have left have no name here, but can still be reported and blocked.
    final author = member ?? Member(id: message.from, firstName: l.someoneWhoLeft, university: '');
    showModalBottomSheet<void>(
      context: context,
      // Large text can need more than half of a small phone.
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Row(
                spacing: 12,
                children: [
                  if (member != null)
                    Avatar(
                      name: author.firstName,
                      index: [for (final m in group.members) if (m.id != _state.me?.id) m.id].indexOf(author.id),
                      size: 44),
                  Expanded(child: Text(l.messageFrom(author.firstName), style: AppText.title)),
                ],
              ),
              AppButton(l.reportMessage, kind: ButtonKind.secondary, onPressed: () {
                Navigator.pop(sheet);
                open(context, ReportScreen(group: group, person: author, messageId: message.id));
              }),
              AppButton(l.blockName(author.firstName), kind: ButtonKind.danger, onPressed: () {
                Navigator.pop(sheet);
                open(context, BlockScreen(group: group, person: author));
              }),
              AppButton(l.close, kind: ButtonKind.text, onPressed: () => Navigator.pop(sheet)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final c = context.colors;
    final g = _groupIn(AppScope.of(context));
    final messages = _messages;
    final others = [for (final m in g.members) if (m.id != _state.me?.id) m];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Row(
                    spacing: 12,
                    children: [
                      const BackArrow(),
                      Expanded(
                        child: Column(
                          children: [
                            Semantics(
                              header: true,
                              child: Text(l.dayAndTime(g.startsAt),
                                  style: AppText.heading, textAlign: TextAlign.center)),
                            if (others.length > 1)
                              Text(l.youAndOthers(others.length),
                                  textAlign: TextAlign.center,
                                  style: AppText.support.copyWith(color: c.textSecondary, fontSize: 14)),
                          ],
                        ),
                      ),
                      RoundButton(
                        icon: Icons.shield_outlined,
                        label: l.safety,
                        onPressed: () => open(context, ReportScreen(group: g)),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: messages == null
                      ? Padding(
                          padding: const EdgeInsets.all(20),
                          child: _failed ? ErrorLine(l.offline) : const LoadingShapes([60, 60, 60]),
                        )
                      : ListView(
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                          children: [
                            for (final o in _outgoing.reversed)
                              _MyBubble(
                                body: o.body,
                                note: o.errorCode == null ? l.sending : null,
                                error: switch (o.errorCode) {
                                  null => null,
                                  'offline' || 'unknown' => l.notSentRetry,
                                  final code => l.error(code),
                                },
                                onTap: o.errorCode == null ? null : () => _send(o),
                              ),
                            for (final (i, m) in messages.indexed.toList().reversed) ...[
                              if (m.from == _state.me?.id)
                                _MyBubble(body: m.hidden ? l.messageHidden : m.body, hidden: m.hidden)
                              else
                                _OtherBubble(
                                  message: m,
                                  // Someone who has left the group keeps their messages, without a name.
                                  author: others.where((o) => o.id == m.from).firstOrNull,
                                  index: others.indexWhere((o) => o.id == m.from),
                                  onAction: _showActions,
                                ),
                              // The list is reversed, so the day goes after its first message.
                              if (i == 0 || !_sameDay(messages[i - 1], m)) _DayLabel(m.sentAt.toLocal()),
                            ],
                            if (messages.isEmpty && _outgoing.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12), child: SupportText(l.chatEmpty)),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: PaperCard(
                                title: l.firstQuestion,
                                question: l.card1,
                                onTap: () => open(context, const CardsScreen())),
                            ),
                          ],
                        ),
                ),
                if (_failed && messages != null)
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: ErrorLine(l.offline)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 10,
                    children: [
                      Expanded(
                        child: Semantics(
                          label: l.messageLabel,
                          child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 5,
                            maxLength: 1000,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              hintText: l.messageHint,
                              counterText: '',
                              enabledBorder: OutlineInputBorder(
                                borderRadius: AppRadius.round, borderSide: BorderSide(color: c.border, width: 1.5)),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: AppRadius.round, borderSide: BorderSide(color: c.accentText, width: 2.5)),
                            ),
                          ),
                        ),
                      ),
                      IconButton.filled(
                        tooltip: l.send,
                        onPressed: _submit,
                        style: IconButton.styleFrom(
                          fixedSize: const Size(58, 58), backgroundColor: c.action, foregroundColor: c.onAction),
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

bool _sameDay(Message a, Message b) => DateUtils.isSameDay(a.sentAt.toLocal(), b.sentAt.toLocal());

class _DayLabel extends StatelessWidget {
  const _DayLabel(this.day);

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final now = AppScope.read(context).backend.now().toLocal();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        DateUtils.isSameDay(day, now) ? l.today : l.date(day),
        textAlign: TextAlign.center,
        style: AppText.support.copyWith(fontSize: 14, color: context.colors.textSecondary)),
    );
  }
}

class _MyBubble extends StatelessWidget {
  const _MyBubble({required this.body, this.note, this.error, this.onTap, this.hidden = false});

  final String body;
  final String? note;
  final String? error;
  final VoidCallback? onTap;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 60),
      child: Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Bubble(
                mine: true,
                hidden: hidden,
                child: Text(body, style: AppText.body.copyWith(color: hidden ? c.textSecondary : c.onAction)),
              ),
              if (note != null) Text(note!, style: AppText.caption.copyWith(color: c.textSecondary)),
              if (error != null)
                Padding(padding: const EdgeInsets.only(top: 4), child: ErrorLine(error!)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OtherBubble extends StatelessWidget {
  const _OtherBubble({required this.message, required this.author, required this.index, required this.onAction});

  final Message message;
  final Member? author;
  final int index;
  final void Function(Message, Member?) onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = L10n.of(context);
    final author = this.author;
    void act() => onAction(message, author);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, right: 40),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 10,
        children: [
          if (author != null) Avatar(name: author.firstName, index: index) else const SizedBox(width: 34),
          Flexible(
            child: Semantics(
              onLongPressHint: l.safety,
              child: GestureDetector(
                onLongPress: act,
                onSecondaryTap: act,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (author != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 14, bottom: 4),
                        child: Text(author.firstName, style: AppText.caption.copyWith(color: c.textSecondary)),
                      ),
                    _Bubble(
                      mine: false,
                      hidden: message.hidden,
                      child: Text(message.hidden ? l.messageHidden : message.body,
                          style: AppText.body.copyWith(height: 1.35, color: message.hidden ? c.textSecondary : null)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.mine, required this.hidden, required this.child});

  final bool mine;
  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const round = Radius.circular(22);
    const tail = Radius.circular(7);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: hidden ? null : (mine ? c.action : c.surface),
        border: hidden || !mine ? Border.all(color: hidden ? c.border : c.divider) : null,
        borderRadius: BorderRadius.only(
          topLeft: round, topRight: round, bottomLeft: mine ? round : tail, bottomRight: mine ? tail : round),
      ),
      child: child,
    );
  }
}
