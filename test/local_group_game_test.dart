import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:math_world/src/features/game_selection/services/local_group_game.dart';

Future<void> waitFor(LocalGroupGame game, bool Function() condition) async {
  if (condition()) return;
  final done = Completer<void>();
  void listener() {
    if (condition() && !done.isCompleted) done.complete();
  }

  game.addListener(listener);
  try {
    if (condition() && !done.isCompleted) done.complete();
    await done.future.timeout(const Duration(seconds: 5));
  } finally {
    game.removeListener(listener);
  }
}

void main() {
  test(
    'hotspot host advertises, limits players and synchronizes a shared game',
    () async {
      final host = LocalGroupGame(session: 7, playerName: 'Pay');
      final first = LocalGroupGame(session: 7, playerName: 'Ana');
      final second = LocalGroupGame(session: 7, playerName: 'Bo');
      final rejected = LocalGroupGame(session: 7, playerName: 'Extra');
      var hostDisposed = false;
      addTearDown(() {
        rejected.dispose();
        second.dispose();
        first.dispose();
        if (!hostDisposed) host.dispose();
      });
      await host.host(name: 'Pay', maxPlayers: 3, level: 'average');
      final socket = await RawDatagramSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      addTearDown(socket.close);
      final response = Completer<Datagram>();
      final subscription = socket.listen((event) {
        if (event == RawSocketEvent.read) {
          final packet = socket.receive();
          if (packet != null && !response.isCompleted) {
            response.complete(packet);
          }
        }
      });
      socket.send(
        utf8.encode(
          jsonEncode({
            'protocol': 'times-up-group-v1',
            'type': 'discover',
            'session': 7,
          }),
        ),
        InternetAddress.loopbackIPv4,
        LocalGroupGame.discoveryPort,
      );
      final packet = await response.future.timeout(const Duration(seconds: 5));
      final advertisement = jsonDecode(utf8.decode(packet.data)) as Map;
      await subscription.cancel();
      expect(advertisement['name'], 'Pay');
      expect(advertisement['capacity'], 3);
      expect(advertisement['difficulty'], 'average');
      final endpoint = LocalGroupHost(
        name: 'Pay',
        address: '127.0.0.1',
        port: host.hostPort!,
        players: 1,
        capacity: 3,
        difficulty: 'average',
      );
      await first.join(endpoint);
      await second.join(endpoint);
      await waitFor(first, () => first.members.length == 3);
      expect(host.slotsLeft, 0);
      await expectLater(rejected.join(endpoint), throwsA(isA<StateError>()));
      host.start();
      await waitFor(first, () => first.started);
      await waitFor(second, () => second.started);
      expect(
        first.problems.map((item) => item.toJson()).toList(),
        host.problems.map((item) => item.toJson()).toList(),
      );
      expect(first.difficulty, 'average');
      first.submit(host.current.answer);
      await waitFor(second, () => second.checked);
      expect(host.answers.single['correct'], isTrue);
      expect(second.answers.single['player'], 'Ana');
      host.next();
      await waitFor(first, () => first.index == 1);
      await waitFor(second, () => second.index == 1);
      expect(second.index, 1);
      for (var i = 1; i < host.problems.length; i++) {
        host.submit(host.current.answer);
        host.next();
      }
      await waitFor(first, () => first.finished);
      expect(first.correctCount, 20);
      expect(first.answers, hasLength(20));
      host.dispose();
      hostDisposed = true;
      await waitFor(first, () => !first.connected);
      expect(first.connected, isFalse);
      expect(first.finished, isTrue);
    },
  );

  test('losing the host during play disconnects each joiner', () async {
    final host = LocalGroupGame(session: 8, playerName: 'Host');
    final joiner = LocalGroupGame(session: 8, playerName: 'Learner');
    var hostDisposed = false;
    addTearDown(() {
      joiner.dispose();
      if (!hostDisposed) host.dispose();
    });
    await host.host(name: 'Team', maxPlayers: 2, level: 'hard');
    await joiner.join(
      LocalGroupHost(
        name: 'Team',
        address: '127.0.0.1',
        port: host.hostPort!,
        players: 1,
        capacity: 2,
        difficulty: 'hard',
      ),
    );
    host.start();
    await waitFor(joiner, () => joiner.started);
    host.dispose();
    hostDisposed = true;
    await waitFor(joiner, () => joiner.disconnected);
    expect(joiner.connected, isFalse);
    expect(joiner.finished, isFalse);
  });
}
