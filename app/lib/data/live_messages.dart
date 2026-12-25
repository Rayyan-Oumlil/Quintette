import 'dart:async';

import 'models.dart';

/// Starts listening for changes and returns how to stop.
///
/// [onReady] is called each time changes really start to arrive, so also after
/// a lost connection.
typedef ListenToMessages = Future<void> Function() Function({
  required void Function() onReady,
  required void Function(Message message) onMessage,
  required void Function(String id) onDeleted,
  required void Function(Object error) onError,
});

/// The messages of a chat, oldest first, kept up to date.
///
/// They are loaded at once, then again when changes start to arrive: a message
/// sent between the two would otherwise be missing until the chat is reopened.
Stream<List<Message>> liveMessages({
  required Future<List<Message>> Function() load,
  required ListenToMessages listen,
}) {
  late final StreamController<List<Message>> controller;
  late final Future<void> Function() stop;
  // Null until the first load, so that a part of the chat never shows as the whole.
  Map<String, Message>? shown;
  // What changed while a load was under way, which its answer may not know yet.
  final changes = <int, Map<String, Message?>>{};
  var started = 0;
  var finished = 0;

  void show() => controller.add([...shown!.values]..sort((a, b) {
      final byTime = a.sentAt.compareTo(b.sentAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    }));

  void apply(Map<String, Message> messages, String id, Message? message) =>
      message == null ? messages.remove(id) : messages[id] = message;

  void change(String id, Message? message) {
    if (controller.isClosed) return;
    for (final missed in changes.values) {
      missed[id] = message;
    }
    if (shown case final messages?) {
      apply(messages, id, message);
      show();
    }
  }

  void fail(Object error) {
    if (!controller.isClosed) controller.addError(error);
  }

  Future<void> reload() async {
    if (controller.isClosed) return;
    final turn = ++started;
    final missed = changes[turn] = {};
    try {
      final messages = {for (final m in await load()) m.id: m};
      // A later load has already answered.
      if (controller.isClosed || turn < finished) return;
      finished = turn;
      missed.forEach((id, message) => apply(messages, id, message));
      shown = messages;
      show();
    } catch (error) {
      fail(error);
    } finally {
      changes.remove(turn);
    }
  }

  controller = StreamController(
    onListen: () {
      stop = listen(
        onReady: reload,
        onMessage: (message) => change(message.id, message),
        onDeleted: (id) => change(id, null),
        onError: fail,
      );
      reload();
    },
    onCancel: () {
      unawaited(controller.close());
      return stop();
    },
  );
  return controller.stream;
}
