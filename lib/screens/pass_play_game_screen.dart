import 'dart:async';
import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../models/game_settings.dart';
import '../models/game_state.dart';
import '../models/player_model.dart';
import '../models/round_result.dart';
import '../services/game_engine.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import '../widgets/countdown_timer_widget.dart';
import '../widgets/leaderboard_widget.dart';
import '../widgets/role_card.dart';

class PassPlayGameScreen extends StatefulWidget {
  final List<String> playerNames;
  final WordCategory category;
  final GameSettings settings;

  const PassPlayGameScreen({
    super.key,
    required this.playerNames,
    required this.category,
    required this.settings,
  });

  @override
  State<PassPlayGameScreen> createState() => _PassPlayGameScreenState();
}

class _PassPlayGameScreenState extends State<PassPlayGameScreen> {
  late List<PlayerModel> _players;
  final List<String> _recentlyUsedWords = [];

  GamePhase _phase = GamePhase.roleReveal;
  int _currentRound = 0;
  String _secretWord = '';
  List<String> _guessOptions = [];
  List<QuestionPair> _questionPairs = [];

  // تمرير الهاتف أثناء كشف الدور
  int _revealIndex = 0;
  bool _isCardVisible = false;

  // المؤقت
  Timer? _timer;
  int _remainingSeconds = 0;

  // تمرير الهاتف أثناء التصويت السري
  int _voteIndex = 0;
  bool _isVoterReady = false;

  // تمرير الهاتف أثناء تخمين نص كارطة
  List<PlayerModel> _spies = [];
  int _spyGuessIndex = 0;
  bool _isSpyReady = false;

  RoundResult? _roundResult;
  List<RoundAward> _awards = [];

  @override
  void initState() {
    super.initState();
    _players = [
      for (int i = 0; i < widget.playerNames.length; i++)
        PlayerModel(
          id: 'local_$i',
          sessionId: 'local_$i',
          name: widget.playerNames[i],
        ),
    ];
    _startNewRound();
  }

  void _startNewRound() {
    _stopTimer();
    _currentRound += 1;
    final setup = GameEngine.setupRound(
      players: _players,
      category: widget.category,
      spyCount: widget.settings.spyCount,
      recentlyUsedWords: _recentlyUsedWords,
    );
    _secretWord = setup.secretWord;
    _guessOptions = setup.guessOptions;
    _questionPairs = setup.questionPairs;
    _recentlyUsedWords.add(_secretWord);
    if (_recentlyUsedWords.length > 20) _recentlyUsedWords.removeAt(0);

    _spies = _players.where((p) => p.isSpy).toList();
    _revealIndex = 0;
    _isCardVisible = false;
    _voteIndex = 0;
    _isVoterReady = false;
    _spyGuessIndex = 0;
    _isSpyReady = false;
    _roundResult = null;
    _phase = GamePhase.roleReveal;
    setState(() {});
  }

  void _startDiscussionTimer() {
    _stopTimer();
    _remainingSeconds = widget.settings.discussionSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        _remainingSeconds = 0;
        _stopTimer();
        SoundService.instance.playAlarm();
        setState(() {});
      } else {
        _remainingSeconds -= 1;
        if (_remainingSeconds <= 10) {
          SoundService.instance.playTick();
        }
        setState(() {});
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _enterDiscussion() {
    SoundService.instance.playTap();
    setState(() => _phase = GamePhase.discussion);
    _startDiscussionTimer();
  }

  void _enterVoting() {
    _stopTimer();
    SoundService.instance.playTap();
    setState(() {
      _phase = GamePhase.voting;
      _voteIndex = 0;
      _isVoterReady = false;
    });
  }

  void _castVote(String targetId) {
    SoundService.instance.playTap();
    _players[_voteIndex].votedForId = targetId;
    if (_voteIndex + 1 < _players.length) {
      setState(() {
        _voteIndex += 1;
        _isVoterReady = false;
      });
    } else {
      setState(() {
        _phase = GamePhase.spyGuess;
        _spyGuessIndex = 0;
        _isSpyReady = false;
      });
    }
  }

  void _castSpyGuess(String word) {
    SoundService.instance.playTap();
    _spies[_spyGuessIndex].guessedWord = word;
    if (_spyGuessIndex + 1 < _spies.length) {
      setState(() {
        _spyGuessIndex += 1;
        _isSpyReady = false;
      });
    } else {
      _roundResult = GameEngine.evaluateRound(
        roundNumber: _currentRound,
        secretWord: _secretWord,
        categoryName: widget.category.name,
        players: _players,
      );
      SoundService.instance.playWin();
      setState(() => _phase = GamePhase.roundResult);
    }
  }

  void _nextRoundOrFinish() {
    SoundService.instance.playTap();
    if (_currentRound >= widget.settings.totalRounds) {
      _awards = GameEngine.computeEndOfNightAwards(_players);
      SoundService.instance.playWin();
      setState(() => _phase = GamePhase.finalSummary);
    } else {
      _startNewRound();
    }
  }

  void _playAgainSamePlayers() {
    SoundService.instance.playTap();
    _currentRound = 0;
    for (final p in _players) {
      p.resetAllStats();
    }
    _awards = [];
    _startNewRound();
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('الجولة $_currentRound / ${widget.settings.totalRounds}'),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: SoundService.instance.isMuted,
            builder: (_, muted, __) => IconButton(
              icon: Icon(
                muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              ),
              onPressed: () => SoundService.instance.toggleMute(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: _buildPhaseBody(),
        ),
      ),
    );
  }

  Widget _buildPhaseBody() {
    switch (_phase) {
      case GamePhase.roleReveal:
        return _buildRoleReveal();
      case GamePhase.discussion:
        return _buildDiscussion();
      case GamePhase.voting:
        return _buildVoting();
      case GamePhase.spyGuess:
        return _buildSpyGuess();
      case GamePhase.roundResult:
        return _buildRoundResult();
      case GamePhase.finalSummary:
        return _buildFinalSummary();
      case GamePhase.lobby:
        return const SizedBox.shrink();
    }
  }

  Widget _buildRoleReveal() {
    final player = _players[_revealIndex];
    if (!_isCardVisible) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(
                Icons.swap_horiz_rounded,
                size: 56,
                color: AppTheme.accentGold,
              ),
              const SizedBox(height: 16),
              Text(
                'مرر الهاتف إلى ${player.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'تأكد أن حتى واحد ما راهو يشوف في الشاشة معاك.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 26),
              ElevatedButton(
                onPressed: () {
                  SoundService.instance.playReveal();
                  setState(() => _isCardVisible = true);
                },
                child: const Text('اضغط لرؤية دورك'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Text(
          'بطاقة ${player.name}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        IdenticalRoleCard(
          categoryName: widget.category.name,
          isSpy: player.isSpy,
          secretWord: player.isSpy ? null : _secretWord,
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: () {
            SoundService.instance.playTap();
            if (_revealIndex + 1 < _players.length) {
              setState(() {
                _revealIndex += 1;
                _isCardVisible = false;
              });
            } else {
              _enterDiscussion();
            }
          },
          child: Text(
            _revealIndex + 1 < _players.length
                ? 'فهمت، اخفي البطاقة ومرر الهاتف'
                : 'فهمت، ابدأ النقاش والأسئلة!',
          ),
        ),
      ],
    );
  }

  Widget _buildDiscussion() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CountdownTimerWidget(
          remainingSeconds: _remainingSeconds,
          label: 'وقت النقاش والأسئلة (${widget.category.name})',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text(
                      'ثنائيات الأسئلة المقترحة 💬',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        SoundService.instance.playTap();
                        setState(() {
                          _questionPairs =
                              GameEngine.generateQuestionPairs(_players);
                        });
                      },
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('خلط'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final pair in _questionPairs)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      vertical: 11,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderDark),
                    ),
                    child: Text(
                      '${pair.askerName}  يسأل  ${pair.targetName}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: _enterVoting,
          icon: const Icon(Icons.how_to_vote_rounded),
          label: const Text('الانتقال للتصويت السري'),
        ),
      ],
    );
  }

  Widget _buildVoting() {
    final voter = _players[_voteIndex];
    if (!_isVoterReady) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(
                Icons.how_to_vote_rounded,
                size: 52,
                color: AppTheme.accentGold,
              ),
              const SizedBox(height: 14),
              Text(
                'مرر الهاتف إلى ${voter.name} للتصويت السري',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'التصويت سري، حتى "نص كارطة" يصوّت باش يموّه على روحو.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: () {
                  SoundService.instance.playTap();
                  setState(() => _isVoterReady = true);
                },
                child: const Text('جاهز للتصويت'),
              ),
            ],
          ),
        ),
      );
    }

    final candidates = _players.where((p) => p.id != voter.id).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'يا ${voter.name}، شكون هو نص كارطة في رايك؟',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            for (final c in candidates)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton(
                  onPressed: () => _castVote(c.id),
                  child: Text(c.name),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpyGuess() {
    final spy = _spies[_spyGuessIndex];
    if (!_isSpyReady) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(
                Icons.psychology_rounded,
                size: 54,
                color: AppTheme.accentGold,
              ),
              const SizedBox(height: 14),
              Text(
                'الفرصة الأخيرة لـ نص كارطة (${spy.name})!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.accentGold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'مرّر الهاتف لـ نص كارطة باش يحاول يخمن الكلمة السرية من القائمة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: () {
                  SoundService.instance.playTap();
                  setState(() => _isSpyReady = true);
                },
                child: const Text('إظهار قائمة الكلمات للتخمين'),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'يا ${spy.name}، واش كانت الكلمة السرية؟',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.accentGold,
              ),
            ),
            const SizedBox(height: 14),
            for (final word in _guessOptions)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton(
                  onPressed: () => _castSpyGuess(word),
                  child: Text(word),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoundResult() {
    final res = _roundResult!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الكلمة السرية: ${res.secretWord}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.accentGold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'نص كارطة: ${res.spyNames.join(" و ")}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  res.summaryMessage,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'جدول الترتيب بعد الجولة',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        LeaderboardWidget(
          players: _players,
          roundDeltas: res.scoreDeltas,
          highlightSpyIds: res.spyIds,
        ),
        const SizedBox(height: 18),
        ElevatedButton(
          onPressed: _nextRoundOrFinish,
          child: Text(
            _currentRound >= widget.settings.totalRounds
                ? 'عرض الترتيب النهائي والألقاب 🏆'
                : 'الجولة التالية',
          ),
        ),
      ],
    );
  }

  Widget _buildFinalSummary() {
    final sorted = List<PlayerModel>.from(_players)
      ..sort((a, b) => b.score.compareTo(a.score));
    final winner = sorted.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                const Text('🏆', style: TextStyle(fontSize: 52)),
                const SizedBox(height: 8),
                Text(
                  'بطل السهرة: ${winner.name}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.accentGold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'برصيد ${winner.score} نقطة!',
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AwardsListWidget(awards: _awards),
        const SizedBox(height: 12),
        const Text(
          'الترتيب النهائي',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        LeaderboardWidget(players: _players),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: _playAgainSamePlayers,
          icon: const Icon(Icons.replay_rounded),
          label: const Text('إعادة السهرة بنفس اللاعبين'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('العودة للإعدادات'),
        ),
      ],
    );
  }
}
