import 'package:flutter/material.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import 'categories_screen.dart';
import 'lan_menu_screen.dart';
import 'pass_play_setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('نص كارطة 🃏'),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: SoundService.instance.isMuted,
            builder: (_, muted, __) {
              return IconButton(
                tooltip: muted ? 'تشغيل الصوت' : 'كتم الصوت',
                icon: Icon(
                  muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  color: muted ? AppTheme.textSecondary : AppTheme.accentGold,
                ),
                onPressed: () => SoundService.instance.toggleMute(),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // بطاقة الترحيب
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.cardDark,
                      AppTheme.accentGold.withOpacity(0.12),
                    ],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppTheme.accentGold.withOpacity(0.35),
                  ),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مرحباً بيكم في سهرة نص كارطة!',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.accentGold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'كشفوا شكون راهو برا السالفة بيناتكم — بلا إنترنت وبلا سيرفر خارجي، بهاتف واحد ولا بشبكة محلية حتى مع صحاب الـ iPhone!',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.textSecondary,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              _ModeCard(
                icon: Icons.phone_android_rounded,
                iconColor: AppTheme.accentGold,
                title: 'اللعب بهاتف واحد (Pass & Play)',
                subtitle:
                    'مرّر هاتف واحد بين اللاعبين مع حفظ الأسماء وتصميم بطاقات متطابق 100% باش ما ينكشف حد.',
                onTap: () {
                  SoundService.instance.playTap();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PassPlaySetupScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              _ModeCard(
                icon: Icons.wifi_tethering_rounded,
                iconColor: AppTheme.accentEmerald,
                title: 'اللعب الجماعي المحلي (LAN / Hotspot)',
                subtitle:
                    'كل واحد بهاتفو بلا إنترنت! اكتشاف تلقائي للأندرويد + رابط و QR Code لصحاب iPhone عبر Safari.',
                onTap: () {
                  SoundService.instance.playTap();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LanMenuScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              _ModeCard(
                icon: Icons.category_rounded,
                iconColor: AppTheme.accentCyan,
                title: 'التصنيفات والكلمات المخصصة',
                subtitle:
                    'أضف تصنيفات الشلة (مثل: أسرار الشلة، مواقف صرات لينا) وعدّل الكلمات المحلية في جهازك.',
                onTap: () {
                  SoundService.instance.playTap();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CategoriesScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              // ملخص سريع لقوانين النقاط
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'قوانين النقاط السريعة ⚡',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        '• كشفتوا نص كارطة وفشل في التخمين: +100 للّي صوتوا عليه، و 0 لنص كارطة.\n'
                        '• كشفتوه بصح خمن الكلمة: +75 لنص كارطة، و +50 للّي صوتوا عليه.\n'
                        '• هرب وصوتوا على بريء: +150 لنص كارطة، و -50 عقوبة للبريء المظلوم.\n'
                        '• هرب وزاد خمن الكلمة (ضربة قاضية): +200 لنص كارطة!',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13.5,
                          height: 1.65,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ModeCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.cardDark,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.borderDark),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_left_rounded,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
