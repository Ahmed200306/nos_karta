class PlayerModel {
  final String id;
  final String sessionId;
  String name;
  bool isHost;
  bool isConnected;
  bool isSpy;
  int score;
  int spyWins;
  int correctSpyVotes;
  int timesWronglyAccused;
  int correctWordGuesses;
  String? votedForId;
  String? guessedWord;

  PlayerModel({
    required this.id,
    required this.sessionId,
    required this.name,
    this.isHost = false,
    this.isConnected = true,
    this.isSpy = false,
    this.score = 0,
    this.spyWins = 0,
    this.correctSpyVotes = 0,
    this.timesWronglyAccused = 0,
    this.correctWordGuesses = 0,
    this.votedForId,
    this.guessedWord,
  });

  void resetForNewRound() {
    isSpy = false;
    votedForId = null;
    guessedWord = null;
  }

  void resetAllStats() {
    score = 0;
    spyWins = 0;
    correctSpyVotes = 0;
    timesWronglyAccused = 0;
    correctWordGuesses = 0;
    resetForNewRound();
  }

  Map<String, dynamic> toPublicJson({bool revealRoles = false}) => {
        'id': id,
        'name': name,
        'isHost': isHost,
        'isConnected': isConnected,
        'score': score,
        'hasVoted': votedForId != null,
        'hasGuessed': guessedWord != null,
        if (revealRoles) 'isSpy': isSpy,
        if (revealRoles) 'votedForId': votedForId,
        if (revealRoles) 'guessedWord': guessedWord,
        'spyWins': spyWins,
        'correctSpyVotes': correctSpyVotes,
        'timesWronglyAccused': timesWronglyAccused,
        'correctWordGuesses': correctWordGuesses,
      };

  factory PlayerModel.fromPublicJson(Map<String, dynamic> json) {
    return PlayerModel(
      id: json['id'] as String,
      sessionId: (json['sessionId'] as String?) ?? (json['id'] as String),
      name: json['name'] as String,
      isHost: (json['isHost'] as bool?) ?? false,
      isConnected: (json['isConnected'] as bool?) ?? true,
      isSpy: (json['isSpy'] as bool?) ?? false,
      score: (json['score'] as int?) ?? 0,
      spyWins: (json['spyWins'] as int?) ?? 0,
      correctSpyVotes: (json['correctSpyVotes'] as int?) ?? 0,
      timesWronglyAccused: (json['timesWronglyAccused'] as int?) ?? 0,
      correctWordGuesses: (json['correctWordGuesses'] as int?) ?? 0,
      votedForId: json['votedForId'] as String?,
      guessedWord: json['guessedWord'] as String?,
    );
  }
}
