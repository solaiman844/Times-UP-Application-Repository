import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/services/storage_service.dart';
import '../models/play_challenge.dart';
import '../services/local_group_game.dart';
import 'session_widgets.dart';

class LocalGroupScreen extends StatefulWidget {
  const LocalGroupScreen({super.key, required this.sessionNumber});
  final int sessionNumber;

  @override
  State<LocalGroupScreen> createState() => _LocalGroupScreenState();
}

class _LocalGroupScreenState extends State<LocalGroupScreen> {
  final _name = TextEditingController();
  final _group = TextEditingController();
  final _address = TextEditingController();
  final _port = TextEditingController();
  final _answer = TextEditingController();
  LocalGroupGame? _game;
  List<LocalGroupHost> _hosts = [];
  String _screen = 'choose';
  String _level = 'easy';
  int _capacity = 4;
  bool _busy = false;
  bool _saved = false;
  bool _saving = false;
  String? _message;
  String _hostAddress = '';
  var _previousIndex = -1;
  var _recordId = 'group-${DateTime.now().microsecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    _name.text = LearningStore.instance.learner;
  }

  @override
  void dispose() {
    _game?.removeListener(_changed);
    _game?.dispose();
    for (final controller in [_name, _group, _address, _port, _answer]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final game = _game!;
    if (game.disconnected) {
      game.removeListener(_changed);
      _game = null;
      scheduleMicrotask(game.dispose);
      setState(() {
        _screen = 'choose';
        _busy = false;
        _message = 'Connection to the host was lost. You have left the game.';
      });
      return;
    }
    if (game.index != _previousIndex) {
      _previousIndex = game.index;
      _answer.clear();
    }
    if (game.finished && !_saved && !_saving) unawaited(_saveResult());
    setState(() {});
  }

  Future<void> _saveResult() async {
    final game = _game;
    if (game == null || _saving || _saved) return;
    _saving = true;
    try {
      if (!LearningStore.instance.reviewModeEnabled) {
        final passed =
            game.correctCount >=
            PlayChallenge.requiredCorrect(game.problems.length);
        await LearningStore.instance.saveSessionRecord({
          'id': _recordId,
          'session': widget.sessionNumber,
          'sector': 'play',
          'level': game.difficulty,
          'group': game.groupName,
          'members': game.members.values.join(', '),
          'points': game.correctCount * 10,
          'passed': passed,
          'requiredCorrect': PlayChallenge.requiredCorrect(
            game.problems.length,
          ),
          'answers': game.answers,
          'problems': game.problems.map((e) => e.toJson()).toList(),
          'date': DateTime.now().toIso8601String(),
        });
        if (passed) {
          await LearningStore.instance.completeSessionActivity(
            widget.sessionNumber,
            5,
          );
        }
      }
      _saved = true;
      if (mounted) setState(() => _message = null);
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Could not save the result. Tap RETRY SAVE.');
      }
    } finally {
      _saving = false;
    }
  }

  Future<void> _host() async {
    if (_name.text.trim().isEmpty || _group.text.trim().isEmpty) {
      setState(() => _message = 'Enter your name and a group name.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final game = LocalGroupGame(
      session: widget.sessionNumber,
      playerName: _name.text,
    );
    try {
      await game.host(name: _group.text, maxPlayers: _capacity, level: _level);
      String address = '';
      try {
        final interfaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4,
          includeLoopback: false,
        );
        final addresses = [
          for (final interface in interfaces)
            ...interface.addresses.map((a) => a.address),
        ];
        address =
            addresses.where((a) => a.startsWith('192.168.')).firstOrNull ??
            addresses
                .where((a) => a.startsWith('172.') || a.startsWith('10.'))
                .firstOrNull ??
            (addresses.isEmpty ? '' : addresses.first);
      } catch (_) {}
      if (!mounted) {
        game.dispose();
        return;
      }
      _game = game..addListener(_changed);
      setState(() {
        _hostAddress = address;
        _screen = 'lobby';
      });
    } catch (e) {
      game.dispose();
      if (mounted) {
        setState(
          () => _message =
              'Could not host a group. Check your hotspot and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final hosts = await LocalGroupGame.discover(widget.sessionNumber);
      if (mounted) {
        setState(() {
          _hosts = hosts;
          if (hosts.isEmpty) {
            _message =
                'No groups found. Connect to the host hotspot and try again, or enter their host address.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Could not search. Check your Wi-Fi connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(LocalGroupHost host) async {
    if (_name.text.trim().isEmpty) {
      setState(() => _message = 'Enter your name first.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final game = LocalGroupGame(
      session: widget.sessionNumber,
      playerName: _name.text,
    );
    try {
      await game.join(host);
      if (!mounted) {
        game.dispose();
        return;
      }
      _game = game..addListener(_changed);
      setState(() => _screen = 'lobby');
    } catch (e) {
      game.dispose();
      if (mounted) {
        setState(
          () => _message =
              'Could not join: ${e.toString().replaceFirst('Bad state: ', '')}',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _leave() {
    _game?.removeListener(_changed);
    _game?.dispose();
    _game = null;
    setState(() {
      _screen = 'choose';
      _message = null;
      _saved = false;
      _previousIndex = -1;
      _recordId = 'group-${DateTime.now().microsecondsSinceEpoch}';
    });
  }

  Widget _button(String label, VoidCallback? onPressed, Color color) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: SessionReferenceButton(
      label: label,
      onPressed: _busy ? null : onPressed,
      color: color,
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboard,
      maxLength: keyboard == null ? 30 : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SessionShell(
    title: 'SESSION ${widget.sessionNumber} • GROUP PLAY',
    language: LessonLanguage.english,
    onLanguageChanged: (_) {},
    hideLanguage: true,
    backNavigation: true,
    children: [
      LessonPanel(
        children: [
          if (_screen == 'choose') ...[
            const Text(
              'PLAY TOGETHER',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: Color(0xFF17354C),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'The host turns on a hotspot. Everyone else connects to it in their phone’s Wi-Fi settings, then joins the group here.',
              textAlign: TextAlign.center,
            ),
            _field(_name, 'Your name'),
            _button(
              'HOST GROUP',
              () => setState(() {
                _screen = 'host';
                _message = null;
              }),
              const Color(0xFF39B87C),
            ),
            _button('JOIN GROUP', () {
              setState(() {
                _screen = 'join';
                _message = null;
              });
              unawaited(_scan());
            }, const Color(0xFF5A9FE8)),
          ] else if (_screen == 'host') ...[
            const Text(
              'HOST A GROUP',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const Text(
              'Turn on your hotspot and ask your groupmates to connect to it.',
            ),
            _field(_group, 'Group or host name (for example, Pay)'),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              initialValue: _capacity,
              decoration: const InputDecoration(
                labelText: 'Total players (including host)',
              ),
              items: [
                for (final n in [2, 3, 4])
                  DropdownMenuItem(value: n, child: Text('$n players')),
              ],
              onChanged: (n) {
                if (n != null) setState(() => _capacity = n);
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: _level,
              decoration: const InputDecoration(labelText: 'Difficulty'),
              items: const [
                DropdownMenuItem(value: 'easy', child: Text('Easy')),
                DropdownMenuItem(value: 'average', child: Text('Medium')),
                DropdownMenuItem(value: 'hard', child: Text('Hard')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _level = v);
              },
            ),
            _button('CREATE GROUP', _host, const Color(0xFF39B87C)),
            _button('BACK', _leave, const Color(0xFFEE6262)),
          ] else if (_screen == 'join') ...[
            const Text(
              'AVAILABLE GROUPS',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            const Text(
              'First connect to the host’s hotspot in Wi-Fi settings. The list shows games on that network.',
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
            for (final host in _hosts)
              Card(
                child: ListTile(
                  title: Text(host.name),
                  subtitle: Text(
                    '${host.players}/${host.capacity} players • ${host.difficulty == 'average' ? 'MEDIUM' : host.difficulty.toUpperCase()}',
                  ),
                  trailing: const Icon(Icons.arrow_forward),
                  enabled: host.players < host.capacity && !_busy,
                  onTap: () => _join(host),
                ),
              ),
            _button('SEARCH AGAIN', _scan, const Color(0xFF5A9FE8)),
            const SizedBox(height: 15),
            const Text(
              'If the group is not listed, ask the host for the address and port shown in their lobby.',
            ),
            _field(_address, 'Host address (IP address)'),
            _field(_port, 'Port', keyboard: TextInputType.number),
            _button('JOIN BY ADDRESS', () {
              final port = int.tryParse(_port.text);
              if (_address.text.trim().isEmpty ||
                  port == null ||
                  port < 1 ||
                  port > 65535) {
                setState(
                  () => _message = 'Enter a valid host address and port.',
                );
                return;
              }
              _join(
                LocalGroupHost(
                  name: '',
                  address: _address.text.trim(),
                  port: port,
                  players: 0,
                  capacity: 4,
                  difficulty: 'easy',
                ),
              );
            }, const Color(0xFF7658D9)),
            _button('BACK', _leave, const Color(0xFFEE6262)),
          ] else if (_game != null)
            ..._groupContent(_game!),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                _message!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.deepOrange,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    ],
  );

  List<Widget> _groupContent(LocalGroupGame game) {
    if (game.finished) {
      final required = PlayChallenge.requiredCorrect(game.problems.length);
      return [
        const Text(
          'GROUP GAME COMPLETE',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        Text(
          '${game.correctCount} / ${game.problems.length} correct',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24),
        ),
        Text(
          game.correctCount >= required
              ? 'Great teamwork!'
              : 'Practice together and try again.',
          textAlign: TextAlign.center,
        ),
        if (_saving) const Center(child: CircularProgressIndicator()),
        if (!_saved && !_saving)
          _button('RETRY SAVE', _saveResult, const Color(0xFF7658D9)),
        _button(
          'BACK TO SESSION',
          _saved ? () => goBackToSession(context, widget.sessionNumber) : null,
          const Color(0xFFEE6262),
        ),
      ];
    }
    if (!game.started) {
      return [
        Text(
          game.groupName,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        Text(
          '${game.members.length}/${game.capacity} players • ${game.slotsLeft} slots left',
          textAlign: TextAlign.center,
        ),
        Text(
          'Difficulty: ${game.difficulty == 'average' ? 'MEDIUM' : game.difficulty.toUpperCase()}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        for (final name in game.members.values)
          ListTile(
            leading: const Icon(Icons.person, color: Color(0xFF7658D9)),
            title: Text(name),
          ),
        if (game.isHost) ...[
          Text(
            'Host address: ${_hostAddress.isEmpty ? 'Unavailable on this device' : _hostAddress}\nPort: ${game.hostPort}',
            textAlign: TextAlign.center,
          ),
          const Text(
            'Share the address and port if your group cannot find you automatically.',
            textAlign: TextAlign.center,
          ),
          _button(
            'START GAME',
            game.members.length >= 2 ? game.start : null,
            const Color(0xFF39B87C),
          ),
          if (game.members.length < 2)
            const Text(
              'Waiting for at least one groupmate.',
              textAlign: TextAlign.center,
            ),
        ] else
          const Text(
            'Waiting for the host to start.',
            textAlign: TextAlign.center,
          ),
        _button('LEAVE GROUP', _leave, const Color(0xFFEE6262)),
      ];
    }
    final item = game.current;
    final last = game.checked ? game.answers[game.index] : null;
    return [
      Text(
        '${game.groupName} • ${game.index + 1}/${game.problems.length}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
      ),
      Text(
        'Group score: ${game.correctCount}/${game.problems.length}',
        textAlign: TextAlign.center,
      ),
      ProductDisplay(item: item, vertical: true),
      if (last == null) ...[
        _field(_answer, 'Group answer', keyboard: TextInputType.number),
        _button('SUBMIT ANSWER', () {
          final answer = int.tryParse(_answer.text);
          if (answer == null) {
            setState(() => _message = 'Enter a number first.');
            return;
          }
          setState(() => _message = null);
          game.submit(answer);
        }, const Color(0xFF39B87C)),
        const Text(
          'Any player can submit the group answer.',
          textAlign: TextAlign.center,
        ),
      ] else ...[
        Text(
          last['correct'] == true
              ? 'Correct!'
              : 'The answer is ${last['expected']}.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 22,
            color: last['correct'] == true ? Colors.green : Colors.deepOrange,
          ),
        ),
        Text('Answered by ${last['player']}', textAlign: TextAlign.center),
        if (game.isHost)
          _button(
            game.index == game.problems.length - 1
                ? 'FINISH GAME'
                : 'NEXT QUESTION',
            game.next,
            const Color(0xFF7658D9),
          )
        else
          const Text(
            'Waiting for the host to continue.',
            textAlign: TextAlign.center,
          ),
      ],
      _button('LEAVE GROUP', _leave, const Color(0xFFEE6262)),
    ];
  }
}
