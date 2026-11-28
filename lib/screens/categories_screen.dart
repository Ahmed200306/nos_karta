import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<WordCategory> _categories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cats = await StorageService.instance.loadCategories();
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _loading = false;
    });
  }

  Future<void> _save() async {
    await StorageService.instance.saveCategories(_categories);
  }

  Future<void> _addCategoryDialog() async {
    final nameCtrl = TextEditingController();
    final wordsCtrl = TextEditingController();
    final created = await showDialog<WordCategory>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardDark,
        title: const Text('تصنيف جديد للشلة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  hintText: 'اسم التصنيف (مثلاً: أسرار الشلة)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: wordsCtrl,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'اكتب الكلمات (كل كلمة في سطر أو مفصولة بفاصلة، 6 كلمات على الأقل)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final words = wordsCtrl.text
                  .split(RegExp(r'[\n,،]+'))
                  .map((w) => w.trim())
                  .where((w) => w.isNotEmpty)
                  .toSet()
                  .toList();
              if (name.isEmpty || words.length < 6) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('أدخل اسماً و6 كلمات على الأقل للتصنيف.'),
                  ),
                );
                return;
              }
              Navigator.pop(
                ctx,
                WordCategory(
                  id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                  name: name,
                  icon: '✨',
                  isCustom: true,
                  words: words,
                ),
              );
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    if (created != null) {
      SoundService.instance.playTap();
      setState(() => _categories.add(created));
      await _save();
    }
  }

  Future<void> _openCategoryWords(int index) async {
    final cat = _categories[index];
    final wordCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final currentCat = _categories[index];
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 18,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.72,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${currentCat.icon} ${currentCat.name}',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${currentCat.words.length} كلمة',
                          style: const TextStyle(color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: wordCtrl,
                            decoration: const InputDecoration(
                              hintText: 'أضف كلمة جديدة...',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 88,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () async {
                              final w = wordCtrl.text.trim();
                              if (w.isEmpty || currentCat.words.contains(w)) {
                                return;
                              }
                              SoundService.instance.playTap();
                              wordCtrl.clear();
                              final updated = currentCat.copyWith(
                                words: [w, ...currentCat.words],
                              );
                              _categories[index] = updated;
                              await _save();
                              setModalState(() {});
                              setState(() {});
                            },
                            child: const Text('إضافة'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: ListView.builder(
                        itemCount: currentCat.words.length,
                        itemBuilder: (_, wi) {
                          final word = currentCat.words[wi];
                          return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 6),
                            title: Text(word),
                            trailing: IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppTheme.accentCrimson,
                              ),
                              onPressed: currentCat.words.length <= 6
                                  ? null
                                  : () async {
                                      final newWords =
                                          List<String>.from(currentCat.words)
                                            ..removeAt(wi);
                                      _categories[index] = currentCat.copyWith(
                                        words: newWords,
                                      );
                                      await _save();
                                      setModalState(() {});
                                      setState(() {});
                                    },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('التصنيفات والكلمات'),
        actions: [
          IconButton(
            tooltip: 'استعادة التصنيفات الافتراضية',
            icon: const Icon(Icons.restore_rounded),
            onPressed: () async {
              final restored =
                  await StorageService.instance.resetBuiltInCategories();
              if (!mounted) return;
              setState(() => _categories = restored);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تمت استعادة التصنيفات الافتراضية مع الحفاظ على تصنيفاتك المخصصة.'),
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.accentGold,
        foregroundColor: AppTheme.bgDark,
        onPressed: _addCategoryDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'تصنيف جديد',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              itemCount: _categories.length,
              itemBuilder: (_, i) {
                final cat = _categories[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Text(cat.icon, style: const TextStyle(fontSize: 26)),
                    title: Text(
                      cat.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${cat.words.length} كلمة ${cat.isCustom ? "• مخصص" : "• مدمج"}',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (cat.isCustom)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppTheme.accentCrimson,
                            ),
                            onPressed: () async {
                              setState(() => _categories.removeAt(i));
                              await _save();
                            },
                          ),
                        const Icon(Icons.edit_note_rounded),
                      ],
                    ),
                    onTap: () => _openCategoryWords(i),
                  ),
                );
              },
            ),
    );
  }
}
