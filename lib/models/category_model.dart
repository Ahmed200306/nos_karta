class WordCategory {
  final String id;
  final String name;
  final String icon;
  final bool isCustom;
  final List<String> words;

  WordCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.isCustom,
    required this.words,
  });

  WordCategory copyWith({
    String? id,
    String? name,
    String? icon,
    bool? isCustom,
    List<String>? words,
  }) {
    return WordCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      isCustom: isCustom ?? this.isCustom,
      words: words ?? List<String>.from(this.words),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'isCustom': isCustom,
        'words': words,
      };

  factory WordCategory.fromJson(Map<String, dynamic> json) {
    return WordCategory(
      id: json['id'] as String,
      name: json['name'] as String,
      icon: (json['icon'] as String?) ?? '🃏',
      isCustom: (json['isCustom'] as bool?) ?? false,
      words: List<String>.from(json['words'] as List? ?? []),
    );
  }
}
