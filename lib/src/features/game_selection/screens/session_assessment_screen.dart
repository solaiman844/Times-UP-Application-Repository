import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/sculpted_math.dart';
import '../models/session_curriculum.dart';
import '../models/hint_solution.dart';
import '../models/session_problem_bank.dart';
import '../models/play_challenge.dart';
import 'session_widgets.dart';
import 'falling_product_stage.dart';
import 'motive_burst.dart';

class SessionAssessmentScreen extends StatefulWidget {
  const SessionAssessmentScreen({
    super.key,
    required this.sessionNumber,
    this.diagnostic = false,
    this.groupLevel = 'hard',
  });
  final int sessionNumber;
  final bool diagnostic;
  final String groupLevel;
  @override
  State<SessionAssessmentScreen> createState() =>
      _SessionAssessmentScreenState();
}

class _SessionAssessmentScreenState extends State<SessionAssessmentScreen>
    with WidgetsBindingObserver {
  final _feedbackKey = GlobalKey();
  final _questionKey = GlobalKey();
  Timer? _advanceTimer;
  Timer? _challengeTimer;
  late int _timeLeft;
  int _streak = 0;
  bool _timedOut = false;
  bool _hintOpen = false;
  bool get _carryGame => !widget.diagnostic && widget.sessionNumber == 2;
  bool get _fallingGame => !widget.diagnostic && widget.sessionNumber == 3;
  int get _timeLimit => PlayChallenge.secondsPerQuestion(widget.sessionNumber);
  int get _correctCount => _answers.where((a) => a['correct'] == true).length;
  int get _passCount => PlayChallenge.requiredCorrect(_items.length);
  bool get _passed => widget.diagnostic || _correctCount >= _passCount;
  int get _fallingLives =>
      (3 - _answers.where((a) => a['correct'] != true).length).clamp(0, 3);
  bool get _willFinish =>
      _index == _items.length - 1 ||
      (_fallingGame && !_reviewMode && _fallingLives == 0);
  int _secondsRemaining = 3;
  bool _advanceFailed = false;
  final _input = TextEditingController();
  final _first = TextEditingController();
  final _second = TextEditingController();
  final _group = TextEditingController();
  final _members = TextEditingController();
  final _exitAnswer = TextEditingController();
  final _exitReason = TextEditingController();
  final _watch = Stopwatch();
  late List<SessionItem> _items;
  int _choiceSeed = 0;
  late String _id;
  final List<Map<String, dynamic>> _answers = [];
  var _language = LessonLanguage.english;
  var _index = 0;
  var _points = 0;
  var _hints = 0;
  var _hinted = false;
  var _checked = false;
  var _correct = false;
  var _awarded = false;
  var _finished = false;
  var _review = false;
  var _busy = false;
  var _groupReady = false;
  var _elapsed = 0;
  var _exitIndex = 0;
  final Set<int> _levelBonuses = {};
  int? _selected;
  String? _error;
  List<TextEditingController> _boxInputs = [];
  List<TextEditingController> _diagonalInputs = [];
  bool get _reviewMode => LearningStore.instance.reviewModeEnabled;
  bool get _isGroup => widget.sessionNumber >= 7 && !widget.diagnostic;
  bool get _isGrid => widget.sessionNumber == 4 && !widget.diagnostic;
  bool get _multipleChoice => widget.diagnostic || widget.sessionNumber <= 3;
  String get _key =>
      '${widget.sessionNumber}:${widget.diagnostic ? 'diagnostic' : 'play:${widget.groupLevel}'}';
  SessionItem get _item => _items[_index];
  String t(String en, String fil) => translate(_language, en, fil);
  String text(LessonText value) => t(value.en, value.fil);

  void _drawProblems() {
    _choiceSeed = 1 + Random.secure().nextInt(0x7ffffffe);
    _items = SessionProblemBank.draw(
      widget.sessionNumber,
      diagnostic: widget.diagnostic,
      groupLevel: widget.groupLevel,
    );
  }

  Future<void> _restartActivity() async {
    _advanceTimer?.cancel();
    _challengeTimer?.cancel();
    if (!_reviewMode) {
      LearningStore.instance.sessionDrafts.remove(_key);
      await LearningStore.instance.save();
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SessionAssessmentScreen(
          sessionNumber: widget.sessionNumber,
          diagnostic: widget.diagnostic,
          groupLevel: widget.groupLevel,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _id = DateTime.now().microsecondsSinceEpoch.toString();
    final stored = _reviewMode
        ? null
        : LearningStore.instance.sessionDrafts[_key];
    // New timed Play rules start a fresh round for older unfinished drafts.
    final raw =
        !widget.diagnostic && stored is Map && stored['playVersion'] != 2
        ? null
        : stored;
    _timeLeft = _timeLimit;
    if (raw is Map) {
      final problems = raw['problems'];
      // Older drafts used the fixed curriculum order. Preserve those attempts.
      _items = problems is List && problems.isNotEmpty
          ? SessionProblemBank.restore(problems)
          : widget.diagnostic
          ? SessionCurriculum.diagnostic(widget.sessionNumber)
          : _isGroup
          ? SessionCurriculum.group(widget.groupLevel)
          : SessionCurriculum.play(widget.sessionNumber);
      _choiceSeed = raw['choiceSeed'] as int? ?? 0;
    } else {
      _drawProblems();
    }
    if (raw is Map) {
      _id = raw['id'] as String? ?? _id;
      _index = (raw['index'] as int? ?? 0).clamp(0, _items.length - 1);
      _points = raw['points'] as int? ?? 0;
      _elapsed = raw['seconds'] as int? ?? 0;
      _hints = raw['hints'] as int? ?? 0;
      _answers.addAll(
        (raw['answers'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      _group.text = raw['group'] as String? ?? '';
      _members.text = raw['members'] as String? ?? '';
      _groupReady = _group.text.isNotEmpty && _members.text.isNotEmpty;
      _hinted = raw['hinted'] == true;
      _selected = raw['selected'] as int?;
      _input.text = raw['input'] as String? ?? '';
      _checked = raw['checked'] == true;
      _correct = raw['correct'] == true;
      _awarded = raw['awarded'] == true;
      _timeLeft = (raw['timeLeft'] as int? ?? _timeLimit).clamp(0, _timeLimit);
      _streak = raw['streak'] as int? ?? 0;
      _timedOut = raw['timedOut'] == true;
      _levelBonuses.addAll(List<int>.from(raw['bonuses'] as List? ?? []));
    }
    _prepareGrid();
    if (raw is Map) {
      _first.text = raw['first'] as String? ?? '';
      _second.text = raw['second'] as String? ?? '';
      final boxes = List<String>.from(raw['boxes'] as List? ?? []);
      final diagonals = List<String>.from(raw['diagonals'] as List? ?? []);
      for (var i = 0; i < min(boxes.length, _boxInputs.length); i++) {
        _boxInputs[i].text = boxes[i];
      }
      for (var i = 0; i < min(diagonals.length, _diagonalInputs.length); i++) {
        _diagonalInputs[i].text = diagonals[i];
      }
    }
    _watch.start();
    if (raw == null && !_reviewMode) unawaited(_persist());
    if (_checked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startCountdown();
      });
    }
    if (!widget.diagnostic && !_reviewMode) {
      _challengeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted ||
            _checked ||
            _busy ||
            _finished ||
            _hintOpen ||
            _isGroup && !_groupReady ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
        if (_timeLeft > 0) setState(() => _timeLeft--);
        if (_timeLeft == 0) {
          unawaited(_submit(timedOut: true));
        } else {
          // Checkpoint in memory; leaving or backgrounding persists to disk.
          LearningStore.instance.sessionDrafts[_key] = _draft;
        }
      });
    }
  }

  void _prepareGrid() {
    for (final controller in [..._boxInputs, ..._diagonalInputs]) {
      controller.dispose();
    }
    _boxInputs = _isGrid
        ? List.generate(
            '${_item.a}'.length * '${_item.b}'.length,
            (_) => TextEditingController(),
          )
        : [];
    _diagonalInputs = _isGrid
        ? List.generate(
            '${_item.a}'.length + '${_item.b}'.length,
            (_) => TextEditingController(),
          )
        : [];
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _advanceTimer?.cancel();
    _challengeTimer?.cancel();
    _watch.stop();
    for (final controller in [
      _input,
      _first,
      _second,
      _group,
      _members,
      _exitAnswer,
      _exitReason,
      ..._boxInputs,
      ..._diagonalInputs,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !_finished && !_reviewMode) {
      unawaited(_persist());
    }
  }

  Map<String, dynamic> get _draft => {
    'playVersion': 2,
    'timeLeft': _timeLeft,
    'streak': _streak,
    'timedOut': _timedOut,
    'id': _id,
    'problems': _items.map((item) => item.toJson()).toList(),
    'choiceSeed': _choiceSeed,
    'index': _index,
    'points': _points,
    'seconds': _elapsed + _watch.elapsed.inSeconds,
    'hints': _hints,
    'answers': _answers.map((e) => Map<String, dynamic>.from(e)).toList(),
    'group': _group.text,
    'members': _members.text,
    'hinted': _hinted,
    'selected': _selected,
    'input': _input.text,
    'checked': _checked,
    'correct': _correct,
    'awarded': _awarded,
    'bonuses': _levelBonuses.toList(),
    'first': _first.text,
    'second': _second.text,
    'boxes': _boxInputs.map((c) => c.text).toList(),
    'diagonals': _diagonalInputs.map((c) => c.text).toList(),
  };

  Future<void> _persist() async {
    if (_reviewMode) return;
    try {
      await LearningStore.instance.saveSessionDraft(_key, _draft);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = t(
            'Could not save. Please try again.',
            'Hindi na-save. Pakisubukan muli.',
          ),
        );
      }
    }
  }

  List<int> get _choices {
    if (_item.choices != null) {
      final choices = _item.choices!.toList();
      if (_choiceSeed != 0) choices.shuffle(Random(_choiceSeed + _index));
      if (_fallingGame) {
        final filtered =
            choices.where((choice) => choice != _item.answer).take(2).toList()
              ..add(_item.answer);
        return filtered
          ..shuffle(Random(_choiceSeed + _index + widget.sessionNumber));
      }
      return choices;
    }
    final values = <int>{_item.answer};
    var offset = 1;
    while (values.length < (_fallingGame ? 3 : 4)) {
      values.add(max(0, _item.answer + (offset.isOdd ? offset : -offset)));
      offset++;
    }
    return values.toList()
      ..shuffle(Random(_choiceSeed + _index + widget.sessionNumber));
  }

  List<int> get _boxAnswers => [
    for (final b in '${_item.b}'.split(''))
      for (final a in '${_item.a}'.split('')) int.parse(a) * int.parse(b),
  ];

  List<int> get _diagonalAnswers {
    final a = '${_item.a}'.split('').reversed.map(int.parse).toList();
    final b = '${_item.b}'.split('').reversed.map(int.parse).toList();
    final sums = List<int>.filled(a.length + b.length, 0);
    for (var row = 0; row < b.length; row++) {
      for (var col = 0; col < a.length; col++) {
        final product = a[col] * b[row];
        sums[row + col] += product % 10;
        sums[row + col + 1] += product ~/ 10;
      }
    }
    return sums;
  }

  Future<void> _submit({bool timedOut = false}) async {
    if (_checked || _busy) return;
    final answer = timedOut
        ? null
        : _multipleChoice
        ? _selected
        : int.tryParse(_input.text);
    if (answer == null && !timedOut) {
      setState(
        () => _error = t(
          'Choose or enter an answer first.',
          'Pumili o maglagay muna ng sagot.',
        ),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    var correct = !timedOut && answer == _item.answer;
    if (_isGrid) {
      correct =
          correct &&
          List.generate(
            _boxInputs.length,
            (i) => int.tryParse(_boxInputs[i].text) == _boxAnswers[i],
          ).every((v) => v) &&
          List.generate(
            _diagonalInputs.length,
            (i) => int.tryParse(_diagonalInputs[i].text) == _diagonalAnswers[i],
          ).every((v) => v);
    }
    if (_isGroup) {
      correct =
          correct &&
          int.tryParse(_first.text) == _item.a! * (_item.b! % 10) &&
          int.tryParse(_second.text) == _item.a! * (_item.b! ~/ 10) * 10;
    }
    setState(() {
      _error = null;
      _checked = true;
      _correct = correct;
      _timedOut = timedOut;
      _streak = correct ? _streak + 1 : 0;
      if (correct && !_awarded) {
        if (!widget.diagnostic) _points += 10;
        _awarded = true;
      }
      final record = <String, dynamic>{
        'item': _index,
        'a': _item.a,
        'b': _item.b,
        'answer': answer,
        'expected': _item.answer,
        'prompt': _item.masked == null
            ? '${_item.prompt.en}${_item.a != null ? ' ${_item.a} × ${_item.b}' : ''}'
            : '${_item.prompt.en} ${_item.masked} × ${_item.b}',
        'explanation': _item.explanation.en,
        'masked': _item.masked,
        'correct': correct,
        'hinted': _hinted,
        if (!widget.diagnostic) ...{
          'timedOut': timedOut,
          'timeLimit': _timeLimit,
          'timeRemaining': _timeLeft,
          'streak': _streak,
        },
        'seconds': _elapsed + _watch.elapsed.inSeconds,
        'firstPartial': _first.text,
        'secondPartial': _second.text,
        'boxInputs': _boxInputs.map((input) => input.text).toList(),
        'diagonalInputs': _diagonalInputs.map((input) => input.text).toList(),
      };
      final existing = _answers.indexWhere(
        (answer) => answer['item'] == _index,
      );
      if (existing < 0) {
        _answers.add(record);
      } else {
        record['previousAnswers'] = [
          ...(_answers[existing]['previousAnswers'] as List? ?? []),
          _answers[existing]['answer'],
        ];
        _answers[existing] = record;
      }
    });
    _startCountdown();
    await _persist();
  }

  void _startCountdown() {
    _advanceTimer?.cancel();
    setState(() {
      _secondsRemaining = 3;
      _advanceFailed = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_checked || _finished) return;
      final feedback = _feedbackKey.currentContext;
      if (mounted && feedback != null) {
        unawaited(
          Scrollable.ensureVisible(
            feedback,
            alignment: .7,
            duration: const Duration(milliseconds: 200),
          ),
        );
      }
      _advanceTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || !_checked || _finished) {
          timer.cancel();
          return;
        }
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        if (_busy ||
            ModalRoute.of(context)?.isCurrent != true ||
            lifecycle != null && lifecycle != AppLifecycleState.resumed) {
          return;
        }
        setState(() => _secondsRemaining--);
        if (_secondsRemaining == 0) {
          timer.cancel();
          unawaited(_next());
        }
      });
    });
  }

  Future<void> _next() async {
    if (!_checked || _busy || _finished) return;
    _advanceTimer?.cancel();
    if (_reviewMode) {
      _advanceReviewItem(_index + 1);
      return;
    }
    if (_willFinish) {
      setState(() => _busy = true);
      try {
        await LearningStore.instance.saveSessionRecord({
          'id': _id,
          'session': widget.sessionNumber,
          'sector': widget.diagnostic ? 'diagnostic' : 'play',
          'level': _isGroup ? widget.groupLevel : null,
          'points': _points,
          if (!widget.diagnostic) ...{
            'passed': _passed,
            'requiredCorrect': _passCount,
            'targetScore': _passCount * 10,
          },
          'answers': _answers,
          'problems': _items.map((item) => item.toJson()).toList(),
          'choiceSeed': _choiceSeed,
          'hints': _hints,
          'seconds': _elapsed + _watch.elapsed.inSeconds,
          'group': _group.text,
          'members': _members.text,
          'date': DateTime.now().toIso8601String(),
        });
        final levelsDone = LearningStore.instance.sessionRecords
            .where(
              (record) =>
                  record['session'] == widget.sessionNumber &&
                  record['group'] == _group.text &&
                  record['sector'] == 'play' &&
                  record['passed'] == true,
            )
            .map((record) => record['level'])
            .toSet();
        if (_passed &&
            (!_isGroup ||
                widget.groupLevel != 'hard' &&
                    levelsDone.containsAll(['easy', 'average']))) {
          await LearningStore.instance.completeSessionActivity(
            widget.sessionNumber,
            widget.diagnostic
                ? 1
                : _isGroup && widget.groupLevel != 'hard'
                ? 4
                : 5,
          );
        }
        if (_isGroup) {
          final names = _members.text.split(',').map((s) => s.trim()).toList();
          for (var i = 0; i < names.length; i++) {
            await LearningStore.instance.saveSessionRecord({
              'id': '$_id:member:$i',
              'session': widget.sessionNumber,
              'pupil': names[i],
              'scope': 'group-member',
              'group': _group.text,
              'level': widget.groupLevel,
              'points': _points,
              'hints': _hints,
              'answers': _answers
                  .map(
                    (answer) => {
                      ...answer,
                      'roleIndex':
                          (i - (answer['item'] as int) ~/ 5) % names.length,
                    },
                  )
                  .toList(),
            });
          }
        }
        LearningStore.instance.sessionDrafts.remove(_key);
        await LearningStore.instance.save();
        _watch.stop();
        if (mounted) setState(() => _finished = true);
      } catch (_) {
        if (mounted) {
          setState(
            () => _error = t(
              'Save failed. Please retry saving your answers.',
              'Hindi na-save. Subukang i-save muli ang mga sagot.',
            ),
          );
          setState(() => _advanceFailed = true);
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    setState(() {
      _index++;
      _timeLeft = _timeLimit;
      _timedOut = false;
      _secondsRemaining = 3;
      _advanceFailed = false;
      _hinted = false;
      _checked = false;
      _awarded = false;
      _correct = false;
      _selected = null;
      _input.clear();
      _first.clear();
      _second.clear();
      _prepareGrid();
    });
    _scrollToQuestion();
    await _persist();
  }

  void _advanceReviewItem(int index) {
    setState(() {
      if (index >= _items.length) {
        _watch.stop();
        _finished = true;
        return;
      }
      _index = index.clamp(0, _items.length - 1);
      _timeLeft = _timeLimit;
      _timedOut = false;
      _secondsRemaining = 3;
      _hinted = false;
      _checked = false;
      _awarded = false;
      _correct = false;
      _selected = null;
      _error = null;
      _input.clear();
      _first.clear();
      _second.clear();
      _prepareGrid();
    });
    _scrollToQuestion();
  }

  void _scrollToQuestion() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final question = _questionKey.currentContext;
      if (mounted && !_finished && question != null) {
        unawaited(
          Scrollable.ensureVisible(
            question,
            alignment: 0,
            duration: const Duration(milliseconds: 200),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      SessionShell(
        title: widget.diagnostic
            ? t('Facts & Skills Detective', 'Tiktik ng Kaalaman')
            : text(SessionCurriculum.gameTitle(widget.sessionNumber)),
        language: _language,
        onLanguageChanged: (value) => setState(() => _language = value),
        onLeaving: _finished ? null : _persist,
        onRestart: _restartActivity,
        pauseTitle: widget.diagnostic ? 'CHECK' : 'PLAY',
        showTitle: !_fallingGame || _finished,
        headerBuilder: _fallingGame && !_finished ? _fallingHeader : null,
        fixedChild: _fallingGame && !_finished ? _fallingPlay() : null,
        children: [
          if (_isGroup && !_groupReady)
            _setup()
          else if (_finished)
            _results()
          else
            _question(),
        ],
      ),
      if (_checked && !_finished && !widget.diagnostic)
        MotiveBurst(
          key: ValueKey('burst-$_index-$_motive'),
          asset: _motive,
          imageKey: ValueKey('motive-$_index-$_motive'),
        ),
    ],
  );

  Widget _fallingHeader(VoidCallback openMenu) => Row(
    children: [
      Image.asset('assets/images/game_star/star.png', width: 32, height: 32),
      Text(
        '$_points',
        key: const ValueKey('falling-score'),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 21,
          fontWeight: FontWeight.w900,
          shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF75C8F7), Color(0xFF7658D9)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0xAA254C8A), offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Image.asset(
                      i < _fallingLives
                          ? 'assets/images/heart.png'
                          : 'assets/images/used_heart.png',
                      key: ValueKey('falling-life-$i'),
                      width: 19,
                      height: 19,
                    ),
                ],
              ),
              Text(
                '${(_timeLeft ~/ 60).toString().padLeft(2, '0')}:${(_timeLeft % 60).toString().padLeft(2, '0')}',
                key: const ValueKey('play-time'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 8),
      Semantics(
        label: t('Pause falling numbers', 'I-pause ang nahuhulog na bilang'),
        button: true,
        child: IconButton.filled(
          onPressed: openMenu,
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFF7658D9),
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white, width: 2),
          ),
          icon: const Icon(Icons.pause_rounded, size: 30),
        ),
      ),
    ],
  );

  Widget _fallingPlay() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                t(
                  'QUESTION ${_index + 1}/${_items.length}',
                  'TANONG ${_index + 1}/${_items.length}',
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 92,
            child: TextButton(
              onPressed: _checked ? null : _openHint,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                backgroundColor: const Color(0xFF7658D9),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0x997658D9),
                disabledForegroundColor: Colors.white70,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  t('HINT', 'PAHIWATIG'),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 80,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF7658D9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<LessonLanguage>(
                value: _language,
                isExpanded: true,
                dropdownColor: const Color(0xFF7658D9),
                iconEnabledColor: Colors.white,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
                onChanged: (value) {
                  if (value != null) setState(() => _language = value);
                },
                items: const [
                  DropdownMenuItem(
                    value: LessonLanguage.english,
                    child: Text('ENG'),
                  ),
                  DropdownMenuItem(
                    value: LessonLanguage.filipino,
                    child: Text('FIL'),
                  ),
                  DropdownMenuItem(
                    value: LessonLanguage.bilingual,
                    child: Text('BOTH'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        height: 22,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE89C),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFB27B28), width: 2),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: (_timeLeft / _timeLimit).clamp(0.0, 1.0),
            backgroundColor: const Color(0xFFFFF3BF),
            color: _timeLeft <= 5
                ? const Color(0xFFEE6262)
                : const Color(0xFF39B87C),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: FallingProductStage(
          key: ValueKey(_index),
          item: _item,
          language: _language,
          checked: _checked,
          remaining: _timeLeft,
          timeLimit: _timeLimit,
          fill: true,
        ),
      ),
      if (_checked) _fallingFeedback(),
      if (_error != null && !_checked)
        Text(
          _error!,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          for (final (index, answer) in _choices.indexed) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: AnswerChoiceTile(
                key: ValueKey('answer-choice-$answer'),
                answer: answer,
                selected: _selected == answer,
                compact: true,
                onPressed: _checked || _busy
                    ? null
                    : () {
                        setState(() => _selected = answer);
                        unawaited(_submit());
                      },
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 8),
    ],
  );

  Widget _fallingFeedback() => Container(
    key: _feedbackKey,
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: _correct ? const Color(0xFFE5F8ED) : const Color(0xFFFFF0E5),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: _correct ? const Color(0xFF16834D) : const Color(0xFFB34B1C),
        width: 2,
      ),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_timedOut)
          Text(
            t('TIME’S UP!', 'UBOS NA ANG ORAS!'),
            style: const TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.w900,
            ),
          ),
        Text(
          _correct
              ? t('Correct! Well done.', 'Tama! Magaling.')
              : t('Not quite. Keep trying!', 'Hindi pa tama. Kaya mo ito!'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF17354C),
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          t('Correct answer: ${_item.answer}', 'Tamang sagot: ${_item.answer}'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        if (_advanceFailed)
          TextButton(
            onPressed: _busy ? null : _next,
            child: Text(t('RETRY SAVE', 'I-SAVE MULI')),
          )
        else
          Text(
            _secondsRemaining == 0
                ? t('Saving results...', 'Sine-save ang resulta...')
                : _willFinish
                ? t(
                    'Results in ${_secondsRemaining}s',
                    'Resulta sa ${_secondsRemaining}s',
                  )
                : t(
                    'Next problem in ${_secondsRemaining}s',
                    'Susunod na tanong sa ${_secondsRemaining}s',
                  ),
            textAlign: TextAlign.center,
          ),
      ],
    ),
  );

  Widget _setup() => LessonPanel(
    children: [
      Text(
        t(
          'Name your group. Enter 3–4 nicknames, separated by commas.',
          'Pangalanan ang pangkat. Maglagay ng 3–4 palayaw na pinaghihiwalay ng kuwit.',
        ),
      ),
      TextField(
        controller: _group,
        decoration: InputDecoration(
          labelText: t('Group name', 'Pangalan ng pangkat'),
        ),
      ),
      TextField(
        controller: _members,
        decoration: InputDecoration(
          labelText: t('Member nicknames', 'Mga palayaw'),
        ),
      ),
      Text(
        t(
          'Roles rotate every five items: Reader, Solver, Checker, Recorder. In a group of three, the Recorder also reads.',
          'Magpalitan bawat limang tanong: Tagabasa, Tagalutas, Tagasuri, Tagatala. Sa tatluhan, babasa rin ang Tagatala.',
        ),
      ),
      if (_error != null) Text(_error!),
      if (_reviewMode)
        LessonAction(
          label: t('PREVIEW GROUP ACTIVITY', 'SILIPIN ANG GAWAIN'),
          onPressed: () => setState(() {
            _group.text = 'Review group';
            _members.text = 'Reviewer 1, Reviewer 2, Reviewer 3';
            _groupReady = true;
          }),
        ),
      LessonAction(
        label: t('START', 'SIMULAN'),
        onPressed: () {
          final members = _members.text
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toSet();
          if (_group.text.trim().isEmpty ||
              members.length < 3 ||
              members.length > 4) {
            setState(
              () => _error = t(
                'Use a group name and 3–4 different nicknames.',
                'Maglagay ng pangalan at 3–4 magkakaibang palayaw.',
              ),
            );
            return;
          }
          setState(() {
            _groupReady = true;
            _error = null;
          });
          unawaited(_persist());
        },
      ),
    ],
  );

  Widget _question() => LessonPanel(
    key: _questionKey,
    children: [
      _questionHeader(),
      const SizedBox(height: 12),
      Text(
        t(
          'Item ${_index + 1} of ${_items.length} • $_points points',
          'Tanong ${_index + 1} sa ${_items.length} • $_points puntos',
        ),
      ),
      const SizedBox(height: 8),
      if (!widget.diagnostic) ...[
        Row(
          children: [
            Icon(
              Icons.timer_rounded,
              color: _timeLeft <= 5 ? Colors.red : const Color(0xFF7658D9),
            ),
            const SizedBox(width: 8),
            Text(
              '${_timeLeft}s',
              key: const ValueKey('play-time'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                t(
                  'Target: ${_passCount * 10} points',
                  'Target: ${_passCount * 10} puntos',
                ),
                style: const TextStyle(fontWeight: FontWeight.bold),
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: _timeLeft / _timeLimit,
          color: _timeLeft <= 5 ? Colors.red : const Color(0xFF22B774),
          minHeight: 9,
        ),
        Text(
          t(
            '$_correctCount / $_passCount correct to pass • Streak $_streak',
            '$_correctCount / $_passCount tama upang pumasa • Sunod-sunod $_streak',
          ),
        ),
      ],
      if (!widget.diagnostic)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var level = 0; level < (_isGroup ? 4 : 5); level++)
              Icon(
                _correctCount * (_isGroup ? 4 : 5) / _items.length >= level + 1
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: const Color(0xFFFFB62E),
                size: 34,
              ),
          ],
        ),
      LinearProgressIndicator(
        value: _index / _items.length,
        minHeight: 10,
        borderRadius: BorderRadius.circular(8),
      ),
      if (_isGroup) ...[
        const SizedBox(height: 14),
        Text('${_group.text} • ${widget.groupLevel.toUpperCase()}'),
        Text(_roleText()),
      ],
      if (widget.sessionNumber == 5 && !widget.diagnostic) ...[
        const SizedBox(height: 12),
        Icon(
          _answers.where((a) => a['correct'] == true).length < 3
              ? Icons.spa_rounded
              : Icons.park_rounded,
          color: Colors.green,
          size: 64,
        ),
        Text(
          t(
            'Your tree grows with each correct answer.',
            'Lalago ang iyong puno sa bawat tamang sagot.',
          ),
        ),
      ],
      const SizedBox(height: 16),
      Text(
        text(_item.prompt),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w900,
          color: Color(0xFF173257),
        ),
      ),
      if (widget.sessionNumber == 3 && !widget.diagnostic)
        FallingProductStage(
          key: ValueKey(_index),
          item: _item,
          language: _language,
          checked: _checked,
          remaining: _timeLeft,
          timeLimit: _timeLimit,
        )
      else if (_carryGame)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SculptedMathText(
              '${_item.a} × ${_item.b}',
              height: 90,
              colors: const [
                Color(0xFF62E8FF),
                Color(0xFF00A9F7),
                Color(0xFF0068EC),
              ],
            ),
          ),
        )
      else
        ProductDisplay(
          item: _item,
          vertical: widget.sessionNumber != 1,
          reveal: _checked,
        ),
      if (_isGrid) ...[
        LatticeGrid(a: _item.a!, b: _item.b!),
        const SizedBox(height: 12),
        Text(
          t(
            'Box products, left to right, top row first:',
            'Produkto sa mga kahon: mula kaliwa pakanan, unahin ang itaas:',
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(
            _boxInputs.length,
            (i) => SizedBox(
              width: 70,
              child: TextField(
                controller: _boxInputs[i],
                enabled: !_checked,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: '${i + 1}'),
              ),
            ),
          ),
        ),
        Text(
          t(
            'Diagonal sums before carrying, lower right first:',
            'Kabuuan sa pahilis bago magdala, mula kanang ibaba:',
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(
            _diagonalInputs.length,
            (i) => SizedBox(
              width: 70,
              child: TextField(
                controller: _diagonalInputs[i],
                enabled: !_checked,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'D${i + 1}'),
              ),
            ),
          ),
        ),
      ],
      if (_isGroup) ...[
        TextField(
          controller: _first,
          enabled: !_checked,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: t(
              'First partial product (ones)',
              'Unang bahagyang produkto (isahan)',
            ),
          ),
        ),
        TextField(
          controller: _second,
          enabled: !_checked,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: t(
              'Second partial product (tens)',
              'Ikalawang bahagyang produkto (sampuan)',
            ),
          ),
        ),
      ],
      if (_carryGame)
        Row(
          children: [
            for (final option in [1, 0]) ...[
              if (option == 0) const SizedBox(width: 12),
              Expanded(
                child: SessionReferenceButton(
                  key: ValueKey('carry-choice-$option'),
                  label: option == 1
                      ? t('TRUE\nNEEDS CARRY', 'TAMA\nMAY DALA')
                      : t('FALSE\nNO CARRY', 'MALI\nWALANG DALA'),
                  color: _selected == option
                      ? const Color(0xFF22B774)
                      : const Color(0xFF7658D9),
                  onPressed: _checked
                      ? null
                      : () => setState(() => _selected = option),
                ),
              ),
            ],
          ],
        )
      else if (_multipleChoice)
        LayoutBuilder(
          builder: (context, constraints) {
            final choices = _choices;
            final columns = choices.any((answer) => '$answer'.length > 3)
                ? 2
                : 4;
            final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
            return Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Wrap(
                spacing: 8,
                runSpacing: 14,
                children: [
                  for (final answer in choices)
                    SizedBox(
                      width: width,
                      child: AnswerChoiceTile(
                        key: ValueKey('answer-choice-$answer'),
                        answer: answer,
                        selected: _selected == answer,
                        compact: constraints.maxWidth < 300,
                        onPressed: _checked
                            ? null
                            : () => setState(() => _selected = answer),
                      ),
                    ),
                ],
              ),
            );
          },
        )
      else
        TextField(
          controller: _input,
          enabled: !_checked,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 28),
          decoration: InputDecoration(
            labelText: t('Your answer', 'Iyong sagot'),
            border: const OutlineInputBorder(),
          ),
        ),
      if (_error != null)
        Text(_error!, style: const TextStyle(color: Colors.red)),
      if (!_checked) ...[
        GlossySubmitButton(
          label: t('SUBMIT ANSWER', 'ISUMITE'),
          onPressed: _busy ? null : _submit,
        ),
        const SizedBox(height: 22),
      ],
      if (_checked) _answerFeedback(),
    ],
  );

  Future<void> _openHint() async {
    if (_checked) return;
    setState(() {
      if (!_hinted) _hints++;
      _hinted = true;
    });
    unawaited(_persist());
    _hintOpen = true;
    try {
      await showSessionHintHud(
        context,
        hint: text(_item.hint),
        language: _language,
        solution: _carryGame
            ? null
            : HintSolution.fromItem(_item, lattice: _isGrid),
      );
    } finally {
      _hintOpen = false;
    }
  }

  Widget _questionHeader() => LayoutBuilder(
    builder: (context, constraints) {
      final title = Text(
        text(SessionCurriculum.topic(widget.sessionNumber)),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
      );
      final hint = SessionReferenceButton(
        key: const ValueKey('question-hint'),
        label: t('HINT', 'PAHIWATIG'),
        width: 120,
        color: const Color(0xFF9B7BFF),
        onPressed: _checked ? null : _openHint,
      );
      if (constraints.maxWidth < 400) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerRight, child: hint),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: title),
          const SizedBox(width: 12),
          hint,
        ],
      );
    },
  );

  String get _motive {
    final given =
        _answers
                .where((record) => record['item'] == _index)
                .firstOrNull?['answer']
            as int?;
    return PlayChallenge.motive(
      correct: _correct,
      streak: _streak,
      index: _index,
      given: given,
      expected: _item.answer,
      numeric: !_carryGame,
    );
  }

  Widget _answerFeedback() {
    final color = _correct ? const Color(0xFF16834D) : const Color(0xFFB34B1C);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: _feedbackKey,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _correct ? const Color(0xFFE5F8ED) : const Color(0xFFFFF0E5),
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_timedOut)
              Text(
                t('TIME’S UP!', 'UBOS NA ANG ORAS!'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Colors.red,
                ),
              ),
            Row(
              children: [
                Icon(
                  _correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: color,
                  size: 30,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _correct
                        ? t('Correct! Well done.', 'Tama! Magaling.')
                        : t(
                            'Not quite. Keep trying!',
                            'Hindi pa tama. Kaya mo ito!',
                          ),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              t(
                'Correct answer: ${_carryGame ? (_item.answer == 1 ? 'TRUE — needs carry' : 'FALSE — no carry') : _item.answer}',
                'Tamang sagot: ${_carryGame ? (_item.answer == 1 ? 'TAMA — may dala' : 'MALI — walang dala') : _item.answer}',
              ),
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: Color(0xFF173257),
              ),
            ),
            if (_carryGame) Text(text(_item.explanation)),
            const SizedBox(height: 16),
            if (_advanceFailed)
              TextButton.icon(
                onPressed: _busy ? null : _next,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(t('RETRY SAVE', 'I-SAVE MULI')),
              )
            else ...[
              Text(
                _secondsRemaining == 0
                    ? t('Saving results...', 'Sine-save ang resulta...')
                    : _willFinish
                    ? t(
                        'Results in ${_secondsRemaining}s',
                        'Resulta sa ${_secondsRemaining}s',
                      )
                    : t(
                        'Next problem in ${_secondsRemaining}s',
                        'Susunod na tanong sa ${_secondsRemaining}s',
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: _secondsRemaining / 3,
                minHeight: 8,
                color: color,
                backgroundColor: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _roleText() {
    final names = _members.text.split(',').map((s) => s.trim()).toList();
    final roles = t(
      'Reader, Solver, Checker, Recorder',
      'Tagabasa, Tagalutas, Tagasuri, Tagatala',
    ).split(', ');
    return List.generate(
      names.length,
      (i) => '${names[(i + _index ~/ 5) % names.length]}: ${roles[i]}',
    ).join('\n');
  }

  Widget _results() {
    final correct = _answers.where((a) => a['correct'] == true).length;
    final seconds = _elapsed + _watch.elapsed.inSeconds;
    return LessonPanel(
      children: [
        Icon(
          _passed ? Icons.emoji_events_rounded : Icons.replay_circle_filled,
          size: 72,
          color: Color(0xFFFFB62E),
        ),
        Text(
          widget.diagnostic
              ? t('Activity complete!', 'Tapos na ang gawain!')
              : _passed
              ? t('CHALLENGE COMPLETE!', 'NAKUMPLETO ANG HAMON!')
              : t('GAME OVER — TRY AGAIN', 'TAPOS NA — SUBUKAN MULI'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        if (widget.diagnostic && !_reviewMode)
          Text(
            t(
              'Learn is now unlocked in your session.',
              'Bukas na ang Matuto sa iyong sesyon.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF168957),
              fontWeight: FontWeight.bold,
            ),
          ),
        Text(
          t(
            '$correct / ${_items.length} correct • $_points points • ${seconds}s',
            '$correct / ${_items.length} tama • $_points puntos • ${seconds}s',
          ),
          textAlign: TextAlign.center,
        ),
        Text(
          t(
            correct >= _items.length * .8
                ? 'You are ready for the next challenge.'
                : 'Keep growing! Review the hints and practice this skill again.',
            correct >= _items.length * .8
                ? 'Handa ka na sa susunod na hamon.'
                : 'Patuloy na matuto! Balikan ang mga pahiwatig at magsanay muli.',
          ),
        ),
        if (!widget.diagnostic)
          Text(
            t(
              'Passing score: ${_passCount * 10} points ($_passCount correct).',
              'Puntos upang pumasa: ${_passCount * 10} ($_passCount tama).',
            ),
            textAlign: TextAlign.center,
          ),
        if (_isGroup && widget.groupLevel == 'hard' && _passed) _exitTicket(),
        if (_review) ...[
          for (final record in _answers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '${(record['item'] as int) + 1}. ${text(_items[record['item'] as int].prompt)}\n${record['answer']} → ${record['expected']}\n${text(_items[record['item'] as int].explanation)}',
              ),
            ),
        ],
        LessonAction(
          label: t('REVIEW ANSWERS', 'BALIKAN'),
          orange: true,
          onPressed: () => setState(() => _review = !_review),
        ),
        LessonAction(
          label: t('TRY AGAIN', 'SUBUKAN MULI'),
          orange: true,
          onPressed: () {
            _advanceTimer?.cancel();
            setState(() {
              _index = 0;
              _drawProblems();
              _answers.clear();
              _points = 0;
              _timeLeft = _timeLimit;
              _timedOut = false;
              _streak = 0;
              _levelBonuses.clear();
              _elapsed = 0;
              _exitIndex = 0;
              _hints = 0;
              _hinted = false;
              _checked = false;
              _correct = false;
              _awarded = false;
              _finished = false;
              _review = false;
              _input.clear();
              _first.clear();
              _second.clear();
              _selected = null;
              _id = DateTime.now().microsecondsSinceEpoch.toString();
              _watch.reset();
              _watch.start();
              _prepareGrid();
            });
            _scrollToQuestion();
            unawaited(_persist());
          },
        ),
        LessonAction(
          label: t('GO BACK TO SESSION', 'BUMALIK SA SESYON'),
          icon: Icons.arrow_back_rounded,
          onPressed: () => goBackToSession(context, widget.sessionNumber),
        ),
      ],
    );
  }

  Widget _exitTicket() {
    final names = _members.text.split(',').map((s) => s.trim()).toList();
    if (_exitIndex >= names.length) {
      return Text(
        t(
          'Individual checks saved. Your session is complete.',
          'Na-save ang pagsusulit ng bawat isa. Tapos na ang sesyon.',
        ),
      );
    }
    return Column(
      children: [
        const Divider(),
        Text(
          t(
            'Individual exit ticket: ${names[_exitIndex]}',
            'Sariling pagsusulit: ${names[_exitIndex]}',
          ),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        ProductDisplay(item: SessionItem.product(24, 12)),
        TextField(
          controller: _exitAnswer,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: t('Your product', 'Iyong produkto'),
          ),
        ),
        TextField(
          controller: _exitReason,
          decoration: InputDecoration(
            labelText: t(
              'Why does the tens row need a zero?',
              'Bakit may sero sa hanay ng sampuan?',
            ),
          ),
        ),
        LessonAction(
          label: t('SAVE MY CHECK', 'I-SAVE'),
          onPressed: _busy
              ? null
              : () async {
                  final answer = int.tryParse(_exitAnswer.text);
                  if (answer == null || _exitReason.text.trim().isEmpty) {
                    setState(
                      () => _error = t(
                        'Enter your answer and explanation.',
                        'Ilagay ang sagot at paliwanag.',
                      ),
                    );
                    return;
                  }
                  setState(() => _busy = true);
                  try {
                    if (_reviewMode) {
                      setState(() {
                        _exitIndex++;
                        _exitAnswer.clear();
                        _exitReason.clear();
                      });
                      return;
                    }
                    await LearningStore.instance.saveSessionRecord({
                      'id': '$_id:exit:$_exitIndex',
                      'session': widget.sessionNumber,
                      'sector': 'individual-exit',
                      'pupil': names[_exitIndex],
                      'answer': answer,
                      'correct': answer == 288,
                      'explanation': _exitReason.text,
                      'group': _group.text,
                    });
                    if (_exitIndex + 1 == names.length) {
                      await LearningStore.instance.completeSessionActivity(
                        widget.sessionNumber,
                        5,
                      );
                    }
                    if (mounted) {
                      setState(() {
                        _exitIndex++;
                        _exitAnswer.clear();
                        _exitReason.clear();
                        _error = null;
                      });
                    }
                  } catch (_) {
                    if (mounted) {
                      setState(
                        () => _error = t(
                          'Could not save. Try again.',
                          'Hindi na-save. Subukan muli.',
                        ),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _busy = false);
                  }
                },
        ),
        if (_error != null) Text(_error!),
      ],
    );
  }
}
