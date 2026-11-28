import 'package:flutter/material.dart';
import '../models/player_model.dart';
import '../models/round_result.dart';
import '../theme/app_theme.dart';

class LeaderboardWidget extends StatelessWidget {
  final List<PlayerModel> players;
  final Map<String, int>? roundDeltas;
  final List<String> highlightSpyIds;

  const LeaderboardWidget({
    super.key,
    required this.players,
    this.roundDeltas,
    this.highlightSpyIds = const [],
  });

  @override
  Widget build(BuildContext context) {
    final sorted = List<PlayerModel>.from(players)
      ..sort((a, b) => b.score.compareTo(a.score));

    return Column(
      children: [
        for (int i = 0; i < sorted.length; i++)
          _buildRow(sorted[i], i + 1),
      ],
    );
  }

  Widget _buildRow(PlayerModel player, int rank) {
    final delta = roundDeltas?[player.id];
    final isSpy = highlightSpyIds.contains(player.id);

    Color deltaColor = AppTheme.textSecondary;
    String deltaText = '';
    if (delta != null) {
      if (delta > 0) {
        deltaColor = AppTheme.accentEmerald;
        deltaText = '+$delta';
      } else if (delta < 0) {
        deltaColor = AppTheme.accentCrimson;
        deltaText = '$delta';
      } else {
        deltaText = '0';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: rank == 1
            ? AppTheme.accentGold.withOpacity(0.10)
            : AppTheme.surfaceDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: rank == 1
              ? AppTheme.accentGold.withOpacity(0.45)
              : AppTheme.borderDark,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: rank == 1 ? AppTheme.accentGold : AppTheme.cardDark,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$rank',
              style: TextStyle(
                color: rank == 1 ? AppTheme.bgDark : AppTheme.textPrimary,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    player.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isSpy) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accentCrimson.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'نص كارطة',
                      style: TextStyle(
                        color: AppTheme.accentCrimson,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (delta != null) ...[
            Text(
              '($deltaText)',
              style: TextStyle(
                color: deltaColor,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Text(
            '${player.score} ن',
            style: const TextStyle(
              color: AppTheme.accentGold,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class AwardsListWidget extends StatelessWidget {
  final List<RoundAward> awards;

  const AwardsListWidget({super.key, required this.awards});

  @override
  Widget build(BuildContext context) {
    if (awards.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ألقاب السهرة 🏅',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        for (final award in awards)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.accentGold.withOpacity(0.35),
              ),
            ),
            child: Row(
              children: [
                Text(award.emoji, style: const TextStyle(fontSize: 30)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${award.title} — ${award.playerName}',
                        style: const TextStyle(
                          color: AppTheme.accentGold,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        award.reason,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
