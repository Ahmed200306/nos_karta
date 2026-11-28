import 'package:flutter/material.dart';
import '../models/game_state.dart';
import '../models/player_model.dart';
import '../services/lan_client_service.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/countdown_timer_widget.dart';
import '../widgets/leaderboard_widget.dart';
import '../widgets/role_card.dart';

class LanClientScreen extends StatefulWidget {
  final String hostIp;
  final int hostPort;
  final String playerName;

  const LanClientScreen({
    super.key,
    required this.hostIp,
    required this.hostPort,
    required this.playerName,
  });

  @override
  State<LanClientScreen> createState() => _LanClientScreenState();
}

class _LanClientScreenState extends State<LanClientScreen> {
  final LanClientService _client = LanClientService();
  int _lastTickPlayed = -1;

  @override
  void initState() {
    super.initState();
    _client.addListener(_onClientChanged);
    _connect();
  }

  Future<void> _connect() async {
    final sid = await StorageService.instance.getOrCreateSessionId();
    await _client.connect(
      ip: widget.hostIp,
      port: widget.hostPort,
      playerName: widget.playerName,
      sessionId: sid,
    );
  }

  void _onClientChanged() {
    if (!mounted) return;
    if (_client.phase == GamePhase.discussion &&
        _client.remainingSeconds <= 10 &&
        _client.remainingSeconds > 0 &&
        _client.remainingSeconds != _lastTickPlayed) {
      _lastTickPlayed = _client.remainingSeconds;
      SoundService.instance.playTick();
    } else if (_client.phase == GamePhase.roundResult && _lastTickPlayed != 0) {
      _lastTickPlayed = 0;
      SoundService.instance.playWin();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _client.removeListener(_onClientChanged);
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_client.roomName.isEmpty ? 'غرفة نص كارطة' : _client.roomName),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: Icon(
                Icons.circle,
                size: 12,
                color: _client.isConnected
                    ? AppTheme.accentEmerald
                    : AppTheme.accentCrimson,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_client.isConnected && !_client.wasKicked)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.accentCrimson.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.accentCrimson.withOpacity(0.5),
                    ),
                  ),
                  child: Text(
                    _client.errorMessage ??
                        'انقطع الاتصال مؤقتاً... جاري إعادة الاتصال تلقائياً بنفس دورك ونقاطك!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.textPrimary),
                  ),
                ),
              if (_client.wasKicked)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.block_rounded,
                          size: 48,
                          color: AppTheme.accentCrimson,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _client.errorMessage ?? 'تم إخراجك من الغرفة.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('العودة'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                _buildPhaseBody(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhaseBody() {
    switch (_client.phase) {
      case GamePhase.lobby:
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'في انتظار المضيف يبدأ الجولة...',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.accentGold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'التصنيف: ${_client.settings.categoryName} • الجولات: ${_client.settings.totalRounds} • نص كارطة: ${_client.settings.spyCount}',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 14),
                for (final p in _client.players)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.circle,
                      size: 10,
                      color: p.isConnected
                          ? AppTheme.accentEmerald
                          : AppTheme.accentCrimson,
                    ),
                    title: Text('${p.name} ${p.isHost ? "👑" : ""}'),
                    trailing: Text(
                      '${p.score} ن',
                      style: const TextStyle(
                        color: AppTheme.accentGold,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

      case GamePhase.discussion:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CountdownTimerWidget(
              remainingSeconds: _client.remainingSeconds,
              label:
                  'الجولة ${_client.currentRound} / ${_client.settings.totalRounds} — مرحلة النقاش',
            ),
            const SizedBox(height: 14),
            HoldToRevealRoleCard(
              categoryName: _client.settings.categoryName,
              isSpy: _client.amISpy,
              secretWord: _client.mySecretWord,
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'ثنائيات الأسئلة المقترحة',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    for (final pair in _client.questionPairs)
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
          ],
        );

      case GamePhase.voting:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CountdownTimerWidget(
              remainingSeconds: _client.remainingSeconds,
              label: 'التصويت السري',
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
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _client.haveIVoted
                          ? 'تم تسجيل صوتك بسرية! في انتظار باقي اللاعبين...'
                          : 'صوّت على المشتبه فيه (حتى لو كنت نص كارطة صوّت للتمويه!).',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    for (final p
                        in _client.players.where((x) => x.id != _client.myId))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: _client.myVotedForId == p.id
                                  ? AppTheme.accentGold
                                  : AppTheme.borderDark,
                              width: _client.myVotedForId == p.id ? 2 : 1.2,
                            ),
                          ),
                          onPressed: _client.haveIVoted
                              ? null
                              : () {
                                  SoundService.instance.playTap();
                                  _client.sendVote(p.id);
                                },
                          child: Text(
                            '${p.name} ${_client.myVotedForId == p.id ? "✓" : ""}',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );

      case GamePhase.spyGuess:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CountdownTimerWidget(
              remainingSeconds: _client.remainingSeconds,
              label: 'الفرصة الأخيرة لـ نص كارطة',
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _client.amISpy
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'فرصتك الأخيرة يا نص كارطة! خمن الكلمة السرية:',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.accentGold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final w in _client.guessOptions)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: OutlinedButton(
                                onPressed: _client.haveIGuessed
                                    ? null
                                    : () {
                                        SoundService.instance.playTap();
                                        _client.sendSpyGuess(w);
                                      },
                                child: Text(w),
                              ),
                            ),
                        ],
                      )
                    : const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'نص كارطة راهو يخمن الكلمة السرية... استناو النتيجة بعد ثوانٍ!',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
              ),
            ),
          ],
        );

      case GamePhase.roundResult:
        final res = _client.roundResult;
        if (res == null) return const SizedBox.shrink();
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
              players: _client.players,
              roundDeltas: res.scoreDeltas,
              highlightSpyIds: res.spyIds,
            ),
          ],
        );

      case GamePhase.finalSummary:
        final sorted = List<PlayerModel>.from(_client.players)
          ..sort((a, b) => b.score.compareTo(a.score));
        final winner = sorted.isNotEmpty ? sorted.first : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (winner != null)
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
            AwardsListWidget(awards: _client.finalAwards),
            const SizedBox(height: 12),
            LeaderboardWidget(players: _client.players),
          ],
        );

      case GamePhase.roleReveal:
        return const SizedBox.shrink();
    }
  }
}
