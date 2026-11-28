import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class CountdownTimerWidget extends StatelessWidget {
  final int remainingSeconds;
  final String? label;

  const CountdownTimerWidget({
    super.key,
    required this.remainingSeconds,
    this.label,
  });

  String _format(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isUrgent = remainingSeconds <= 10 && remainingSeconds > 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUrgent ? AppTheme.accentCrimson : AppTheme.borderDark,
          width: isUrgent ? 1.8 : 1,
        ),
      ),
      child: Column(
        children: [
          if (label != null) ...[
            Text(
              label!,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            _format(remainingSeconds),
            style: TextStyle(
              color: isUrgent ? AppTheme.accentCrimson : AppTheme.accentGold,
              fontSize: 36,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}
