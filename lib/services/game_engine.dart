import 'dart:math';
import '../models/category_model.dart';
import '../models/game_state.dart';
import '../models/player_model.dart';
import '../models/round_result.dart';

class GameEngine {
  static final Random _rng = Random();

  /// اختيار الكلمة السرية، وتعيين نص كارطة (1 أو 2)، وتوليد قائمة التخمين (6 إلى 8 كلمات)
  static ({
    String secretWord,
    List<String> guessOptions,
    List<QuestionPair> questionPairs,
  }) setupRound({
    required List<PlayerModel> players,
    required WordCategory category,
    required int spyCount,
    List<String> recentlyUsedWords = const [],
  }) {
    for (final p in players) {
      p.resetForNewRound();
    }

    // اختيار كلمة سرية مع تجنب تكرار الكلمات الأخيرة إن أمكن
    final availableWords = category.words
        .where((w) => !recentlyUsedWords.contains(w))
        .toList();
    final pool = availableWords.isNotEmpty ? availableWords : category.words;
    final secretWord = pool[_rng.nextInt(pool.length)];

    // تعيين الجواسيس (نص كارطة) بشكل عشوائي
    final effectiveSpyCount =
        (spyCount >= 2 && players.length >= 5) ? 2 : 1;
    final shuffledIndices = List<int>.generate(players.length, (i) => i)
      ..shuffle(_rng);
    for (int i = 0; i < effectiveSpyCount; i++) {
      players[shuffledIndices[i]].isSpy = true;
    }

    // توليد 6 إلى 8 خيارات للتخمين تشمل الكلمة السرية
    final distractors = category.words.where((w) => w != secretWord).toList()
      ..shuffle(_rng);
    final optionCount = min(8, max(6, min(category.words.length, 8)));
    final guessOptions = <String>[
      secretWord,
      ...distractors.take(max(0, optionCount - 1)),
    ]..shuffle(_rng);

    // توليد ثنائيات عشوائية للأسئلة لضمان مشاركة الجميع
    final pairs = generateQuestionPairs(players);

    return (
      secretWord: secretWord,
      guessOptions: guessOptions,
      questionPairs: pairs,
    );
  }

  /// اقتراح ثنائيات عشوائية بحيث يسأل كل لاعب لاعباً آخر مختلفاً عنه
  static List<QuestionPair> generateQuestionPairs(List<PlayerModel> players) {
    if (players.length < 2) return [];
    final shuffled = List<PlayerModel>.from(players)..shuffle(_rng);
    final pairs = <QuestionPair>[];
    for (int i = 0; i < shuffled.length; i++) {
      final asker = shuffled[i];
      final target = shuffled[(i + 1) % shuffled.length];
      pairs.add(QuestionPair(askerName: asker.name, targetName: target.name));
    }
    return pairs;
  }

  /// احتساب نقاط الجولة وفق الحالات الأربع الدقيقة المطلوبة
  static RoundResult evaluateRound({
    required int roundNumber,
    required String secretWord,
    required String categoryName,
    required List<PlayerModel> players,
  }) {
    final spies = players.where((p) => p.isSpy).toList();
    final spyIds = spies.map((p) => p.id).toList();
    final spyNames = spies.map((p) => p.name).toList();

    // حساب الأصوات لكل لاعب
    final Map<String, int> voteCounts = {for (final p in players) p.id: 0};
    for (final p in players) {
      if (p.votedForId != null && voteCounts.containsKey(p.votedForId)) {
        voteCounts[p.votedForId!] = (voteCounts[p.votedForId!] ?? 0) + 1;
      }
    }

    // تحديد اللاعب صاحب أعلى عدد أصوات (بدون تعادل على المركز الأول)
    int maxVotes = 0;
    for (final count in voteCounts.values) {
      if (count > maxVotes) maxVotes = count;
    }
    final topVotedIds = maxVotes > 0
        ? voteCounts.entries
            .where((e) => e.value == maxVotes)
            .map((e) => e.key)
            .toList()
        : <String>[];

    final String? accusedId = topVotedIds.length == 1 ? topVotedIds.first : null;
    final PlayerModel? accusedPlayer = accusedId == null
        ? null
        : players.firstWhere((p) => p.id == accusedId);

    final bool spyCaught = accusedId != null && spyIds.contains(accusedId);
    final bool anySpyGuessedWord =
        spies.any((s) => s.guessedWord == secretWord);

    final Map<String, int> scoreDeltas = {for (final p in players) p.id: 0};

    // تحديث إحصائيات التصويت الصحيح
    for (final p in players) {
      if (!p.isSpy && p.votedForId != null && spyIds.contains(p.votedForId)) {
        p.correctSpyVotes += 1;
      }
    }

    if (spyCaught) {
      if (!anySpyGuessedWord) {
        // الحالة 1: تم كشف نص كارطة بالأغلبية وفشل في تخمين الكلمة
        // اللاعبون العاديون الذين صوتوا عليه: +100 | نص كارطة: 0
        for (final p in players) {
          if (!p.isSpy && p.votedForId == accusedId) {
            scoreDeltas[p.id] = 100;
          }
        }
      } else {
        // الحالة 2: تم كشف نص كارطة بالأغلبية لكنه خمن الكلمة بنجاح
        // نص كارطة: +75 | اللاعبون الذين صوتوا عليه: +50
        for (final spy in spies) {
          if (spy.guessedWord == secretWord) {
            scoreDeltas[spy.id] = 75;
            spy.correctWordGuesses += 1;
          } else {
            scoreDeltas[spy.id] = 0;
          }
        }
        for (final p in players) {
          if (!p.isSpy && p.votedForId == accusedId) {
            scoreDeltas[p.id] = 50;
          }
        }
      }
    } else {
      // لم ينكشف نص كارطة (إما تصويت على بريء أو تعادل)
      for (final spy in spies) {
        spy.spyWins += 1;
        if (spy.guessedWord == secretWord) {
          // الحالة 4: لم ينكشف + خمن الكلمة بشكل صحيح (+200 ضربة قاضية)
          scoreDeltas[spy.id] = 200;
          spy.correctWordGuesses += 1;
        } else {
          // الحالة 3: فشل الجماعة في كشفه (+150 فوز كامل)
          scoreDeltas[spy.id] = 150;
        }
      }

      // عقوبة اللاعب البريء المظلوم (-50 نقطة)
      if (accusedPlayer != null && !accusedPlayer.isSpy) {
        scoreDeltas[accusedPlayer.id] = -50;
        accusedPlayer.timesWronglyAccused += 1;
      }
    }

    // تطبيق النقاط على رصيد كل لاعب
    for (final p in players) {
      p.score += scoreDeltas[p.id] ?? 0;
    }

    // رسالة ملخصة باللهجة الجزائرية
    final String summary;
    if (spyCaught && !anySpyGuessedWord) {
      summary = 'كشفتوه! ${spyNames.join(" و ")} ما قدرش يخمن الكلمة، بصحتكم +100 نقطة!';
    } else if (spyCaught && anySpyGuessedWord) {
      summary = 'كشفتوه بصح جاب الكلمة! ${spyNames.join(" و ")} دا +75 واللي صوتوا عليه +50.';
    } else if (!spyCaught && anySpyGuessedWord) {
      summary = 'ضربة قاضية! ${spyNames.join(" و ")} هرب وزاد خمن الكلمة (+200 نقطة)!';
    } else if (accusedPlayer != null && !accusedPlayer.isSpy) {
      summary = 'ظلمتوا ${accusedPlayer.name} (-50 نقطة)! و${spyNames.join(" و ")} ربح الجولة (+150 نقطة)!';
    } else {
      summary = 'تعادل في التصويت! ${spyNames.join(" و ")} نجا وربح +150 نقطة!';
    }

    return RoundResult(
      roundNumber: roundNumber,
      secretWord: secretWord,
      categoryName: categoryName,
      spyIds: spyIds,
      spyNames: spyNames,
      accusedPlayerId: accusedId,
      accusedPlayerName: accusedPlayer?.name,
      spyCaught: spyCaught,
      spyGuessedWord: anySpyGuessedWord,
      voteCounts: voteCounts,
      scoreDeltas: scoreDeltas,
      summaryMessage: summary,
    );
  }

  /// توليد الألقاب الطريفة في نهاية السهرة بناءً على الإحصائيات التراكمية
  static List<RoundAward> computeEndOfNightAwards(List<PlayerModel> players) {
    if (players.isEmpty) return [];
    final awards = <RoundAward>[];

    // 1. أكبر حلايبي: أكثر من نجا وفاز كـ نص كارطة
    final topSpy = players.reduce((a, b) => a.spyWins >= b.spyWins ? a : b);
    if (topSpy.spyWins > 0) {
      awards.add(RoundAward(
        title: 'أكبر حلايبي',
        emoji: '🦊',
        playerName: topSpy.name,
        reason: 'نجا وفاز كـ نص كارطة ${topSpy.spyWins} مرات بدون ما يتكشف!',
      ));
    }

    // 2. المحقق: أكثر من صوّت بشكل صحيح على الجواسيس
    final topDetective = players
        .reduce((a, b) => a.correctSpyVotes >= b.correctSpyVotes ? a : b);
    if (topDetective.correctSpyVotes > 0) {
      awards.add(RoundAward(
        title: 'المحقق',
        emoji: '🕵️',
        playerName: topDetective.name,
        reason: 'كشف نص كارطة وصوّت صح ${topDetective.correctSpyVotes} مرات!',
      ));
    }

    // 3. الضحية: أكثر لاعب بريء تم التصويت ضده بالخطأ
    final topVictim = players.reduce(
        (a, b) => a.timesWronglyAccused >= b.timesWronglyAccused ? a : b);
    if (topVictim.timesWronglyAccused > 0) {
      awards.add(RoundAward(
        title: 'الضحية',
        emoji: '😢',
        playerName: topVictim.name,
        reason: 'ظلموه وصوتوا ضده وهو بريء ${topVictim.timesWronglyAccused} مرات!',
      ));
    }

    // 4. لقب إضافي: قارئ الأفكار (أكثر من خمن الكلمة السرية وهو نص كارطة)
    final topGuesser = players.reduce(
        (a, b) => a.correctWordGuesses >= b.correctWordGuesses ? a : b);
    if (topGuesser.correctWordGuesses > 0) {
      awards.add(RoundAward(
        title: 'قارئ الأفكار',
        emoji: '🔮',
        playerName: topGuesser.name,
        reason: 'خمن الكلمة السرية بنجاح ${topGuesser.correctWordGuesses} مرات!',
      ));
    }

    return awards;
  }
}
