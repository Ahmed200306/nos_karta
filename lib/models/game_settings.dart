class GameSettings {
  final String categoryId;
  final String categoryName;
  final int totalRounds;
  final int spyCount; // 1 أو 2
  final int discussionSeconds; // افتراضياً 180 ثانية (3 دقائق)

  const GameSettings({
    required this.categoryId,
    required this.categoryName,
    this.totalRounds = 3,
    this.spyCount = 1,
    this.discussionSeconds = 180,
  });

  GameSettings copyWith({
    String? categoryId,
    String? categoryName,
    int? totalRounds,
    int? spyCount,
    int? discussionSeconds,
  }) {
    return GameSettings(
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      totalRounds: totalRounds ?? this.totalRounds,
      spyCount: spyCount ?? this.spyCount,
      discussionSeconds: discussionSeconds ?? this.discussionSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
        'categoryId': categoryId,
        'categoryName': categoryName,
        'totalRounds': totalRounds,
        'spyCount': spyCount,
        'discussionSeconds': discussionSeconds,
      };

  factory GameSettings.fromJson(Map<String, dynamic> json) {
    return GameSettings(
      categoryId: (json['categoryId'] as String?) ?? '',
      categoryName: (json['categoryName'] as String?) ?? '',
      totalRounds: (json['totalRounds'] as int?) ?? 3,
      spyCount: (json['spyCount'] as int?) ?? 1,
      discussionSeconds: (json['discussionSeconds'] as int?) ?? 180,
    );
  }
}
