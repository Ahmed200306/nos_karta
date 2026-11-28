import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/game_settings.dart';
import '../models/game_state.dart';
import '../models/player_model.dart';
import '../models/round_result.dart';

class LanClientService extends ChangeNotifier {
  WebSocket? _socket;
  Timer? _reconnectTimer;

  String? _hostIp;
  int _hostPort = 8080;
  String _myName = '';
  String _mySessionId = '';
  bool _manualDisconnect = false;

  bool isConnected = false;
  bool isConnecting = false;
  String? errorMessage;
  bool wasKicked = false;

  String roomName = '';
  GamePhase phase = GamePhase.lobby;
  int currentRound = 0;
  GameSettings settings = const GameSettings(categoryId: '', categoryName: '');
  int remainingSeconds = 0;
  List<PlayerModel> players = [];
  List<QuestionPair> questionPairs = [];
  List<String> guessOptions = [];
  RoundResult? roundResult;
  List<RoundAward> finalAwards = [];

  // بياناتي الخاصة فقط
  String myId = '';
  bool amISpy = false;
  String? mySecretWord;
  bool haveIVoted = false;
  String? myVotedForId;
  bool haveIGuessed = false;
  String? myGuessedWord;

  Future<bool> connect({
    required String ip,
    required int port,
    required String playerName,
    required String sessionId,
  }) async {
    _manualDisconnect = false;
    wasKicked = false;
    errorMessage = null;
    _hostIp = ip.trim();
    _hostPort = port;
    _myName = playerName.trim();
    _mySessionId = sessionId;

    return _openSocket();
  }

  Future<bool> _openSocket() async {
    if (_hostIp == null || _hostIp!.isEmpty) return false;
    isConnecting = true;
    notifyListeners();

    try {
      final ws = await WebSocket.connect('ws://$_hostIp:$_hostPort/ws')
          .timeout(const Duration(seconds: 5));
      _socket = ws;
      isConnected = true;
      isConnecting = false;
      errorMessage = null;

      ws.add(jsonEncode({
        'type': 'join',
        'name': _myName,
        'sessionId': _mySessionId,
      }));

      ws.listen(
        _onMessage,
        onDone: _handleDisconnect,
        onError: (_) => _handleDisconnect(),
      );

      notifyListeners();
      return true;
    } catch (e) {
      isConnected = false;
      isConnecting = false;
      errorMessage = 'تعذر الاتصال بالغرفة ($_hostIp:$_hostPort). تأكد أنكم على نفس شبكة Wi-Fi أو Hotspot.';
      notifyListeners();
      return false;
    }
  }

  void _onMessage(dynamic raw) {
    try {
      final msg = jsonDecode(raw as String) as Map<String, dynamic>;
      final type = msg['type'] as String?;

      if (type == 'timer') {
        remainingSeconds = (msg['remainingSeconds'] as int?) ?? remainingSeconds;
        notifyListeners();
        return;
      }

      if (type == 'kicked') {
        wasKicked = true;
        errorMessage = (msg['message'] as String?) ?? 'تم إخراجك من الغرفة.';
        _manualDisconnect = true;
        _socket?.close();
        isConnected = false;
        notifyListeners();
        return;
      }

      if (type == 'error') {
        errorMessage = msg['message'] as String?;
        notifyListeners();
        return;
      }

      if (type == 'state') {
        roomName = (msg['roomName'] as String?) ?? 'غرفة نص كارطة';
        final phaseName = (msg['phase'] as String?) ?? 'lobby';
        phase = GamePhase.values.firstWhere(
          (e) => e.name == phaseName,
          orElse: () => GamePhase.lobby,
        );
        currentRound = (msg['currentRound'] as int?) ?? 0;
        if (msg['settings'] != null) {
          settings = GameSettings.fromJson(msg['settings'] as Map<String, dynamic>);
        }
        remainingSeconds = (msg['remainingSeconds'] as int?) ?? 0;
        players = ((msg['players'] as List?) ?? [])
            .map((e) => PlayerModel.fromPublicJson(e as Map<String, dynamic>))
            .toList();
        questionPairs = ((msg['questionPairs'] as List?) ?? [])
            .map((e) => QuestionPair.fromJson(e as Map<String, dynamic>))
            .toList();
        guessOptions = List<String>.from(msg['guessOptions'] as List? ?? []);
        roundResult = msg['roundResult'] != null
            ? RoundResult.fromJson(msg['roundResult'] as Map<String, dynamic>)
            : null;
        finalAwards = ((msg['finalAwards'] as List?) ?? [])
            .map((e) => RoundAward.fromJson(e as Map<String, dynamic>))
            .toList();

        final me = msg['me'] as Map<String, dynamic>?;
        if (me != null) {
          myId = (me['id'] as String?) ?? '';
          amISpy = (me['isSpy'] as bool?) ?? false;
          mySecretWord = me['secretWord'] as String?;
          haveIVoted = (me['hasVoted'] as bool?) ?? false;
          myVotedForId = me['votedForId'] as String?;
          haveIGuessed = (me['hasGuessed'] as bool?) ?? false;
          myGuessedWord = me['guessedWord'] as String?;
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  void _handleDisconnect() {
    isConnected = false;
    notifyListeners();
    if (!_manualDisconnect && !wasKicked) {
      // محاولة إعادة الاتصال التلقائي كل 3 ثوانٍ مع الحفاظ على نفس الجلسة والنقاط والدور
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(seconds: 3), () {
        if (!_manualDisconnect && !isConnected) {
          _openSocket();
        }
      });
    }
  }

  void sendVote(String targetId) {
    if (!isConnected || _socket == null) return;
    _socket!.add(jsonEncode({
      'type': 'vote',
      'targetId': targetId,
    }));
  }

  void sendSpyGuess(String word) {
    if (!isConnected || _socket == null) return;
    _socket!.add(jsonEncode({
      'type': 'spyGuess',
      'word': word,
    }));
  }

  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
    isConnected = false;
    notifyListeners();
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}
