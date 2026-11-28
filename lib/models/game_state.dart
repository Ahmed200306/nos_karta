enum GamePhase {
  lobby,
  roleReveal,
  discussion,
  voting,
  spyGuess,
  roundResult,
  finalSummary,
}

class QuestionPair {
  final String askerName;
  final String targetName;

  const QuestionPair({
    required this.askerName,
    required this.targetName,
  });

  Map<String, dynamic> toJson() => {
        'askerName': askerName,
        'targetName': targetName,
      };

  factory QuestionPair.fromJson(Map<String, dynamic> json) {
    return QuestionPair(
      askerName: json['askerName'] as String,
      targetName: json['targetName'] as String,
    );
  }
}
