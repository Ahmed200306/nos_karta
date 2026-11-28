import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/game_state.dart';
import '../models/player_model.dart';
import '../services/lan_host_server.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/countdown_timer_widget.dart';
import '../widgets/leaderboard_widget.dart';
import '../widgets/role_card.dart';

class LanHostScreen extends StatefulWidget {
  final String hostName;

  const LanHostScreen({super.key, required this.hostName});

  @override
  State<LanHostScreen> createState() => _LanHostScreenState();
}

class _LanHostScreenState extends State<LanHostScreen> {
  final LanHostServer _server = LanHostServer();
  bool _starting = true;
  String? _startError;
  int _lastTickPlayed = -1;

  @override
  void initState() {
    super.initState();
    _server.addListener(_onServerChanged);
    _bootServer();
  }

  Future<void> _bootServer() async {
    try {
      final cats = await StorageService.instance.loadCategories();
      final sid = await StorageService.instance.getOrCreateSessionId();
      await _server.start(
        hostName: widget.hostName,
        hostSessionId: sid,
        availableCategories: cats,
      );
      if (mounted) setState(() => _starting = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _starting = false;
          _startError = 'تعذر تشغيل الخادم المحلي: $e';
        });
      }
    }
  }

  void _onServerChanged() {
    if (!mounted) return;
    if (_server.phase == GamePhase.discussion &&
        _server.remainingSeconds <= 10 &&
        _server.remainingSeconds > 0 &&
        _server.remainingSeconds != _lastTickPlayed) {
      _lastTickPlayed = _server.remainingSeconds;
      SoundService.instance.playTick();
    } else if (_server.phase == GamePhase.roundResult && _lastTickPlayed != 0) {
      _lastTickPlayed = 0;
      SoundService.instance.playWin();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _server.removeListener(_onServerChanged);
    _server.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_starting ? 'تشغيل الغرفة...' : _server.roomName),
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
      body: _starting
          ? const Center(child: CircularProgressIndicator())
          : _startError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _startError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.accentCrimson),
                    ),
                  ),
                )
              : SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: _buildBody(),
                  ),
                ),
    );
  }

  Widget _buildBody() {
    switch (_server.phase) {
      case GamePhase.lobby:
        return _buildLobby();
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
      case GamePhase.roleReveal:
        return const SizedBox.shrink();
    }
  }

  Widget _buildLobby() {
    final s = _server.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // بطاقة QR Code + رابط iPhone Safari
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const Text(
                  'انضمام لاعبي iPhone بدون إنترنت 🍎',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.accentGold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'امسح الرمز بكاميرا iPhone أو افتح الرابط في Safari، ولاعبو الأندرويد سيجدون الغرفة تلقائياً.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: QrImageView(
                    data: _server.webUrl,
                    version: QrVersions.auto,
                    size: 168,
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _server.webUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ رابط الغرفة المحلي!')),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderDark),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _server.webUrl,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            color: AppTheme.accentCyan,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.copy_rounded,
                          size: 16,
                          color: AppTheme.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // قائمة اللاعبين مع زر الطرد (Kick)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اللاعبون في الغرفة (${_server.players.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                for (final p in _server.players)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderDark),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 10,
                          color: p.isConnected
                              ? AppTheme.accentEmerald
                              : AppTheme.accentCrimson,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${p.name} ${p.isHost ? "👑 (المضيف)" : ""}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (!p.isHost)
                          IconButton(
                            tooltip: 'طرد اللاعب',
                            icon: const Icon(
                              Icons.person_remove_rounded,
                              color: AppTheme.accentCrimson,
                              size: 20,
                            ),
                            onPressed: () => _server.kickPlayer(p.id),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // إعدادات المضيف فقط
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'إعدادات الجولة (صلاحية المضيف)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: s.categoryId,
                  dropdownColor: AppTheme.cardDark,
                  items: _server.categories
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text('${c.icon} ${c.name} (${c.words.length})'),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    final cat =
                        _server.categories.firstWhere((c) => c.id == val);
                    _server.updateSettings(
                      s.copyWith(categoryId: cat.id, categoryName: cat.name),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('عدد الجولات'),
                    Wrap(
                      spacing: 6,
                      children: [1, 3, 5, 7].map((r) {
                        return ChoiceChip(
                          label: Text('$r'),
                          selected: s.totalRounds == r,
                          selectedColor: AppTheme.accentGold,
                          labelStyle: TextStyle(
                            color: s.totalRounds == r
                                ? AppTheme.bgDark
                                : AppTheme.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                          onSelected: (_) =>
                              _server.updateSettings(s.copyWith(totalRounds: r)),
                        );
                      }).toList(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('عدد نص كارطة'),
                    Wrap(
                      spacing: 6,
                      children: [1, 2].map((sp) {
                        final enabled = sp == 1 || _server.players.length >= 5;
                        return ChoiceChip(
                          label: Text(sp == 1 ? '1' : '2 (5+ لاعبين)'),
                          selected: s.spyCount == sp,
                          selectedColor: AppTheme.accentGold,
                          labelStyle: TextStyle(
                            color: s.spyCount == sp
                                ? AppTheme.bgDark
                                : AppTheme.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                          onSelected: enabled
                              ? (_) => _server
                                  .updateSettings(s.copyWith(spyCount: sp))
                              : null,
                        );
                      }).toList(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('مؤقت النقاش'),
                    Wrap(
                      spacing: 6,
                      children: [120, 180, 300].map((sec) {
                        return ChoiceChip(
                          label: Text('${sec ~/ 60} د'),
                          selected: s.discussionSeconds == sec,
                          selectedColor: AppTheme.accentGold,
                          labelStyle: TextStyle(
                            color: s.discussionSeconds == sec
                                ? AppTheme.bgDark
                                : AppTheme.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                          onSelected: (_) => _server.updateSettings(
                            s.copyWith(discussionSeconds: sec),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        ElevatedButton.icon(
          onPressed: () {
            final err = _server.startRound();
            if (err != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(err)),
              );
            } else {
              SoundService.instance.playTap();
            }
          },
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('بدء الجولة'),
        ),
      ],
    );
  }

  Widget _buildDiscussion() {
    final me = _server.hostPlayer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CountdownTimerWidget(
          remainingSeconds: _server.remainingSeconds,
          label:
              'الجولة ${_server.currentRound} / ${_server.settings.totalRounds} — مرحلة النقاش',
        ),
        const SizedBox(height: 14),
        HoldToRevealRoleCard(
          categoryName: _server.settings.categoryName,
          isSpy: me.isSpy,
          secretWord: me.isSpy ? null : _server.secretWord,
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
                      'ثنائيات الأسئلة المقترحة',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _server.reshuffleQuestionPairs,
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('خلط'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final pair in _server.questionPairs)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDark,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${pair.askerName}  يسأل  ${pair.targetName}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _server.beginVotingPhase,
          icon: const Icon(Icons.how_to_vote_rounded),
          label: const Text('بدء التصويت السري للجميع'),
        ),
      ],
    );
  }

  Widget _buildVoting() {
    final me = _server.hostPlayer;
    final votedCount = _server.players.where((p) => p.votedForId != null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CountdownTimerWidget(
          remainingSeconds: _server.remainingSeconds,
          label: 'التصويت السري ($votedCount / ${_server.players.length} صوتوا)',
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'شكون هو نص كارطة في رايك؟',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  me.votedForId != null
                      ? 'تم تسجيل صوتك! في انتظار البقية...'
                      : 'اختر الشخص المشتبه فيه (التصويت سري للجميع).',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 14),
                for (final p in _server.players.where((x) => x.id != me.id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: me.votedForId == p.id
                              ? AppTheme.accentGold
                              : AppTheme.borderDark,
                          width: me.votedForId == p.id ? 2 : 1.2,
                        ),
                      ),
                      onPressed: me.votedForId != null
                          ? null
                          : () {
                              SoundService.instance.playTap();
                              _server.submitVote(me.id, p.id);
                            },
                      child: Text(
                        '${p.name} ${me.votedForId == p.id ? "✓" : ""}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _server.beginSpyGuessPhase,
          child: const Text('إنهاء التصويت والانتقال لتخمين نص كارطة'),
        ),
      ],
    );
  }

  Widget _buildSpyGuess() {
    final me = _server.hostPlayer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CountdownTimerWidget(
          remainingSeconds: _server.remainingSeconds,
          label: 'الفرصة الأخيرة لـ نص كارطة',
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: me.isSpy
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'أنت هو نص كارطة! خمن الكلمة السرية:',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accentGold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final w in _server.guessOptions)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: OutlinedButton(
                            onPressed: me.guessedWord != null
                                ? null
                                : () {
                                    SoundService.instance.playTap();
                                    _server.submitSpyGuess(me.id, w);
                                  },
                            child: Text(w),
                          ),
                        ),
                    ],
                  )
                : const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'نص كارطة راهو يحاول يخمن الكلمة السرية من القائمة... استناو النتيجة!',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _server.finishRound,
          child: const Text('إظهار النتيجة الآن'),
        ),
      ],
    );
  }

  Widget _buildRoundResult() {
    final res = _server.lastRoundResult!;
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
                const SizedBox(height: 6),
                Text(
                  'نص كارطة: ${res.spyNames.join(" و ")}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  res.summaryMessage,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        LeaderboardWidget(
          players: _server.players,
          roundDeltas: res.scoreDeltas,
          highlightSpyIds: res.spyIds,
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _server.nextRoundOrFinish,
          child: Text(
            _server.currentRound >= _server.settings.totalRounds
                ? 'إعلان الفائز وألقاب السهرة 🏆'
                : 'بدء الجولة التالية',
          ),
        ),
      ],
    );
  }

  Widget _buildFinalSummary() {
    final sorted = List<PlayerModel>.from(_server.players)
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
                Text(
                  'برصيد ${winner.score} نقطة!',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        AwardsListWidget(awards: _server.finalAwards),
        const SizedBox(height: 12),
        LeaderboardWidget(players: _server.players),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: _server.playAgainSameRoom,
          icon: const Icon(Icons.replay_rounded),
          label: const Text('إعادة اللعب بنفس الغرفة ونفس اللاعبين'),
        ),
      ],
    );
  }
}
