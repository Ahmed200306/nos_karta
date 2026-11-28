import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../models/game_settings.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'pass_play_game_screen.dart';

class PassPlaySetupScreen extends StatefulWidget {
  const PassPlaySetupScreen({super.key});

  @override
  State<PassPlaySetupScreen> createState() => _PassPlaySetupScreenState();
}

class _PassPlaySetupScreenState extends State<PassPlaySetupScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  List<String> _playerNames = [];
  List<WordCategory> _categories = [];
  String _selectedCategoryId = '';
  int _totalRounds = 3;
  int _spyCount = 1;
  int _discussionMinutes = 3;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final names = await StorageService.instance.getSavedPassPlayPlayers();
    final cats = await StorageService.instance.loadCategories();
    if (!mounted) return;
    setState(() {
      _playerNames = List<String>.from(names);
      _categories = cats;
      _selectedCategoryId = cats.isNotEmpty ? cats.first.id : '';
      _loading = false;
    });
  }

  Future<void> _addPlayer() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    if (_playerNames.contains(name)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('هذا الاسم موجود بالفعل في القائمة.')),
      );
      return;
    }
    SoundService.instance.playTap();
    setState(() {
      _playerNames.add(name);
      _nameCtrl.clear();
    });
    await StorageService.instance.savePassPlayPlayers(_playerNames);
  }

  Future<void> _removePlayer(int index) async {
    SoundService.instance.playTap();
    setState(() {
      _playerNames.removeAt(index);
      if (_playerNames.length < 5 && _spyCount > 1) {
        _spyCount = 1;
      }
    });
    await StorageService.instance.savePassPlayPlayers(_playerNames);
  }

  void _startGame() {
    if (_playerNames.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لازم على الأقل 3 لاعبين باش تبدا اللعبة!')),
      );
      return;
    }
    final category = _categories.firstWhere(
      (c) => c.id == _selectedCategoryId,
      orElse: () => _categories.first,
    );
    if (category.words.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('التصنيف المختار يحتوي على أقل من 6 كلمات.')),
      );
      return;
    }

    SoundService.instance.playTap();
    final settings = GameSettings(
      categoryId: category.id,
      categoryName: category.name,
      totalRounds: _totalRounds,
      spyCount: _playerNames.length >= 5 ? _spyCount : 1,
      discussionSeconds: _discussionMinutes * 60,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PassPlayGameScreen(
          playerNames: List<String>.from(_playerNames),
          category: category,
          settings: settings,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إعداد اللعب بهاتف واحد')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // قائمة اللاعبين المحفوظة محلياً
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'اللاعبون (محفوظون تلقائياً)',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${_playerNames.length} لاعبين',
                                style: const TextStyle(color: AppTheme.accentGold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _nameCtrl,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _addPlayer(),
                                  decoration: const InputDecoration(
                                    hintText: 'اكتب اسم لاعب جديد...',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 84,
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: _addPlayer,
                                  child: const Text('أضف'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (int i = 0; i < _playerNames.length; i++)
                                Chip(
                                  backgroundColor: AppTheme.surfaceDark,
                                  side: const BorderSide(color: AppTheme.borderDark),
                                  label: Text(
                                    _playerNames[i],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  deleteIcon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppTheme.accentCrimson,
                                  ),
                                  onDeleted: () => _removePlayer(i),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // اختيار التصنيف
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'التصنيف',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            value: _selectedCategoryId,
                            dropdownColor: AppTheme.cardDark,
                            items: _categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text('${c.icon} ${c.name} (${c.words.length})'),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedCategoryId = val);
                              }
                            },
                          ),
                          const SizedBox(height: 16),

                          // عدد الجولات
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'عدد الجولات',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Row(
                                children: [1, 3, 5, 7].map((r) {
                                  final selected = _totalRounds == r;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text('$r'),
                                      selected: selected,
                                      selectedColor: AppTheme.accentGold,
                                      labelStyle: TextStyle(
                                        color: selected
                                            ? AppTheme.bgDark
                                            : AppTheme.textPrimary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      onSelected: (_) =>
                                          setState(() => _totalRounds = r),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // عدد نص كارطة
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'عدد "نص كارطة"',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Row(
                                children: [1, 2].map((s) {
                                  final enabled =
                                      s == 1 || _playerNames.length >= 5;
                                  final selected = _spyCount == s;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(s == 1 ? '1 جاسوس' : '2 (5+ لاعبين)'),
                                      selected: selected,
                                      selectedColor: AppTheme.accentGold,
                                      labelStyle: TextStyle(
                                        color: selected
                                            ? AppTheme.bgDark
                                            : AppTheme.textPrimary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      onSelected: enabled
                                          ? (_) => setState(() => _spyCount = s)
                                          : null,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // مدة النقاش
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'مؤقت النقاش (دقائق)',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Row(
                                children: [2, 3, 5].map((m) {
                                  final selected = _discussionMinutes == m;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text('$m د'),
                                      selected: selected,
                                      selectedColor: AppTheme.accentGold,
                                      labelStyle: TextStyle(
                                        color: selected
                                            ? AppTheme.bgDark
                                            : AppTheme.textPrimary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      onSelected: (_) =>
                                          setState(() => _discussionMinutes = m),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  ElevatedButton.icon(
                    onPressed: _startGame,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('بدء السهرة الآن'),
                  ),
                ],
              ),
            ),
    );
  }
}
