import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/category_model.dart';
import '../models/game_settings.dart';
import '../models/game_state.dart';
import '../models/player_model.dart';
import '../models/round_result.dart';
import 'game_engine.dart';
import 'lan_discovery_service.dart';

class LanHostServer extends ChangeNotifier {
  static const int defaultPort = 8080;

  HttpServer? _httpServer;
  final LanDiscoveryService _discovery = LanDiscoveryService();
  final Map<String, WebSocket> _socketsByPlayerId = {};

  String _webClientHtml = '';
  String localIp = '192.168.43.1';
  int port = defaultPort;
  bool isRunning = false;

  String roomName = 'غرفة نص كارطة';
  late PlayerModel hostPlayer;
  final List<PlayerModel> players = [];
  List<WordCategory> categories = [];
  late GameSettings settings;

  GamePhase phase = GamePhase.lobby;
  int currentRound = 0;
  String secretWord = '';
  List<String> guessOptions = [];
  List<QuestionPair> questionPairs = [];
  List<String> recentlyUsedWords = [];
  RoundResult? lastRoundResult;
  List<RoundAward> finalAwards = [];

  int remainingSeconds = 0;
  Timer? _phaseTimer;

  String get webUrl => 'http://$localIp:$port';

  Future<void> start({
    required String hostName,
    required String hostSessionId,
    required List<WordCategory> availableCategories,
  }) async {
    await stop();
    categories = availableCategories;
    final firstCat = categories.first;
    settings = GameSettings(
      categoryId: firstCat.id,
      categoryName: firstCat.name,
      totalRounds: 3,
      spyCount: 1,
      discussionSeconds: 180,
    );

    roomName = 'قعدة $hostName';
    hostPlayer = PlayerModel(
      id: 'host',
      sessionId: hostSessionId,
      name: hostName.trim().isEmpty ? 'المضيف' : hostName.trim(),
      isHost: true,
      isConnected: true,
    );
    players
      ..clear()
      ..add(hostPlayer);

    _webClientHtml = await rootBundle.loadString('assets/web/index.html');
    localIp = await LanDiscoveryService.getLocalIpAddress();

    _httpServer = await HttpServer.bind(
      InternetAddress.anyIPv4,
      defaultPort,
      shared: true,
    );
    port = _httpServer!.port;
    isRunning = true;

    _httpServer!.listen(_handleHttpRequest);

    await _discovery.startBroadcasting(
      payloadBuilder: () => jsonEncode({
        'app': 'nos_karta',
        'roomName': roomName,
        'hostName': hostPlayer.name,
        'ip': localIp,
        'port': port,
        'playerCount': players.length,
        'phase': phase.name,
      }),
    );

    notifyListeners();
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final path = request.uri.path;
    if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      try {
        final ws = await WebSocketTransformer.upgrade(request);
        _handleWebSocket(ws);
      } catch (_) {}
      return;
    }

    // تقديم نسخة الويب المدمجة المتطابقة لهواتف iPhone والمتصفحات بدون إنترنت
    if (path == '/' || path == '/index.html') {
      request.response.headers.contentType =
          ContentType('text', 'html', charset: 'utf-8');
      request.response.write(_webClientHtml);
      await request.response.close();
      return;
    }

    if (path == '/health') {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'ok': true, 'room': roomName}));
      await request.response.close();
      return;
    }

    request.response.statusCode = HttpStatus.notFound;
    request.response.write('Not Found');
    await request.response.close();
  }

  void _handleWebSocket(WebSocket ws) {
    String? boundPlayerId;

    ws.listen(
      (raw) {
        try {
          final msg = jsonDecode(raw as String) as Map<String, dynamic>;
          final type = msg['type'] as String?;

          if (type == 'join') {
            final name = ((msg['name'] as String?) ?? '').trim();
            final sessionId = ((msg['sessionId'] as String?) ?? '').trim();
            if (name.isEmpty) {
              ws.add(jsonEncode({'type': 'error', 'message': 'اكتب اسمك أولاً'}));
              return;
            }
            boundPlayerId = _registerOrReconnectPlayer(
              name: name,
              sessionId: sessionId.isEmpty
                  ? 'web_${DateTime.now().millisecondsSinceEpoch}'
                  : sessionId,
              ws: ws,
            );
            _broadcastState();
          } else if (type == 'vote' && boundPlayerId != null) {
            final targetId = msg['targetId'] as String?;
            if (targetId != null) {
              submitVote(boundPlayerId!, targetId);
            }
          } else if (type == 'spyGuess' && boundPlayerId != null) {
            final word = msg['word'] as String?;
            if (word != null) {
              submitSpyGuess(boundPlayerId!, word);
            }
          }
        } catch (_) {}
      },
      onDone: () {
        if (boundPlayerId != null) {
          _markDisconnected(boundPlayerId!, ws);
        }
      },
      onError: (_) {
        if (boundPlayerId != null) {
          _markDisconnected(boundPlayerId!, ws);
        }
      },
    );
  }

  /// تسجيل لاعب جديد أو إعادة وصل لاعب منقطع بنفس نقاطه ودوره وجلسته
  String _registerOrReconnectPlayer({
    required String name,
    required String sessionId,
    required WebSocket ws,
  }) {
    // 1. البحث بمعرّف الجلسة أولاً (إعادة اتصال مضمونة حتى في منتصف الجولة)
    PlayerModel? existing;
    for (final p in players) {
      if (!p.isHost && p.sessionId == sessionId) {
        existing = p;
        break;
      }
    }
    // 2. البحث بنفس الاسم إذا كان اللاعب منقطعاً حالياً
    existing ??= players.cast<PlayerModel?>().firstWhere(
          (p) =>
              p != null &&
              !p.isHost &&
              !p.isConnected &&
              p.name.toLowerCase() == name.toLowerCase(),
          orElse: () => null,
        );

    if (existing != null) {
      existing.isConnected = true;
      if (name.isNotEmpty) existing.name = name;
      final oldWs = _socketsByPlayerId[existing.id];
      if (oldWs != null && oldWs != ws) {
        try {
          oldWs.close();
        } catch (_) {}
      }
      _socketsByPlayerId[existing.id] = ws;
      return existing.id;
    }

    // 3. منع التكرار في الأسماء بإضافة رقم عند الحاجة
    String uniqueName = name;
    int suffix = 2;
    while (players.any((p) => p.name == uniqueName)) {
      uniqueName = '$name $suffix';
      suffix++;
    }

    final newId = 'p_${DateTime.now().millisecondsSinceEpoch}_${players.length}';
    final player = PlayerModel(
      id: newId,
      sessionId: sessionId,
      name: uniqueName,
      isHost: false,
      isConnected: true,
    );
    players.add(player);
    _socketsByPlayerId[newId] = ws;
    return newId;
  }

  void _markDisconnected(String playerId, WebSocket ws) {
    if (_socketsByPlayerId[playerId] != ws) return;
    _socketsByPlayerId.remove(playerId);
    for (final p in players) {
      if (p.id == playerId) {
        p.isConnected = false;
        break;
      }
    }
    _broadcastState();
  }

  /// طرد لاعب من الغرفة (صلاحية المضيف فقط)
  void kickPlayer(String playerId) {
    if (playerId == hostPlayer.id) return;
    final ws = _socketsByPlayerId.remove(playerId);
    if (ws != null) {
      try {
        ws.add(jsonEncode({
          'type': 'kicked',
          'message': 'تم إخراجك من الغرفة من طرف المضيف.',
        }));
        ws.close();
      } catch (_) {}
    }
    players.removeWhere((p) => p.id == playerId);
    _broadcastState();
  }

  void updateSettings(GameSettings newSettings) {
    settings = newSettings;
    _broadcastState();
  }

  String? startRound() {
    if (players.length < 3) {
      return 'لازم على الأقل 3 لاعبين باش تبدا الجولة!';
    }
    final category = categories.firstWhere(
      (c) => c.id == settings.categoryId,
      orElse: () => categories.first,
    );
    if (category.words.length < 6) {
      return 'هذا التصنيف فيه أقل من 6 كلمات، أضف كلمات أكثر أولاً.';
    }

    currentRound += 1;
    final setup = GameEngine.setupRound(
      players: players,
      category: category,
      spyCount: settings.spyCount,
      recentlyUsedWords: recentlyUsedWords,
    );
    secretWord = setup.secretWord;
    guessOptions = setup.guessOptions;
    questionPairs = setup.questionPairs;
    recentlyUsedWords.add(secretWord);
    if (recentlyUsedWords.length > 20) recentlyUsedWords.removeAt(0);

    lastRoundResult = null;
    phase = GamePhase.discussion;
    _startTimer(settings.discussionSeconds, onFinished: () {
      if (phase == GamePhase.discussion) {
        beginVotingPhase();
      }
    });

    _broadcastState();
    return null;
  }

  void reshuffleQuestionPairs() {
    questionPairs = GameEngine.generateQuestionPairs(players);
    _broadcastState();
  }

  void beginVotingPhase() {
    phase = GamePhase.voting;
    _startTimer(60, onFinished: () {
      if (phase == GamePhase.voting) {
        beginSpyGuessPhase();
      }
    });
    _broadcastState();
  }

  void submitVote(String voterId, String targetId) {
    if (phase != GamePhase.voting) return;
    final voter = players.cast<PlayerModel?>().firstWhere(
          (p) => p?.id == voterId,
          orElse: () => null,
        );
    if (voter == null || voter.votedForId != null) return;
    if (!players.any((p) => p.id == targetId)) return;

    voter.votedForId = targetId;

    // إذا صوت جميع اللاعبين المتصلين ننتقل مباشرة لمرحلة تخمين نص كارطة
    final activePlayers = players.where((p) => p.isConnected).toList();
    final allVoted = activePlayers.every((p) => p.votedForId != null);
    if (allVoted) {
      beginSpyGuessPhase();
    } else {
      _broadcastState();
    }
  }

  void beginSpyGuessPhase() {
    phase = GamePhase.spyGuess;
    _startTimer(45, onFinished: () {
      if (phase == GamePhase.spyGuess) {
        finishRound();
      }
    });
    _broadcastState();
  }

  void submitSpyGuess(String spyId, String word) {
    if (phase != GamePhase.spyGuess) return;
    final spy = players.cast<PlayerModel?>().firstWhere(
          (p) => p?.id == spyId && p!.isSpy,
          orElse: () => null,
        );
    if (spy == null || spy.guessedWord != null) return;

    spy.guessedWord = word;

    final activeSpies =
        players.where((p) => p.isSpy && p.isConnected).toList();
    final allGuessed = activeSpies.every((s) => s.guessedWord != null);
    if (allGuessed) {
      finishRound();
    } else {
      _broadcastState();
    }
  }

  void finishRound() {
    _stopTimer();
    lastRoundResult = GameEngine.evaluateRound(
      roundNumber: currentRound,
      secretWord: secretWord,
      categoryName: settings.categoryName,
      players: players,
    );
    phase = GamePhase.roundResult;
    _broadcastState();
  }

  void nextRoundOrFinish() {
    if (currentRound >= settings.totalRounds) {
      finalAwards = GameEngine.computeEndOfNightAwards(players);
      phase = GamePhase.finalSummary;
      _broadcastState();
    } else {
      startRound();
    }
  }

  /// إعادة اللعب بنفس الغرفة ونفس اللاعبين بضغطة زر دون إعادة اتصال
  void playAgainSameRoom() {
    _stopTimer();
    currentRound = 0;
    secretWord = '';
    guessOptions = [];
    questionPairs = [];
    lastRoundResult = null;
    finalAwards = [];
    for (final p in players) {
      p.resetAllStats();
    }
    phase = GamePhase.lobby;
    _broadcastState();
  }

  void _startTimer(int seconds, {required VoidCallback onFinished}) {
    _stopTimer();
    remainingSeconds = seconds;
    _phaseTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (remainingSeconds <= 1) {
        remainingSeconds = 0;
        _stopTimer();
        onFinished();
      } else {
        remainingSeconds -= 1;
        _broadcastTimerTick();
      }
    });
  }

  void _stopTimer() {
    _phaseTimer?.cancel();
    _phaseTimer = null;
  }

  void _broadcastTimerTick() {
    final msg = jsonEncode({
      'type': 'timer',
      'remainingSeconds': remainingSeconds,
    });
    for (final ws in _socketsByPlayerId.values) {
      try {
        ws.add(msg);
      } catch (_) {}
    }
    notifyListeners();
  }

  Map<String, dynamic> buildStatePayloadFor(PlayerModel recipient) {
    final revealRoles =
        phase == GamePhase.roundResult || phase == GamePhase.finalSummary;
    return {
      'type': 'state',
      'roomName': roomName,
      'phase': phase.name,
      'currentRound': currentRound,
      'settings': settings.toJson(),
      'remainingSeconds': remainingSeconds,
      'players': players.map((p) => p.toPublicJson(revealRoles: revealRoles)).toList(),
      'questionPairs': questionPairs.map((q) => q.toJson()).toList(),
      'guessOptions': (phase == GamePhase.spyGuess && recipient.isSpy) || revealRoles
          ? guessOptions
          : <String>[],
      'roundResult': lastRoundResult?.toJson(),
      'finalAwards': finalAwards.map((a) => a.toJson()).toList(),
      'me': {
        'id': recipient.id,
        'name': recipient.name,
        'isHost': recipient.isHost,
        'isSpy': recipient.isSpy,
        'secretWord': recipient.isSpy ? null : secretWord,
        'hasVoted': recipient.votedForId != null,
        'votedForId': recipient.votedForId,
        'hasGuessed': recipient.guessedWord != null,
        'guessedWord': recipient.guessedWord,
      },
    };
  }

  void _broadcastState() {
    for (final p in players) {
      if (p.isHost) continue;
      final ws = _socketsByPlayerId[p.id];
      if (ws == null) continue;
      try {
        ws.add(jsonEncode(buildStatePayloadFor(p)));
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> stop() async {
    _stopTimer();
    _discovery.stopBroadcasting();
    for (final ws in _socketsByPlayerId.values) {
      try {
        await ws.close();
      } catch (_) {}
    }
    _socketsByPlayerId.clear();
    await _httpServer?.close(force: true);
    _httpServer = null;
    isRunning = false;
  }

  @override
  void dispose() {
    stop();
    _discovery.dispose();
    super.dispose();
  }
}
