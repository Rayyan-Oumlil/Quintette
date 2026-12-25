import 'dart:async';

import 'package:campus_meetups/data/live_messages.dart';
import 'package:campus_meetups/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Message message(String id, int minute, {bool hidden = false}) => Message(
    id: id, from: 'ines', body: id, sentAt: DateTime.utc(2026, 12, 30, 10, minute), hidden: hidden);

/// A server whose changes only arrive once it says it is ready.
class FakeServer {
  final List<Message> stored = [];
  final List<Completer<List<Message>>> loads = [];
  final List<List<String>> shown = [];
  final List<Object> errors = [];
  late void Function() ready;
  late void Function(Message) send;
  late void Function(String) delete;
  bool stopped = false;
  late final StreamSubscription<List<Message>> screen;

  void open() => screen = liveMessages(
        load: () {
          loads.add(Completer());
          return loads.last.future;
        },
        listen: ({required onReady, required onMessage, required onDeleted, required onError}) {
          ready = onReady;
          send = onMessage;
          delete = onDeleted;
          return () async => stopped = true;
        },
      ).listen((m) => shown.add([for (final x in m) x.hidden ? '${x.id} hidden' : x.id]), onError: errors.add);

  Future<void> answer(int load, List<Message> messages) {
    loads[load].complete(messages);
    return pumpEventQueue();
  }
}

void main() {
  test('a message sent before changes arrive still shows', () async {
    final server = FakeServer()..open();
    await server.answer(0, []);
    expect(server.shown, [<String>[]]);
    // Inès writes now. Nobody is told, because changes do not arrive yet.
    server.ready();
    await server.answer(1, [message('hello', 1)]);
    expect(server.shown.last, ['hello']);
  });

  test('a change during a load is kept', () async {
    final server = FakeServer()..open();
    server.send(message('new', 2));
    await pumpEventQueue();
    expect(server.shown, isEmpty, reason: 'the rest of the chat is still loading');
    server.delete('gone');
    await server.answer(0, [message('gone', 0), message('old', 1)]);
    expect(server.shown.last, ['old', 'new']);
  });

  test('a slow first load does not undo the second', () async {
    final server = FakeServer()..open();
    server.ready();
    await server.answer(1, [message('a', 1), message('b', 2)]);
    await server.answer(0, []);
    expect(server.shown.last, ['a', 'b']);
  });

  test('changes add, replace and remove, oldest first', () async {
    final server = FakeServer()..open();
    await server.answer(0, [message('b', 2)]);
    server
      ..send(message('a', 1))
      ..send(message('b', 2, hidden: true));
    await pumpEventQueue();
    expect(server.shown.last, ['a', 'b hidden']);
    server.delete('a');
    await pumpEventQueue();
    expect(server.shown.last, ['b hidden']);
  });

  test('a failed load is reported, and leaving stops everything', () async {
    final server = FakeServer()..open();
    server.loads.first.completeError('offline');
    await pumpEventQueue();
    expect(server.errors, ['offline']);
    await server.screen.cancel();
    expect(server.stopped, isTrue);
    server
      ..ready()
      ..send(message('late', 3));
    expect(server.loads, hasLength(1));
  });
}
