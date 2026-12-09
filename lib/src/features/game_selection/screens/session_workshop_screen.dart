import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/services/voice_prompt_service.dart';
import '../models/session_curriculum.dart';
import '../models/hint_solution.dart';
import '../models/session_problem_bank.dart';
import 'session_activity_screen.dart';
import 'session_assessment_screen.dart';
import 'session_visual_simulation.dart';
import 'session_widgets.dart';

class SessionWorkshopScreen extends StatefulWidget {
  const SessionWorkshopScreen({
    super.key,
    required this.sessionNumber,
    required this.activity,
  });
  final int sessionNumber;
  final SessionActivity activity;
  @override
  State<SessionWorkshopScreen> createState() => _SessionWorkshopScreenState();
}

class _SessionWorkshopScreenState extends State<SessionWorkshopScreen> {
  var _language = LessonLanguage.english;
  var _page = 0;
  var _table = 1;
  final _viewed = <int>{1};
  final _attempted = <int>{};
  final List<Map<String, dynamic>> _responses = [];
  final _watch = Stopwatch();
  var _model = MultiplicationModel.array;
  var _modelFirst = 2;
  var _modelSecond = 3;
  var _selectedModelFactor = 0;
  late String _recordId;
  final _answer = TextEditingController();
  final _aInput = TextEditingController();
  final _bInput = TextEditingController();
  late int _a;
  late int _b;
  var _step = 0;
  var _hint = false;
  var _correct = false;
  var _feedback = false;
  var _busy = false;
  var _challenge = 0;
  var _turned = false;
  static const _practicePerPage = 3;
  var _learnSerial = 0;
  var _sessionTwoPractice = false;
  List<SessionItem> _learnProblems = [];
  List<SessionItem> _challengeProblems = [];
  List<List<SessionItem>> _exploreBanks = [];
  var _exploreSection = 0;
  var _exploreSerial = 0;
  var _exploreSolved = 0;
  var _exploreCounted = false;
  var _exploreChoosing = false;
  static const _exploreGoal = 5;
  final Map<int, int> _learnCounts = {};
  final Set<int> _learnChecked = {};
  SessionItem get _learnQuestion => _learnProblems.isEmpty
      ? SessionCurriculum.learnPractice(s, _learnSerial)
      : _learnProblems[_learnSerial % _learnProblems.length];
  SessionItem get _exploreQuestion =>
      _exploreBanks[_exploreSection][_exploreSerial %
          _exploreBanks[_exploreSection].length];
  bool get _pagePracticeDone => (_learnCounts[_page] ?? 0) >= _practicePerPage;
  bool get _reviewMode => LearningStore.instance.reviewModeEnabled;
  String? _message;
  int get s => widget.sessionNumber;
  String t(String en, String fil) => translate(_language, en, fil);
  String text(LessonText value) => t(value.en, value.fil);
  bool get _learn => widget.activity == SessionActivity.learn;
  bool get _explore => widget.activity == SessionActivity.explore;
  bool get _visualSimulation =>
      s == 2 && widget.activity == SessionActivity.simulate;
  String get _key => '$s:${widget.activity.name}:workshop';
  List<LessonText> get _pages => SessionCurriculum.lesson(s);

  @override
  void initState() {
    super.initState();
    _recordId = DateTime.now().microsecondsSinceEpoch.toString();
    _watch.start();
    final example = SessionCurriculum.example(s);
    _a = example.$1;
    _b = example.$2;
    final raw = _reviewMode ? null : LearningStore.instance.sessionDrafts[_key];
    if (_learn && raw == null) {
      _learnProblems = SessionProblemBank.learn(s).toList()
        ..shuffle(Random.secure());
    }
    if (_explore && raw == null) {
      _exploreBanks = [
        for (var section = 0; section < 3; section++)
          SessionProblemBank.explore(s, section).toList()
            ..shuffle(Random.secure()),
      ];
    }
    if (!_learn && !_explore && !_visualSimulation) {
      _challengeProblems = SessionProblemBank.play(s).toList()
        ..shuffle(Random.secure());
    }
    // Keep model selections from the version that displayed them in Learn.
    final visualRaw = raw is Map && raw['visualModel'] is int
        ? raw
        : _visualSimulation && !_reviewMode
        ? LearningStore.instance.sessionDrafts['2:learn:workshop']
        : null;
    if (_visualSimulation && visualRaw is Map) {
      _model =
          MultiplicationModel.values[(visualRaw['visualModel'] as int? ?? 0)
              .clamp(0, MultiplicationModel.values.length - 1)];
      _modelFirst = (visualRaw['modelFirst'] as int? ?? 2).clamp(1, 9);
      _modelSecond = (visualRaw['modelSecond'] as int? ?? 3).clamp(1, 9);
      _selectedModelFactor = (visualRaw['selectedModelFactor'] as int? ?? 0)
          .clamp(0, 1);
    }
    if (raw is Map) {
      if (raw['learnProblems'] is List) {
        _learnProblems = SessionProblemBank.restore(
          raw['learnProblems'] as List,
        );
      }
      if (raw['challengeProblems'] is List) {
        _challengeProblems = SessionProblemBank.restore(
          raw['challengeProblems'] as List,
        );
      }
      if (raw['exploreBanks'] is List) {
        _exploreBanks = [
          for (final bank in raw['exploreBanks'] as List)
            SessionProblemBank.restore(bank as List),
        ];
      }
      _exploreSection = (raw['exploreSection'] as int? ?? 0).clamp(0, 2);
      _exploreSerial = raw['exploreSerial'] as int? ?? 0;
      _exploreSolved = (raw['exploreSolved'] as int? ?? 0).clamp(
        0,
        _exploreGoal,
      );
      _exploreCounted = raw['exploreCounted'] as bool? ?? false;
      _challenge = raw['challenge'] as int? ?? 0;
      _page = (raw['page'] as int? ?? 0).clamp(
        0,
        _learn ? _pages.length - 1 : 2,
      );
      _viewed.addAll(List<int>.from(raw['viewed'] as List? ?? []));
      _attempted.addAll(List<int>.from(raw['attempted'] as List? ?? []));
      _a = raw['a'] as int? ?? _a;
      _b = raw['b'] as int? ?? _b;
      _table = raw['table'] as int? ?? 1;
      _recordId = raw['id'] as String? ?? _recordId;
      _learnSerial = raw['learnSerial'] as int? ?? 0;
      _sessionTwoPractice = raw['sessionTwoPractice'] as bool? ?? false;
      _learnCounts.addAll(
        (raw['learnCounts'] as Map? ?? {}).map(
          (key, value) => MapEntry(int.parse('$key'), (value as num).toInt()),
        ),
      );
      _learnChecked.addAll(List<int>.from(raw['learnChecked'] as List? ?? []));
      if (_learn && _learnChecked.contains(_learnSerial)) _learnSerial++;
      _responses.addAll(
        (raw['responses'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
    }
    _aInput.text = '$_a';
    _bInput.text = '$_b';
    if (_explore && _exploreBanks.length != 3) {
      _exploreBanks = [
        for (var section = 0; section < 3; section++)
          SessionProblemBank.explore(s, section).toList()
            ..shuffle(Random.secure()),
      ];
    }
    if (raw == null && !_reviewMode) unawaited(_save());
    if (_explore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_chooseExploreSection(initial: true));
      });
    }
  }

  @override
  void dispose() {
    _answer.dispose();
    _watch.stop();
    _aInput.dispose();
    _bInput.dispose();
    unawaited(VoicePromptService.stop());
    super.dispose();
  }

  Future<void> _save() async {
    if (_reviewMode) return;
    try {
      await LearningStore.instance.saveSessionDraft(_key, {
        'page': _page,
        'viewed': _viewed.toList(),
        'attempted': _attempted.toList(),
        'a': _a,
        'b': _b,
        'table': _table,
        'id': _recordId,
        'responses': _responses,
        'learnSerial': _learnSerial,
        if (_learn && s == 2) 'sessionTwoPractice': _sessionTwoPractice,
        if (_visualSimulation) ...{
          'visualModel': _model.index,
          'modelFirst': _modelFirst,
          'modelSecond': _modelSecond,
          'selectedModelFactor': _selectedModelFactor,
        },
        if (_learnProblems.isNotEmpty)
          'learnProblems': _learnProblems.map((item) => item.toJson()).toList(),
        if (_challengeProblems.isNotEmpty)
          'challengeProblems': _challengeProblems
              .map((item) => item.toJson())
              .toList(),
        if (_exploreBanks.isNotEmpty)
          'exploreBanks': [
            for (final bank in _exploreBanks)
              bank.map((item) => item.toJson()).toList(),
          ],
        'exploreSection': _exploreSection,
        'exploreSerial': _exploreSerial,
        'exploreSolved': _exploreSolved,
        'exploreCounted': _exploreCounted,
        'challenge': _challenge,
        'learnCounts': _learnCounts.map(
          (key, value) => MapEntry('$key', value),
        ),
        'learnChecked': _learnChecked.toList(),
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = t(
            'Could not save progress. Try again.',
            'Hindi na-save ang pag-usad. Subukan muli.',
          ),
        );
      }
    }
  }

  Future<void> _complete() async {
    if (_busy) return;
    if (_reviewMode) {
      goBackToSession(context, s);
      return;
    }
    setState(() => _busy = true);
    try {
      await LearningStore.instance.saveSessionRecord({
        'id': _recordId,
        'session': s,
        'sector': widget.activity.name,
        'answers': _responses,
        if (_visualSimulation)
          'simulation': {
            'model': _model.name,
            'first': _modelFirst,
            'second': _modelSecond,
            'product': _modelFirst * _modelSecond,
          },
        'seconds': _watch.elapsed.inSeconds,
        'date': DateTime.now().toIso8601String(),
      });
      await LearningStore.instance.completeSessionActivity(
        s,
        _learn
            ? 2
            : _explore
            ? 3
            : 4,
      );
      if (mounted) goBackToSession(context, s);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = t(
            'Could not save. Please try again.',
            'Hindi na-save. Pakisubukan muli.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restartActivity() async {
    if (!_reviewMode) {
      LearningStore.instance.sessionDrafts.remove(_key);
      await LearningStore.instance.save();
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            SessionWorkshopScreen(sessionNumber: s, activity: widget.activity),
      ),
    );
  }

  void _reset() {
    setState(() {
      _answer.clear();
      _correct = false;
      _feedback = false;
      _hint = false;
      _message = null;
      _step = 0;
    });
  }

  void _check(int expected) {
    if ((_learn && _feedback) || (_explore && _exploreCounted)) return;
    final answer = int.tryParse(_answer.text);
    if (answer == null) {
      setState(
        () => _message = t(
          'Enter your prediction first.',
          'Ilagay muna ang iyong hula.',
        ),
      );
      return;
    }
    setState(() {
      _correct = answer == expected;
      _feedback = true;
      _attempted.add(_page);
      if (_learn && _learnChecked.add(_learnSerial)) {
        _learnCounts[_page] = (_learnCounts[_page] ?? 0) + 1;
      }
      if (_explore && _correct && !_exploreCounted) {
        _exploreCounted = true;
        _exploreSolved = (_exploreSolved + 1).clamp(0, _exploreGoal);
      }
      _responses.add({
        'page': _page,
        'answer': answer,
        'expected': expected,
        if (!_learn)
          'prompt': _explore
              ? _exploreQuestion.prompt.en
              : 'Session $s, ${widget.activity.name}, page ${_page + 1}: $_a × $_b',
        'correct': _correct,
        'hinted': _hint,
        'seconds': _watch.elapsed.inSeconds,
        if (_learn) ...{
          'practiceItem': _learnSerial,
          'a': _learnQuestion.a,
          'b': _learnQuestion.b,
          'prompt':
              '${_learnQuestion.prompt.en}${_learnQuestion.a == null ? '' : ' ${_learnQuestion.a} × ${_learnQuestion.b}'}',
          'explanation': _learnQuestion.explanation.en,
        },
        if (_explore) ...{
          'section': _exploreSection,
          'problem': _exploreSerial,
          'a': _exploreQuestion.a,
          'b': _exploreQuestion.b,
          'explanation': _exploreQuestion.explanation.en,
        },
      });
      _message = _correct
          ? t(
              'Correct! Explain how you found it.',
              'Tama! Ipaliwanag kung paano mo nakuha.',
            )
          : t(
              'Good effort. Use the hint, check each place, and try again.',
              'Magandang pagsisikap. Gamitin ang pahiwatig, suriin ang bawat puwesto at subukan muli.',
            );
    });
    unawaited(_save());
  }

  Future<void> _listen() async {
    final content = _learn ? _pages[_page] : SessionCurriculum.topic(s);
    try {
      final ok = await VoicePromptService.channel.invokeMethod<bool>('speak', {
        'text': _language == LessonLanguage.filipino
            ? content.fil
            : _language == LessonLanguage.bilingual
            ? '${content.en} ${content.fil}'
            : content.en,
        'language': _language == LessonLanguage.filipino ? 'fil-PH' : 'en-US',
      });
      if (ok == false && mounted) {
        setState(
          () => _message = t(
            'Voice is unavailable on this device. You can read the lesson below.',
            'Walang boses sa device na ito. Basahin ang aralin sa ibaba.',
          ),
        );
      }
    } on PlatformException {
      if (mounted) {
        setState(
          () => _message = t(
            'Voice is unavailable. Read the lesson below.',
            'Walang boses. Basahin ang aralin sa ibaba.',
          ),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _message = t(
            'Voice is unavailable. Read the lesson below.',
            'Walang boses. Basahin ang aralin sa ibaba.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => SessionShell(
    title: text(SessionCurriculum.topic(s)),
    language: _language,
    onLanguageChanged: (value) => setState(() => _language = value),
    onLeaving: _save,
    onRestart: _restartActivity,
    pauseTitle: widget.activity.name.toUpperCase(),
    showTitle: !_learn && !_visualSimulation,
    referenceAmber: _learn,
    headerBuilder: _visualSimulation ? _visualHeader : null,
    fixedChild: _learn && s == 2 ? _sessionTwoLearnScreen() : null,
    children: [
      if (_visualSimulation)
        SessionVisualSimulation(
          mode: _model,
          first: _modelFirst,
          second: _modelSecond,
          selectedFactor: _selectedModelFactor,
          language: _language,
          onSelectFactor: (value) =>
              _updateVisual(() => _selectedModelFactor = value),
          onAdjust: (delta) => _updateVisual(() {
            if (_selectedModelFactor == 0) {
              _modelFirst = (_modelFirst + delta).clamp(1, 9);
            } else {
              _modelSecond = (_modelSecond + delta).clamp(1, 9);
            }
          }),
          onReset: () => _updateVisual(() {
            _modelFirst = 2;
            _modelSecond = 3;
            _selectedModelFactor = 0;
          }),
          onHint: () => showSessionHintHud(
            context,
            hint: _model.instructions(_language, _modelFirst, _modelSecond),
            language: _language,
            solution: HintSolution.simulation(
              _modelFirst,
              _modelSecond,
              _model.name,
            ),
          ),
          onPrevious: () => _updateVisual(
            () => _model = MultiplicationModel
                .values[(_model.index - 1) % MultiplicationModel.values.length],
          ),
          onFinish: _busy ? null : _complete,
        )
      else
        LessonPanel(
          amber: _learn,
          children: [
            if (!_learn) ...[
              Text(
                t(
                  'Session $s • ${widget.activity.name.toUpperCase()}',
                  'Sesyon $s • ${switch (widget.activity) {
                    SessionActivity.learn => 'MATUTO',
                    SessionActivity.explore => 'TUKLASIN',
                    _ => 'SUBUKAN',
                  }}',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 18),
            ],
            if (_learn)
              ..._lesson()
            else if (_explore)
              ..._stations()
            else
              ..._lab(),
            if (_feedback && !_learn)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _correct
                      ? t(
                          'Correct! Explain how you found it.',
                          'Tama! Ipaliwanag kung paano mo nakuha.',
                        )
                      : t(
                          'Good effort. Use the hint, check each place, and try again.',
                          'Magandang pagsisikap. Gamitin ang pahiwatig at subukan muli.',
                        ),
                  style: TextStyle(
                    color: _correct
                        ? Colors.green.shade800
                        : Colors.deepOrange.shade800,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (_message != null && !_feedback)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _message!,
                  style: TextStyle(
                    color: _correct
                        ? Colors.green.shade800
                        : Colors.deepOrange.shade800,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      if (_visualSimulation && _message != null)
        LessonPanel(children: [Text(_message!)]),
    ],
  );

  void _updateVisual(VoidCallback update) {
    setState(update);
    unawaited(_save());
  }

  Widget _visualHeader(VoidCallback openMenu) => Row(
    children: [
      Expanded(
        flex: 2,
        child: SessionReferenceButton(label: 'MENU', onPressed: openMenu),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 4,
        child: SessionReferenceButton(
          label: _model.title(_language),
          color: const Color(0xFF9B7BFF),
          onPressed: () async {
            final mode = await showMultiplicationModelChooser(
              context,
              language: _language,
              current: _model,
            );
            if (mounted && mode != null) _updateVisual(() => _model = mode);
          },
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 2,
        child: SessionReferenceButton(
          label: t('INFO', 'GABAY'),
          color: const Color(0xFF08AFE3),
          onPressed: () async {
            final language = await showMultiplicationModelInfo(
              context,
              language: _language,
              mode: _model,
              first: _modelFirst,
              second: _modelSecond,
            );
            if (mounted && language != null) {
              setState(() => _language = language);
            }
          },
        ),
      ),
    ],
  );

  void _setSessionTwoPractice(bool value) {
    setState(() => _sessionTwoPractice = value);
    unawaited(_save());
  }

  Widget _sessionTwoLearnScreen() => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: IntrinsicHeight(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFCFEFF), Color(0xFFE2F3FF)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x552369A8), offset: Offset(0, 6)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _sessionTwoPractice
                      ? t(
                          'ROW / COLUMN PRACTICE',
                          'PAGSASANAY SA HANAY / KOLUM',
                        )
                      : t('ROW / COLUMN LESSON', 'ARALIN SA HANAY / KOLUM'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF17354C),
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t(
                    'PAGE ${_page + 1} / ${_pages.length} • ${(_learnCounts[_page] ?? 0).clamp(0, _practicePerPage)}/$_practicePerPage checked',
                    'PAHINA ${_page + 1} / ${_pages.length} • ${(_learnCounts[_page] ?? 0).clamp(0, _practicePerPage)}/$_practicePerPage nasuri',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF526781),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value:
                      (_page +
                          ((_learnCounts[_page] ?? 0).clamp(
                                0,
                                _practicePerPage,
                              ) /
                              _practicePerPage)) /
                      _pages.length,
                  color: const Color(0xFF7658D9),
                  backgroundColor: const Color(0xFFEDE7FA),
                  borderRadius: BorderRadius.circular(8),
                  minHeight: 7,
                ),
                const SizedBox(height: 10),
                if (_sessionTwoPractice)
                  ..._sessionTwoPracticeContent()
                else
                  ..._sessionTwoLessonContent(),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _sessionTwoLessonContent() {
    final captions = [
      t(
        '23 × 3: make 3 rows of 2 tens and 3 ones.',
        '23 × 3: bumuo ng 3 hanay na may tig-2 sampuan at 3 isahan.',
      ),
      t(
        'Ones: 3 rows × 3 ones = 9 ones.',
        'Isahan: 3 hanay × 3 isahan = 9 na isahan.',
      ),
      t(
        'Tens: 3 rows × 2 tens = 6 tens.',
        'Sampuan: 3 hanay × 2 sampuan = 6 na sampuan.',
      ),
      t(
        'Put the columns together: 60 + 9 = 69. No carrying is needed.',
        'Pagsamahin: 60 + 9 = 69. Walang kailangang dalhin.',
      ),
    ];
    return [
      Text(
        captions[_page],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, height: 1.25),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: Center(child: _placeValueBoards(23, 3, showTotals: true)),
      ),
      Row(
        children: [
          Expanded(
            child: SessionReferenceButton(
              label: t('LISTEN', 'PAKINGGAN'),
              color: const Color(0xFF5A9FE8),
              onPressed: _listen,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SessionReferenceButton(
              label: t('PRACTICE', 'MAGSANAY'),
              color: const Color(0xFF39B87C),
              onPressed: () => _setSessionTwoPractice(true),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: SessionReferenceButton(
              label: t('PREVIOUS', 'NAUNA'),
              color: const Color(0xFF7658D9),
              onPressed: _page > 0
                  ? () {
                      setState(() => _page--);
                      _reset();
                      unawaited(_save());
                    }
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SessionReferenceButton(
              label: _page == _pages.length - 1
                  ? t('GO BACK TO SESSION', 'BUMALIK SA SESYON')
                  : t('NEXT PAGE', 'SUSUNOD'),
              color: const Color(0xFFFF9633),
              onPressed: _page == _pages.length - 1
                  ? (!_busy &&
                            (_reviewMode ||
                                List.generate(
                                  _pages.length,
                                  (page) => page,
                                ).every(
                                  (page) =>
                                      (_learnCounts[page] ?? 0) >=
                                      _practicePerPage,
                                ))
                        ? _complete
                        : null)
                  : (_reviewMode || _pagePracticeDone
                        ? () {
                            setState(() => _page++);
                            _newLearnProblem();
                          }
                        : null),
            ),
          ),
        ],
      ),
    ];
  }

  Widget _placeValueBoards(int number, int rows, {bool showTotals = false}) {
    final digits = '$number'.split('').map(int.parse).toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < digits.length; i++)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  switch (digits.length - i) {
                    1 => t('ONES', 'ISAHAN'),
                    2 => t('TENS', 'SAMPUAN'),
                    _ => t('HUNDREDS', 'SANDAAN'),
                  },
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF7658D9),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (digits[i] == 0)
                  const SizedBox(
                    height: 72,
                    child: Center(
                      child: Text(
                        '0',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  )
                else
                  MultiplicationModelBoard(
                    mode: MultiplicationModel.array,
                    first: rows,
                    second: digits[i],
                  ),
                Text(
                  '$rows × ${digits[i]}${showTotals ? ' = ${rows * digits[i]}' : ''}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF17354C),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _sessionTwoPracticeContent() {
    final question = _learnQuestion;
    return [
      Text(
        t(
          'Find the product using rows and columns.',
          'Hanapin ang produkto gamit ang mga hanay at kolum.',
        ),
        textAlign: TextAlign.center,
      ),
      SizedBox(
        height: 60,
        child: FittedBox(
          child: ProductDisplay(item: question, vertical: false),
        ),
      ),
      Expanded(
        child: Center(
          child: SizedBox(
            height: 95,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: 240,
                child: _placeValueBoards(question.a!, question.b!),
              ),
            ),
          ),
        ),
      ),
      TextField(
        controller: _answer,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: t('Your answer', 'Iyong sagot'),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      if (_feedback || _message != null)
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            _feedback
                ? (_correct
                      ? t('Correct! Well done.', 'Tama! Magaling.')
                      : t(
                          'Try again or choose a new problem.',
                          'Subukan muli o pumili ng bagong tanong.',
                        ))
                : _message!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _correct
                  ? Colors.green.shade800
                  : Colors.deepOrange.shade800,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: SessionReferenceButton(
              label: t('RESET', 'ULITIN'),
              color: const Color(0xFFEE6262),
              onPressed: _reset,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SessionReferenceButton(
              label: t('HINT', 'PAHIWATIG'),
              color: const Color(0xFF9B7BFF),
              onPressed: () async {
                setState(() => _hint = true);
                await showSessionHintHud(
                  context,
                  hint: t(
                    'Count the rows in each place-value column.',
                    'Bilangin ang mga hanay sa bawat puwesto.',
                  ),
                  language: _language,
                  solution: HintSolution.fromItem(question, session: 2),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SessionReferenceButton(
              label: t('CHECK', 'SURIIN'),
              color: const Color(0xFF39B87C),
              onPressed: _feedback ? null : () => _check(question.answer),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: SessionReferenceButton(
              label: t('LESSON', 'ARALIN'),
              color: const Color(0xFFEE6262),
              onPressed: () => _setSessionTwoPractice(false),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SessionReferenceButton(
              label: _feedback && !_correct
                  ? t('TRY AGAIN', 'SUBUKAN MULI')
                  : t('NEXT', 'SUSUNOD'),
              color: const Color(0xFF7658D9),
              onPressed: !_feedback
                  ? null
                  : (!_correct ? _reset : _newLearnProblem),
            ),
          ),
        ],
      ),
      if (_feedback && !_correct)
        TextButton(
          onPressed: _newLearnProblem,
          child: Text(t('NEXT PROBLEM', 'BAGONG TANONG')),
        ),
    ];
  }

  List<Widget> _lesson() {
    final example = SessionCurriculum.example(s);
    final workedExample = s == 5 && _page == 2
        ? SessionItem.product(1248, 3)
        : SessionItem.product(example.$1, example.$2);
    final question = _learnQuestion;
    return [
      Text(
        t('LEARNING PROGRESS', 'PAG-UNLAD SA PAG-AARAL'),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF17354C),
          fontWeight: FontWeight.w900,
        ),
      ),
      Text(
        '${(_page / _pages.length * 100).round()}%',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Color(0xFF526781)),
      ),
      LinearProgressIndicator(
        value: _page / _pages.length,
        minHeight: 10,
        color: const Color(0xFF7658D9),
        backgroundColor: const Color(0xFFEDE7FA),
        borderRadius: BorderRadius.circular(10),
      ),
      const SizedBox(height: 12),
      Text(
        t(
          'PAGE ${_page + 1} / ${_pages.length}',
          'PAHINA ${_page + 1} / ${_pages.length}',
        ),
        style: const TextStyle(
          color: Color(0xFF7658D9),
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 18),
      Text(
        text(_pages[_page]),
        style: const TextStyle(fontSize: 20, height: 1.5),
      ),
      _methodExample(workedExample),
      LessonAction(
        label: t('LISTEN', 'PAKINGGAN'),
        icon: Icons.volume_up_rounded,
        orange: true,
        color: const Color(0xFFFFC552),
        onPressed: _listen,
      ),
      Text(
        t(
          'Your turn! Practice problem ${_learnSerial + 1}',
          'Ikaw naman! Pagsasanay ${_learnSerial + 1}',
        ),
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      Text(
        t(
          '${(_learnCounts[_page] ?? 0).clamp(0, _practicePerPage)} of $_practicePerPage problems checked on this page',
          '${(_learnCounts[_page] ?? 0).clamp(0, _practicePerPage)} sa $_practicePerPage pagsasanay ang nasuri sa pahinang ito',
        ),
      ),
      LinearProgressIndicator(
        value: ((_learnCounts[_page] ?? 0) / _practicePerPage).clamp(0.0, 1.0),
        color: const Color(0xFF22A878),
        backgroundColor: const Color(0xFFE4F4ED),
        minHeight: 6,
        borderRadius: BorderRadius.circular(6),
      ),
      const SizedBox(height: 12),
      Text(
        _methodName,
        style: const TextStyle(
          color: Color(0xFF7658D9),
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 8),
      Text(text(question.prompt), style: const TextStyle(fontSize: 19)),
      ProductDisplay(item: question, vertical: s != 1),
      if (s == 2) _noRegroupingPractice(question),
      if (s == 4) LatticeGrid(a: question.a!, b: question.b!),
      _answerField(),
      ..._checkControls(question),
      if (_feedback) ...[
        Text(
          _correct
              ? t('Correct! Well done.', 'Tama! Magaling.')
              : t(
                  'Good effort! Try again or move to a fresh problem.',
                  'Magandang pagsisikap! Subukan muli o lumipat sa bagong tanong.',
                ),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: _correct
                ? Colors.green.shade800
                : Colors.deepOrange.shade800,
          ),
        ),
        Text(text(question.explanation)),
        if (!_correct)
          LessonAction(
            label: t('TRY AGAIN', 'SUBUKAN MULI'),
            orange: true,
            color: const Color(0xFFFFC552),
            onPressed: () {
              _reset();
              setState(() => _hint = true);
            },
          ),
        LessonAction(
          label: t('NEXT PROBLEM', 'BAGONG TANONG'),
          color: const Color(0xFFFFC552),
          onPressed: _newLearnProblem,
        ),
      ],
      if (_pagePracticeDone && !_feedback)
        Text(
          t(
            'Page practice complete. Keep practicing or continue.',
            'Tapos na ang pagsasanay sa pahina. Magsanay pa o magpatuloy.',
          ),
        ),
      if (_page > 0)
        LessonAction(
          label: t('PREVIOUS', 'NAUNA'),
          orange: true,
          color: const Color(0xFFFFC552),
          onPressed: () {
            setState(() => _page--);
            _newLearnProblem();
          },
        ),
      if (_page < _pages.length - 1)
        LessonAction(
          label: t('NEXT PAGE', 'SUSUNOD'),
          color: const Color(0xFFFFC552),
          onPressed: _reviewMode || _pagePracticeDone
              ? () {
                  setState(() => _page++);
                  _newLearnProblem();
                }
              : null,
        ),
      if (_page == _pages.length - 1)
        LessonAction(
          label: t('GO BACK TO SESSION', 'BUMALIK SA SESYON'),
          icon: Icons.arrow_back_rounded,
          color: const Color(0xFFFFC552),
          onPressed:
              !_busy &&
                  (_reviewMode ||
                      (List.generate(_pages.length, (page) => page).every(
                            (page) =>
                                (_learnCounts[page] ?? 0) >= _practicePerPage,
                          ) &&
                          (s != 1 || _viewed.length == 12)))
              ? _complete
              : null,
        ),
    ];
  }

  Widget _noRegroupingPractice(SessionItem question) {
    final steps = HintSolution.fromItem(question, session: 2).steps;
    final visibleSteps = _step.clamp(0, steps.length);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD4E2F1), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('SOLVE STEP BY STEP', 'LUTASIN NANG HAKBANG-HAKBANG'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF7658D9),
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Start at the ones. Reveal each step to see what to write. No carrying is needed.',
              'Magsimula sa isahan. Ipakita ang bawat hakbang upang makita ang isusulat. Walang kailangang dalhin.',
            ),
            textAlign: TextAlign.center,
          ),
          for (var index = 0; index < visibleSteps; index++)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                key: ValueKey('no-regrouping-step-$index'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDED4FA)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${t('STEP', 'HAKBANG')} ${index + 1}: ${steps[index].equation}',
                      style: const TextStyle(
                        color: Color(0xFF17354C),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(text(steps[index].description)),
                    if (steps[index].working != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${t('PRODUCT SO FAR', 'PRODUKTO SA NGAYON')}: ${steps[index].working}',
                        style: const TextStyle(
                          color: Color(0xFF168257),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          SessionReferenceButton(
            label: visibleSteps < steps.length
                ? t('SHOW NEXT STEP', 'IPAKITA ANG SUSUNOD')
                : t('ALL STEPS SHOWN', 'NAIPAKITA NA LAHAT'),
            color: const Color(0xFF7658D9),
            onPressed: visibleSteps < steps.length
                ? () => setState(() => _step = visibleSteps + 1)
                : null,
          ),
        ],
      ),
    );
  }

  String get _methodName => switch (s) {
    1 => t('MULTIPLICATION TABLE', 'TALAHANAYAN NG PAGPAPARAMI'),
    2 => t('WITHOUT REGROUPING', 'WALANG PAGDADALA'),
    3 => t('WITH REGROUPING', 'MAY PAGDADALA'),
    4 => t('SQUARE METHOD', 'PARAAN NG PARISUKAT'),
    5 => t('MULTIPLY COLUMN BY COLUMN', 'IPARAMI BAWAT PUWESTO'),
    6 => t('PARTIAL PRODUCTS', 'BAHAGYANG PRODUKTO'),
    _ => t('GROUP MULTIPLICATION', 'PANGKATANG PAGPAPARAMI'),
  };

  String get _methodHint => switch (s) {
    1 => t(
      'Use the multiplication table to find the matching row.',
      'Gamitin ang talahanayan upang hanapin ang tamang hanay.',
    ),
    2 => t(
      'Multiply each column from right to left. No carrying is needed.',
      'Iparami ang bawat puwesto mula kanan pakaliwa. Walang kailangang dalhin.',
    ),
    3 => t(
      'Multiply from right to left. Write the ones and carry the tens to the next column.',
      'Iparami mula kanan pakaliwa. Isulat ang isahan at dalhin ang sampuan sa susunod na puwesto.',
    ),
    4 => t(
      'Fill each square with a digit product, then add along the diagonals.',
      'Punan ang bawat kahon ng produkto ng mga digit, saka idagdag ang mga pahilis.',
    ),
    5 => t(
      'Multiply each place from right to left, including zero digits. Carry when needed.',
      'Iparami ang bawat puwesto mula kanan pakaliwa, pati ang mga sero. Magdala kung kailangan.',
    ),
    _ => t(
      'Separate the multiplier into ones and tens. Align the partial products by place value.',
      'Hatiin ang multiplier sa isahan at sampuan. Ihanay ang mga bahagyang produkto ayon sa puwesto.',
    ),
  };

  Widget _methodExample(SessionItem example) {
    final solution = HintSolution.fromItem(example, session: s);
    final allSteps = solution.steps;
    final List<HintStep> steps;
    if (s == 1 || s >= 7) {
      steps = allSteps;
    } else if (s == 4) {
      steps = _page == 0
          ? []
          : _page == 1
          ? allSteps
                .where((step) => step.description.en.startsWith('Box'))
                .toList()
          : _page == 2
          ? allSteps
                .where((step) => step.description.en.startsWith('Diagonal'))
                .toList()
          : [allSteps.last];
    } else if (s == 6) {
      steps = _page == 0
          ? []
          : _page == 1
          ? [allSteps.first]
          : _page == 2
          ? [allSteps[1]]
          : allSteps.skip(2).toList();
    } else if (_page == 0) {
      steps = [];
    } else if (_page == 1) {
      steps = [allSteps.first];
    } else if (_page == 2 && s != 5) {
      steps = allSteps.skip(1).take(allSteps.length - 2).toList();
    } else {
      steps = allSteps;
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD4E2F1), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${t('WORKED EXAMPLE', 'HALIMBAWA')} • $_methodName',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF7658D9),
              fontWeight: FontWeight.w900,
            ),
          ),
          ProductDisplay(
            item: example,
            reveal: _page > 0 || s == 1 || s >= 7,
            vertical: s != 1,
          ),
          if (s == 4)
            LatticeGrid(a: example.a!, b: example.b!, reveal: _page > 0),
          for (final step in steps)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.equation,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF17354C),
                    ),
                  ),
                  Text(
                    text(step.description),
                    style: const TextStyle(height: 1.35),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _newLearnProblem() {
    setState(() {
      final previous = _learnQuestion;
      _learnSerial++;
      if (_learnProblems.isNotEmpty &&
          _learnSerial % _learnProblems.length == 0) {
        _learnProblems.shuffle(Random.secure());
        if (SessionProblemBank.identity(_learnProblems.first) ==
            SessionProblemBank.identity(previous)) {
          final next = _learnProblems[1];
          _learnProblems[1] = _learnProblems[0];
          _learnProblems[0] = next;
        }
      }
    });
    _reset();
    unawaited(_save());
  }

  List<SessionItem> get _stationItems => switch (s) {
    1 => [
      SessionCurriculum.check(
        'Skip count by $_table. What is the fifth landing?',
        'Bumilang nang tig-$_table. Ano ang ikalimang bilang?',
        _table * 5,
        [16, 18, 20, 24],
        'Add $_table on each jump.',
        'Magdagdag ng $_table sa bawat lundag.',
      ),
      SessionItem.product(3, 4),
      SessionCurriculum.check(
        'Complete the row: 6, 12, 18, __, 30, 36.',
        'Punan ang hanay: 6, 12, 18, __, 30, 36.',
        24,
        [20, 24, 26, 28],
        'Each step adds 6.',
        'Magdagdag ng 6 sa bawat hakbang.',
      ),
    ],
    2 => [
      SessionItem.product(23, 3),
      SessionCurriculum.check(
        'Does 26 × 3 need carrying? Enter 1 for yes, 0 for no.',
        'May pagdadala ba sa 26 × 3? 1 kung oo, 0 kung hindi.',
        1,
        [0, 1, 2, 3],
        'Check the ones digit: is 6 × 3 at least 10?',
        'Suriin ang isahan: ang 6 × 3 ba ay 10 o higit?',
      ),
      SessionItem.product(213, 3),
    ],
    3 => [
      SessionCurriculum.check(
        'Does 14 × 5 need carrying? Enter 1 for yes, 0 for no.',
        'May pagdadala ba sa 14 × 5? 1 kung oo, 0 kung hindi.',
        1,
        [0, 1, 2, 3],
        'Check 4 × 5.',
        'Suriin ang 4 × 5.',
      ),
      SessionCurriculum.check(
        '36 × 4: 6 × 4 = 24. What digit is carried?',
        '36 × 4: 6 × 4 = 24. Anong digit ang dadalhin?',
        2,
        [0, 2, 4, 6],
        'Carry the tens, not the ones.',
        'Dalhin ang sampuan, hindi ang isahan.',
      ),
      SessionItem.product(26, 3),
    ],
    4 => [
      SessionCurriculum.check(
        '21 × 32: how many grid boxes do you need?',
        '21 × 32: ilang kahon ang kailangan?',
        4,
        [2, 3, 4, 6],
        'Count columns × rows.',
        'Bilangin ang hanay sa itaas × hanay sa gilid.',
      ),
      SessionCurriculum.check(
        '21 × 32: top digit 2, side digit 3. Enter the box product.',
        '21 × 32: digit na 2 sa itaas at 3 sa gilid. Ilagay ang produkto sa kahon.',
        6,
        [3, 6, 9, 12],
        'Multiply the top digit by the side digit.',
        'Iparami ang digit sa itaas sa digit sa gilid.',
      ),
      SessionItem.product(34, 12),
    ],
    5 => [
      SessionItem.product(736, 7),
      SessionCurriculum.check(
        'Estimate 675 × 9 using 700 × 9.',
        'Tantiyahin ang 675 × 9 gamit ang 700 × 9.',
        6300,
        [6000, 6300, 6700, 7000],
        'Round 675 to the nearest hundred.',
        'I-round ang 675 sa pinakamalapit na sandaan.',
      ),
      SessionItem.product(507, 8),
    ],
    6 => [
      SessionCurriculum.check(
        '238 × 24: enter the first partial product (238 × 4).',
        '238 × 24: ilagay ang unang bahagyang produkto (238 × 4).',
        952,
        [852, 952, 4760, 5712],
        'Multiply by the ones digit first.',
        'Iparami muna sa digit sa isahan.',
      ),
      SessionCurriculum.check(
        '46 × 13: enter the tens partial product (46 × 10).',
        '46 × 13: ilagay ang bahagyang produkto sa sampuan (46 × 10).',
        460,
        [46, 138, 460, 598],
        'The tens row needs a zero in the ones place.',
        'Kailangan ng sero sa isahan ng hanay ng sampuan.',
      ),
      SessionItem.product(114, 12, masked: '11_', digit: 4),
    ],
    _ => [
      SessionCurriculum.check(
        'Does 27 × 16 need carrying? 1 for yes, 0 for no.',
        'May pagdadala ba sa 27 × 16? 1 kung oo, 0 kung hindi.',
        1,
        [0, 1, 2, 3],
        'Check each digit product and each column sum.',
        'Suriin ang produkto ng bawat digit at kabuuan sa bawat hanay.',
      ),
      SessionCurriculum.check(
        'Estimate 329 × 27 using 330 × 30.',
        'Tantiyahin ang 329 × 27 gamit ang 330 × 30.',
        9900,
        [9000, 9900, 990, 99000],
        'Round both factors before multiplying.',
        'I-round muna ang dalawang factor.',
      ),
      SessionItem.product(36, 16),
    ],
  };

  List<LessonText> get _exploreNames => switch (s) {
    1 => const [
      LessonText('Skip-Count Strip', 'Bilangang Palundag'),
      LessonText('Array Builder', 'Bumuo ng Hanay'),
      LessonText('Complete the Row', 'Punan ang Hanay'),
    ],
    2 => const [
      LessonText('Place-Value Builder', 'Bumuo ng Halaga'),
      LessonText('Carry or No Carry?', 'May Dala o Wala?'),
      LessonText('Complete the Product', 'Punan ang Produkto'),
    ],
    3 => const [
      LessonText('Carry or Not?', 'May Dala o Wala?'),
      LessonText('Place the Carry', 'Ilagay ang Dala'),
      LessonText('Fix the Mistake', 'Itama ang Mali'),
    ],
    4 => const [
      LessonText('Build the Grid', 'Bumuo ng Parisukat'),
      LessonText('Fill the Boxes', 'Punan ang mga Kahon'),
      LessonText('Add the Diagonals', 'Idagdag ang Pahilis'),
    ],
    5 => const [
      LessonText('Digit Builder', 'Bumuo ng Digit'),
      LessonText('Estimate First', 'Tantiyahin Muna'),
      LessonText('Error Detective', 'Hanapin ang Mali'),
    ],
    6 => const [
      LessonText('Partial Product Builder', 'Bumuo ng Bahagyang Produkto'),
      LessonText('Shift the Row', 'Ilipat ang Hanay'),
      LessonText('Missing Digit', 'Nawawalang Digit'),
    ],
    _ => const [
      LessonText('Sort the Problems', 'Pangkatin ang mga Tanong'),
      LessonText('Estimate First', 'Tantiyahin Muna'),
      LessonText('Team Check', 'Pangkatang Pagsusuri'),
    ],
  };

  Future<void> _chooseExploreSection({bool initial = false}) async {
    final names = _exploreNames;
    setState(() => _exploreChoosing = true);
    final selected = await showDialog<int>(
      context: context,
      barrierDismissible: !initial,
      barrierColor: const Color(0xAA244953),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFCFEFF), Color(0xFFE2F3FF)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0xFF2369A8), offset: Offset(0, 8)),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('CHOOSE WHAT TO EXPLORE', 'PUMILI NG TUKLASIN'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF17354C),
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      'Your solved count continues when you change parts.',
                      'Magpapatuloy ang bilang ng nasagutan kahit magpalit ng bahagi.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF526781)),
                  ),
                  const SizedBox(height: 18),
                  for (var index = 0; index < names.length; index++) ...[
                    SessionReferenceButton(
                      label: text(names[index]),
                      color: const [
                        Color(0xFF5A9FE8),
                        Color(0xFF39B87C),
                        Color(0xFF9B7BFF),
                      ][index],
                      onPressed: () => Navigator.pop(dialogContext, index),
                    ),
                    const SizedBox(height: 14),
                  ],
                  SessionReferenceButton(
                    label: t('GO BACK TO SESSION', 'BUMALIK SA SESYON'),
                    color: const Color(0xFFEE6262),
                    onPressed: () => Navigator.pop(dialogContext, -1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _exploreChoosing = false);
    if (selected == null) return;
    if (selected < 0) {
      goBackToSession(context, s);
      return;
    }
    setState(() {
      _exploreSection = selected;
      _answer.clear();
      _feedback = false;
      _correct = false;
      _hint = false;
      _message = null;
    });
    unawaited(_save());
  }

  void _nextExploreProblem() {
    if (!_exploreCounted || _exploreSolved >= _exploreGoal) return;
    setState(() {
      _exploreSerial++;
      _exploreCounted = false;
    });
    _reset();
    unawaited(_save());
  }

  List<Widget> _stations() {
    final item = _exploreBanks.isEmpty
        ? _stationItems[_page]
        : _exploreQuestion;
    final names = _exploreNames;
    return [
      Text(
        t(
          'PROBLEM ${(_exploreSolved + 1).clamp(1, _exploreGoal)} OF $_exploreGoal',
          'TANONG ${(_exploreSolved + 1).clamp(1, _exploreGoal)} SA $_exploreGoal',
        ),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF7658D9),
          fontWeight: FontWeight.w900,
        ),
      ),
      LinearProgressIndicator(
        value: _exploreSolved / _exploreGoal,
        minHeight: 10,
        color: const Color(0xFF22B774),
        backgroundColor: const Color(0xFFE4F4ED),
        borderRadius: BorderRadius.circular(10),
      ),
      const SizedBox(height: 12),
      SessionReferenceButton(
        label: t('CHANGE PART', 'PALIT BAHAGI'),
        icon: Icons.grid_view_rounded,
        color: const Color(0xFF5A9FE8),
        onPressed: () => _chooseExploreSection(),
      ),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFBCA0FF), Color(0xFF7658D9)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0xFF5238AA), offset: Offset(0, 5)),
          ],
        ),
        child: Text(
          text(names[_exploreSection]),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(height: 22),
      Text(text(item.prompt), style: const TextStyle(fontSize: 20)),
      const SizedBox(height: 16),
      if (s == 1 && _exploreSection != 1)
        _exploreSequence(item)
      else if (s == 1 && _exploreSection == 1) ...[
        _array(_turned ? item.b! : item.a!, _turned ? item.a! : item.b!),
        Text(
          _turned ? '${item.b} × ${item.a}' : '${item.a} × ${item.b}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        LessonAction(
          label: t('TURN ARRAY', 'BALIGTARIN'),
          orange: true,
          onPressed: () => setState(() => _turned = !_turned),
        ),
      ] else
        ProductDisplay(item: item, vertical: s != 1),
      if (s == 4 && item.a != null && item.b != null)
        LatticeGrid(a: item.a!, b: item.b!),
      _answerField(),
      ..._checkControls(item),
      if (_exploreCounted && _exploreSolved < _exploreGoal)
        LessonAction(
          label: t('NEXT PROBLEM', 'SUSUNOD NA TANONG'),
          color: const Color(0xFF39B87C),
          onPressed: _nextExploreProblem,
        ),
      if (!_exploreChoosing && (_reviewMode || _exploreSolved >= _exploreGoal))
        LessonAction(
          label: t('GO BACK TO SESSION', 'BUMALIK SA SESYON'),
          icon: Icons.arrow_back_rounded,
          color: const Color(0xFF39B87C),
          onPressed: _busy ? null : _complete,
        ),
    ];
  }

  Widget _exploreSequence(SessionItem item) {
    final base = item.a!;
    final target = item.b!;
    final length = _exploreSection == 0 ? target : 6;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 1; index <= length; index++) ...[
            if (index > 1)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 5),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: Color(0xFF7658D9),
                ),
              ),
            Container(
              width: 56,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: index == target
                    ? const Color(0xFFFFE4A3)
                    : const Color(0xFFF2EEFF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: index == target
                      ? const Color(0xFFFFB52E)
                      : const Color(0xFFBCA0FF),
                  width: 2,
                ),
              ),
              child: Text(
                index == target ? '?' : '${base * index}',
                style: const TextStyle(
                  color: Color(0xFF17354C),
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _array(int rows, int columns) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 250),
    child: Column(
      key: ValueKey('$rows:$columns'),
      children: [
        for (var row = 0; row < rows; row++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                columns,
                (_) => const Flexible(
                  child: Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.circle,
                      color: Color(0xFFFFB62E),
                      size: 17,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  List<Widget> _lab() {
    if (s >= 7) {
      return [
        Text(
          t(
            'Complete Easy and Average with your group. Roles rotate every five items.',
            'Tapusin ang Madali at Katamtaman kasama ang pangkat. Magpalitan ng tungkulin bawat limang tanong.',
          ),
        ),
        for (final level in ['easy', 'average'])
          LessonAction(
            label: level == 'easy'
                ? t('EASY', 'MADALI')
                : t('AVERAGE', 'KATAMTAMAN'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SessionAssessmentScreen(
                  sessionNumber: s,
                  groupLevel: level,
                ),
              ),
            ),
          ),
        LessonAction(
          label: t('GO BACK TO SESSION', 'BUMALIK SA SESYON'),
          icon: Icons.arrow_back_rounded,
          onPressed: () => goBackToSession(context, s),
        ),
      ];
    }
    final item = SessionItem.product(_a, _b);
    final steps = _steps(_a, _b);
    return [
      Text(
        t(
          'Predict, change the factors, then reveal one step at a time.',
          'Humula, baguhin ang mga factor, at ipakita ang bawat hakbang.',
        ),
        style: const TextStyle(fontSize: 19),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _aInput,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t('First factor', 'Unang factor'),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _bInput,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t('Second factor', 'Ikalawang factor'),
              ),
            ),
          ),
        ],
      ),
      LessonAction(
        label: t('CHANGE FACTORS', 'BAGUHIN'),
        orange: true,
        onPressed: () {
          final a = int.tryParse(_aInput.text), b = int.tryParse(_bInput.text);
          final maxA = s == 1
              ? 12
              : s == 2 || s == 3
              ? 999
              : 9999;
          final maxB = s == 1
              ? 12
              : s == 2 || s == 3 || s == 5
              ? 9
              : 99;
          if (a == null ||
              b == null ||
              a < 1 ||
              a > maxA ||
              b < 1 ||
              b > maxB ||
              (s == 4 && b < 10)) {
            setState(
              () => _message = t(
                'Use factors 1–$maxA and ${s == 4 ? 10 : 1}–$maxB.',
                'Gumamit ng factor na 1–$maxA at ${s == 4 ? 10 : 1}–$maxB.',
              ),
            );
            return;
          }
          setState(() {
            _a = a;
            _b = b;
          });
          _reset();
          unawaited(_save());
        },
      ),
      ProductDisplay(item: item, vertical: s != 1),
      if (s == 1) ...[
        _array(_a, _b),
        Text(List.filled(_a, '$_b').join(' + '), textAlign: TextAlign.center),
        Text(
          t('Turn around: $_b × $_a', 'Baligtarin: $_b × $_a'),
          textAlign: TextAlign.center,
        ),
      ],
      if (s == 4) LatticeGrid(a: _a, b: _b, reveal: _step > 0),
      if (s == 2)
        Text(
          _hasCarry(_a, _b)
              ? t(
                  'Carrying needed — visit Session 3',
                  'May pagdadala — balikan ang Sesyon 3',
                )
              : t('No carrying needed', 'Walang pagdadala'),
          style: TextStyle(
            color: _hasCarry(_a, _b) ? Colors.deepOrange : Colors.green,
            fontWeight: FontWeight.bold,
          ),
        ),
      ...steps
          .take(_step)
          .map(
            (step) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                step,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      LessonAction(
        label: t('STEP', 'HAKBANG'),
        onPressed: _step < steps.length ? () => setState(() => _step++) : null,
      ),
      Text(
        t(
          'Predict the product, then check.',
          'Hulaan ang produkto, saka suriin.',
        ),
      ),
      _answerField(),
      ..._checkControls(item),
      LessonAction(
        label: t('TRY A CHALLENGE', 'HAMON'),
        orange: true,
        onPressed: () {
          if (_challenge == _challengeProblems.length) {
            _challengeProblems.shuffle(Random.secure());
            _challenge = 0;
          }
          final example = _challengeProblems[_challenge++];
          setState(() {
            _a = example.a!;
            _b = example.b!;
            _aInput.text = '$_a';
            _bInput.text = '$_b';
          });
          _reset();
          unawaited(_save());
        },
      ),
      if (_reviewMode || _attempted.isNotEmpty)
        LessonAction(
          label: t('GO BACK TO SESSION', 'BUMALIK SA SESYON'),
          icon: Icons.arrow_back_rounded,
          onPressed: _busy ? null : _complete,
        ),
    ];
  }

  bool _hasCarry(int a, int b) {
    var carry = 0;
    for (final digit in '$a'.split('').reversed) {
      final product = int.parse(digit) * b + carry;
      if (product >= 10) return true;
      carry = product ~/ 10;
    }
    return false;
  }

  List<String> _steps(int a, int b) {
    if (s == 1) {
      return [
        for (var groups = 1; groups <= a; groups++)
          '$groups × $b = ${groups * b}',
        t('Turn around: $b × $a = ${a * b}', 'Baligtarin: $b × $a = ${a * b}'),
      ];
    }
    if (s == 4) {
      return [
        t(
          'Fill each box: multiply the top digit by the side digit. Tens above; ones below.',
          'Punan ang kahon: iparami ang digit sa itaas sa nasa gilid. Sampuan sa itaas; isahan sa ibaba.',
        ),
        ..._partialSteps(a, b),
      ];
    }
    if (b >= 10) return _partialSteps(a, b);
    var carry = 0;
    final steps = <String>[];
    var place = 1;
    for (final digit in '$a'.split('').reversed) {
      final product = int.parse(digit) * b + carry;
      steps.add(
        t(
          'Place $place: $digit × $b + $carry = $product. Write ${product % 10}; carry ${product ~/ 10}.',
          'Puwesto $place: $digit × $b + $carry = $product. Isulat ang ${product % 10}; dalhin ang ${product ~/ 10}.',
        ),
      );
      carry = product ~/ 10;
      place *= 10;
    }
    if (carry > 0) {
      steps.add(
        t(
          'Write the remaining carry $carry on the left.',
          'Isulat ang natirang dala na $carry sa kaliwa.',
        ),
      );
    }
    steps.add('$a × $b = ${a * b}');
    return steps;
  }

  List<String> _partialSteps(int a, int b) => [
    '$a × ${b % 10} = ${a * (b % 10)}',
    '$a × ${b ~/ 10 * 10} = ${a * (b ~/ 10) * 10}',
    '${a * (b % 10)} + ${a * (b ~/ 10) * 10} = ${a * b}',
  ];

  Widget _answerField() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: TextField(
      controller: _answer,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: const TextStyle(fontSize: 20, color: Color(0xFF17354C)),
      decoration: InputDecoration(
        labelText: t('Your answer', 'Iyong sagot'),
        labelStyle: const TextStyle(color: Color(0xFF526781)),
        filled: _learn || _explore,
        fillColor: const Color(0xFFF5F7FC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF7658D9), width: 2),
        ),
      ),
    ),
  );

  List<Widget> _checkControls(SessionItem item) => [
    Row(
      children: [
        Expanded(
          child: SessionReferenceButton(
            label: t('RESET', 'ULITIN'),
            color: _learn ? const Color(0xFFFFC552) : const Color(0xFFEE6262),
            onPressed: _reset,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SessionReferenceButton(
            label: t('HINT', 'PAHIWATIG'),
            color: _learn ? const Color(0xFFFFC552) : const Color(0xFF9B7BFF),
            onPressed: () async {
              setState(() => _hint = true);
              await showSessionHintHud(
                context,
                hint: _learn ? _methodHint : text(item.hint),
                language: _language,
                solution: HintSolution.fromItem(
                  item,
                  lattice: s == 4,
                  session: _learn ? s : null,
                ),
              );
            },
          ),
        ),
        if (_learn && (s == 1 || s == 2)) ...[
          const SizedBox(width: 10),
          Expanded(
            child: SessionReferenceButton(
              label: t('TABLE', 'TALAAN'),
              color: const Color(0xFFFFC552),
              onPressed: () async {
                final result = await showMultiplicationTableHud(
                  context,
                  language: _language,
                  initialTable: _table,
                  discoveredTables: _viewed,
                );
                if (result != null && mounted) {
                  setState(() {
                    _table = result.table;
                    _viewed.addAll(result.discovered);
                  });
                  unawaited(_save());
                }
              },
            ),
          ),
        ],
      ],
    ),
    const SizedBox(height: 10),
    LessonAction(
      label: t('CHECK', 'SURIIN'),
      color: _learn ? const Color(0xFFFFC552) : null,
      onPressed: (_learn && _feedback) || (_explore && _exploreCounted)
          ? null
          : () => _check(item.answer),
    ),
  ];
}
