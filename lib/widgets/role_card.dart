import 'package:flutter/material.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';

/// بطاقة الدور الآمنة:
/// متطابقة 100% في الألوان، الحدود، الخطوط، الأبعاد، وترتيب العناصر
/// بين اللاعب العادي و"نص كارطة" لمنع كشف الدور من انعكاس الشاشة أو حركة اليد.
class IdenticalRoleCard extends StatelessWidget {
  final String categoryName;
  final bool isSpy;
  final String? secretWord;

  const IdenticalRoleCard({
    super.key,
    required this.categoryName,
    required this.isSpy,
    required this.secretWord,
  });

  @override
  Widget build(BuildContext context) {
    final String mainLine = isSpy ? 'أنت هو نص كارطة!' : (secretWord ?? '');
    final String subLine = isSpy
        ? 'حاول تفهم السالفة وما تنكشفش'
        : 'هذي هي الكلمة السرية، حذاري تكشفها!';

    return Container(
      width: double.infinity,
      height: 215,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderDark, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.accentGold.withOpacity(0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.accentGold.withOpacity(0.35)),
            ),
            child: Text(
              'التصنيف: $categoryName',
              style: const TextStyle(
                color: AppTheme.accentGold,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            mainLine,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            subLine,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة خصوصية لوضع LAN: تُخفي الدور وتُظهره فقط أثناء الضغط المستمر على زر العين
class HoldToRevealRoleCard extends StatefulWidget {
  final String categoryName;
  final bool isSpy;
  final String? secretWord;

  const HoldToRevealRoleCard({
    super.key,
    required this.categoryName,
    required this.isSpy,
    required this.secretWord,
  });

  @override
  State<HoldToRevealRoleCard> createState() => _HoldToRevealRoleCardState();
}

class _HoldToRevealRoleCardState extends State<HoldToRevealRoleCard> {
  bool _isHolding = false;

  void _setHolding(bool value) {
    if (_isHolding == value) return;
    setState(() => _isHolding = value);
    if (value) {
      SoundService.instance.playReveal();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _isHolding
            ? IdenticalRoleCard(
                categoryName: widget.categoryName,
                isSpy: widget.isSpy,
                secretWord: widget.secretWord,
              )
            : Container(
                width: double.infinity,
                height: 215,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDark,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.borderDark, width: 1.5),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGold.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppTheme.accentGold.withOpacity(0.35),
                        ),
                      ),
                      child: Text(
                        'التصنيف: ${widget.categoryName}',
                        style: const TextStyle(
                          color: AppTheme.accentGold,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Icon(
                      Icons.visibility_off_rounded,
                      size: 38,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'البطاقة مخفية لحماية خصوصيتك',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
        const SizedBox(height: 12),
        Listener(
          onPointerDown: (_) => _setHolding(true),
          onPointerUp: (_) => _setHolding(false),
          onPointerCancel: (_) => _setHolding(false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: _isHolding
                  ? AppTheme.accentGold.withOpacity(0.22)
                  : const Color(0xFF232C3D),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.accentGold,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _isHolding
                      ? Icons.visibility_rounded
                      : Icons.remove_red_eye_outlined,
                  color: AppTheme.accentGold,
                ),
                const SizedBox(width: 10),
                Text(
                  _isHolding
                      ? 'اترك الزر لإخفاء البطاقة'
                      : 'اضغط مطولاً لإظهار دورك',
                  style: const TextStyle(
                    color: AppTheme.accentGold,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
