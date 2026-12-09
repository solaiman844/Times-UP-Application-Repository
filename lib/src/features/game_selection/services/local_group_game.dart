import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/session_curriculum.dart';
import '../models/session_problem_bank.dart';

/// Host-authoritative group play over the local Wi-Fi/hotspot network.
class LocalGroupGame extends ChangeNotifier {
  static const discoveryPort = 44731;
  static const _protocol = 'times-up-group-v1';
  static const _heartbeatInterval = Duration(seconds: 2);
  static const _heartbeatTimeout = Duration(seconds: 12);

  LocalGroupGame({required this.session, required this.playerName});
  final int session;
  final String playerName;
  final String playerId =
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
  bool isHost = false;
  bool connected = false;
  bool started = false;
  bool finished = false;
  bool disconnected = false;
  String? error;
  String groupName = '';
  String difficulty = 'easy';
  int capacity = 2;
  int index = 0;
  List<SessionItem> problems = [];
  final List<Map<String, dynamic>> answers = [];
  final Map<String, String> members = {};
  final Map<String, Socket> _clients = {};
  final Map<String, DateTime> _lastSeen = {};
  ServerSocket? _server;
  RawDatagramSocket? _discovery;
  Socket? _hostSocket;
  Timer? _heartbeat;
  bool _closed = false;
  int get slotsLeft => capacity - members.length;
  int? get hostPort => _server?.port;
  bool get checked => answers.length > index;
  int get correctCount =>
      answers.where((answer) => answer['correct'] == true).length;
  SessionItem get current => problems[index];

  Future<void> host({
    required String name,
    required int maxPlayers,
    required String level,
  }) async {
    if (maxPlayers < 2 ||
        maxPlayers > 4 ||
        !['easy', 'average', 'hard'].contains(level)) {
      throw ArgumentError('Choose 2–4 players and a valid difficulty.');
    }
    isHost = true;
    groupName = name.trim();
    if (groupName.isEmpty || playerName.trim().isEmpty) {
      throw ArgumentError('Enter a name.');
    }
    capacity = maxPlayers;
    difficulty = level;
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    try {
      _discovery = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryPort,
        reuseAddress: true,
      );
      _discovery!.listen(_onDiscovery, onError: (_) {});
    } catch (_) {
      await _server?.close();
      _server = null;
      rethrow;
    }
    members[playerId] = playerName.trim();
    connected = true;
    _server!.listen(_accept, onError: (_) => _connectionLost());
    _startHeartbeat();
    notifyListeners();
  }

  void _onDiscovery(RawSocketEvent event) {
    if (event != RawSocketEvent.read || _closed) return;
    final packet = _discovery?.receive();
    if (packet == null) return;
    try {
      final message = jsonDecode(utf8.decode(packet.data));
      if (message is! Map ||
          message['protocol'] != _protocol ||
          message['type'] != 'discover' ||
          message['session'] != session ||
          started) {
        return;
      }
      final response = utf8.encode(
        jsonEncode({
          'protocol': _protocol,
          'type': 'host',
          'name': groupName,
          'session': session,
          'port': _server!.port,
          'players': members.length,
          'capacity': capacity,
          'difficulty': difficulty,
        }),
      );
      _discovery?.send(response, packet.address, packet.port);
    } catch (_) {}
  }

  static Future<List<LocalGroupHost>> discover(
    int session, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;
    final found = <String, LocalGroupHost>{};
    final subscription = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final packet = socket.receive();
      if (packet == null) return;
      try {
        final value = jsonDecode(utf8.decode(packet.data));
        if (value is! Map ||
            value['protocol'] != _protocol ||
            value['type'] != 'host' ||
            value['session'] != session) {
          return;
        }
        final host = LocalGroupHost(
          name: value['name'] as String,
          address: packet.address.address,
          port: value['port'] as int,
          players: value['players'] as int,
          capacity: value['capacity'] as int,
          difficulty: value['difficulty'] as String,
        );
        found['${host.address}:${host.port}'] = host;
      } catch (_) {}
    });
    final request = utf8.encode(
      jsonEncode({
        'protocol': _protocol,
        'type': 'discover',
        'session': session,
      }),
    );
    socket.send(request, InternetAddress('255.255.255.255'), discoveryPort);
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          final bytes = address.address.split('.');
          if (bytes.length == 4) {
            socket.send(
              request,
              InternetAddress('${bytes[0]}.${bytes[1]}.${bytes[2]}.255'),
              discoveryPort,
            );
          }
        }
      }
    } catch (_) {}
    await Future<void>.delayed(timeout);
    await subscription.cancel();
    socket.close();
    return found.values.toList();
  }

  void _accept(Socket socket) {
    String? id;
    final timeout = Timer(const Duration(seconds: 8), () {
      if (id == null) socket.destroy();
    });
    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            try {
              final data = jsonDecode(line);
              if (data is! Map) return;
              if (id == null) {
                final candidate = data['id'];
                final name = data['name'];
                if (data['protocol'] != _protocol ||
                    data['type'] != 'join' ||
                    data['session'] != session ||
                    candidate is! String ||
                    candidate.isEmpty ||
                    name is! String ||
                    name.trim().isEmpty ||
                    started ||
                    members.length >= capacity ||
                    members.containsKey(candidate)) {
                  _send(socket, {
                    'type': 'rejected',
                    'reason': started
                        ? 'This game has already started.'
                        : 'The group is full or unavailable.',
                  });
                  unawaited(_closeRejected(socket));
                  return;
                }
                id = candidate;
                timeout.cancel();
                _clients[id!] = socket;
                members[id!] = name.trim();
                _lastSeen[id!] = DateTime.now();
                _broadcastState();
                return;
              }
              _lastSeen[id!] = DateTime.now();
              if (data['type'] == 'answer' &&
                  data['index'] == index &&
                  data['answer'] is int) {
                _submit(data['answer'] as int, id!);
              }
            } catch (_) {}
          },
          onError: (_) {
            timeout.cancel();
            if (id != null) _removeClient(id!);
          },
          onDone: () {
            timeout.cancel();
            if (id != null) _removeClient(id!);
          },
          cancelOnError: true,
        );
  }

  static Future<void> _closeRejected(Socket socket) async {
    try {
      await socket.flush();
      await socket.close();
    } catch (_) {
      socket.destroy();
    }
  }

  Future<void> join(LocalGroupHost host) async {
    if (playerName.trim().isEmpty) throw ArgumentError('Enter your name.');
    final socket = await Socket.connect(
      host.address,
      host.port,
      timeout: const Duration(seconds: 8),
    );
    if (_closed) {
      socket.destroy();
      return;
    }
    _hostSocket = socket;
    final accepted = Completer<void>();
    _lastSeen['host'] = DateTime.now();
    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            try {
              final data = jsonDecode(line);
              if (data is! Map) return;
              _lastSeen['host'] = DateTime.now();
              if (data['type'] == 'rejected') {
                if (!accepted.isCompleted) {
                  accepted.completeError(StateError('${data['reason']}'));
                }
                socket.destroy();
              } else if (data['type'] == 'state') {
                _applyState(data);
                if (!accepted.isCompleted) accepted.complete();
              } else if (data['type'] == 'ping') {
                _send(socket, {'type': 'pong'});
              }
            } catch (_) {}
          },
          onError: (Object e) {
            if (!accepted.isCompleted) accepted.completeError(e);
            _connectionLost();
          },
          onDone: () {
            if (!accepted.isCompleted) {
              accepted.completeError(StateError('Host disconnected.'));
            }
            _connectionLost();
          },
          cancelOnError: true,
        );
    _send(socket, {
      'protocol': _protocol,
      'type': 'join',
      'session': session,
      'id': playerId,
      'name': playerName.trim(),
    });
    try {
      await accepted.future.timeout(const Duration(seconds: 8));
      _startHeartbeat();
    } catch (_) {
      socket.destroy();
      rethrow;
    }
  }

  void start() {
    if (!isHost || !connected || started || members.length < 2) return;
    problems = SessionProblemBank.draw(session, groupLevel: difficulty);
    started = true;
    _broadcastState();
  }

  void submit(int answer) {
    if (!started || finished || checked || !connected) return;
    if (isHost) {
      _submit(answer, playerId);
    } else {
      _send(_hostSocket, {'type': 'answer', 'index': index, 'answer': answer});
    }
  }

  void _submit(int answer, String id) {
    if (!started || finished || checked || !members.containsKey(id)) return;
    answers.add({
      'item': index,
      'answer': answer,
      'expected': current.answer,
      'correct': answer == current.answer,
      'prompt': '${current.a} × ${current.b}',
      'player': members[id],
    });
    _broadcastState();
  }

  void next() {
    if (!isHost || !checked || finished) return;
    if (index == problems.length - 1) {
      finished = true;
    } else {
      index++;
    }
    _broadcastState();
  }

  void _broadcastState() {
    if (_closed) return;
    final state = {
      'type': 'state',
      'name': groupName,
      'capacity': capacity,
      'difficulty': difficulty,
      'members': members,
      'started': started,
      'finished': finished,
      'index': index,
      'problems': problems.map((item) => item.toJson()).toList(),
      'answers': answers,
    };
    for (final client in _clients.values.toList()) {
      _send(client, state);
    }
    notifyListeners();
  }

  void _applyState(Map data) {
    groupName = data['name'] as String;
    capacity = data['capacity'] as int;
    difficulty = data['difficulty'] as String;
    members
      ..clear()
      ..addAll(Map<String, String>.from(data['members'] as Map));
    started = data['started'] == true;
    finished = data['finished'] == true;
    index = data['index'] as int;
    problems = SessionProblemBank.restore(data['problems'] as List);
    answers
      ..clear()
      ..addAll(
        (data['answers'] as List).map(
          (a) => Map<String, dynamic>.from(a as Map),
        ),
      );
    connected = true;
    disconnected = false;
    if (!_closed) notifyListeners();
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(_heartbeatInterval, (_) {
      final now = DateTime.now();
      if (isHost) {
        for (final id in _clients.keys.toList()) {
          if (now.difference(_lastSeen[id] ?? now) > _heartbeatTimeout) {
            _clients[id]?.destroy();
            _removeClient(id);
          } else {
            _send(_clients[id], {'type': 'ping'});
          }
        }
      } else if (now.difference(_lastSeen['host'] ?? now) > _heartbeatTimeout) {
        _hostSocket?.destroy();
        _connectionLost();
      } else {
        _send(_hostSocket, {'type': 'ping'});
      }
    });
  }

  static void _send(Socket? socket, Map<String, dynamic> message) {
    if (socket == null) return;
    try {
      socket.write('${jsonEncode(message)}\n');
    } catch (_) {}
  }

  void _removeClient(String id) {
    if (_clients.remove(id) == null) return;
    members.remove(id);
    _lastSeen.remove(id);
    _broadcastState();
  }

  void _connectionLost() {
    if (_closed || disconnected) return;
    connected = false;
    if (finished) {
      _heartbeat?.cancel();
      notifyListeners();
      return;
    }
    disconnected = true;
    _heartbeat?.cancel();
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _heartbeat?.cancel();
    _discovery?.close();
    _server?.close();
    _hostSocket?.destroy();
    for (final socket in _clients.values.toList()) {
      unawaited(_closeRejected(socket));
    }
    _clients.clear();
    super.dispose();
  }
}

class LocalGroupHost {
  const LocalGroupHost({
    required this.name,
    required this.address,
    required this.port,
    required this.players,
    required this.capacity,
    required this.difficulty,
  });
  final String name, address, difficulty;
  final int port, players, capacity;
}
