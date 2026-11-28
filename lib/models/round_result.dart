class RoundAward {
  final String title;
  final String emoji;
  final String playerName;
  final String reason;

  const RoundAward({
    required this.title,
    required this.emoji,
    required this.playerName,
    required this.reason,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'emoji': emoji,
        'playerName': playerName,
        'reason': reason,
      };

  factory RoundAward.fromJson(Map<String, dynamic> json) {
    return RoundAward(
      title: json['title'] as String,
      emoji: json['emoji'] as String,
      playerName: json['playerName'] as String,
      reason: json['reason'] as String,
    );
  }
}

class RoundResult {
  final int roundNumber;
  final String secretWord;
  final String categoryName;
  final List<String> spyIds;
  final List<String> spyNames;
  final String? accusedPlayerId;
  final String? accusedPlayerName;
  final bool spyCaught;
  final bool spyGuessedWord;
  final Map<String, int> voteCounts; // playerId -> votes
  final Map<String, int> scoreDeltas; // playerId -> delta (+/-)
  final String summaryMessage;

  const RoundResult({
    required this.roundNumber,
    required this.secretWord,
    required this.categoryName,
    required this.spyIds,
    required this.spyNames,
    required this.accusedPlayerId,
    required this.accusedPlayerName,
    required this.spyCaught,
    required this.spyGuessedWord,
    required this.voteCounts,
    required this.scoreDeltas,
    required this.summaryMessage,
  });

  Map<String, dynamic> toJson() => {
        'roundNumber': roundNumber,
        'secretWord': secretWord,
        'categoryName': categoryName,
        'spyIds': spyIds,
        'spyNames': spyNames,
        'accusedPlayerId': accusedPlayerId,
        'accusedPlayerName': accusedPlayerName,
        'spyCaught': spyCaught,
        'spyGuessedWord': spyGuessedWord,
        'voteCounts': voteCounts,
        'scoreDeltas': scoreDeltas,
        'summaryMessage': summaryMessage,
      };

  factory RoundResult.fromJson(Map<String, dynamic> json) {
    return RoundResult(
      roundNumber: (json['roundNumber'] as int?) ?? 1,
      secretWord: (json['secretWord'] as String?) ?? '',
      categoryName: (json['categoryName'] as String?) ?? '',
      spyIds: List<String>.from(json['spyIds'] as List? ?? []),
      spyNames: List<String>.from(json['spyNames'] as List? ?? []),
      accusedPlayerId: json['accusedPlayerId'] as String?,
      accusedPlayerName: json['accusedPlayerName'] as String?,
      spyCaught: (json['spyCaught'] as bool?) ?? false,
      spyGuessedWord: (json['spyGuessedWord'] as bool?) ?? false,
      voteCounts: Map<String, int>.from(json['voteCounts'] as Map? ?? {}),
      scoreDeltas: Map<String, int>.from(json['scoreDeltas'] as Map? ?? {}),
      summaryMessage: (json['summaryMessage'] as String?) ?? '',
    );
  }
}
