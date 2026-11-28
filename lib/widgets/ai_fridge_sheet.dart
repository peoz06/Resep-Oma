import 'package:flutter/material.dart';
import '../models/recipe_model.dart';
import '../theme/app_theme.dart';
import 'app_cached_image.dart';

class AiFridgeSheet extends StatefulWidget {
  final List<Recipe> recipes;
  final ValueChanged<Recipe> onSelectRecipe;

  const AiFridgeSheet({
    super.key,
    required this.recipes,
    required this.onSelectRecipe,
  });

  static void show(
    BuildContext context, {
    required List<Recipe> recipes,
    required ValueChanged<Recipe> onSelectRecipe,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AiFridgeSheet(
        recipes: recipes,
        onSelectRecipe: onSelectRecipe,
      ),
    );
  }

  @override
  State<AiFridgeSheet> createState() => _AiFridgeSheetState();
}

class _AiFridgeSheetState extends State<AiFridgeSheet> {
  final List<String> _pantryItems = [
    'Telur',
    'Nasi',
    'Ayam',
    'Salmon',
    'Pasta',
    'Keju',
    'Daging Sapi',
    'Matcha',
    'Udang',
    'Santan',
  ];

  final Set<String> _selected = {'Telur', 'Nasi', 'Ayam'};

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final results = widget.recipes.where((r) {
      final titleLower = r.title.toLowerCase();
      final ingMatch = r.ingredients.any(
        (ing) => _selected
            .any((s) => ing.name.toLowerCase().contains(s.toLowerCase())),
      );
      final titleMatch =
          _selected.any((s) => titleLower.contains(s.toLowerCase()));
      return ingMatch || titleMatch;
    }).take(3).toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.kitchen_outlined,
                              color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cari Resep dari Bahan',
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              Text(
                                'Pilih bahan yang tersedia di dapurmu',
                                style: TextStyle(
                                    color: colors.secondary, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: colors.secondary),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Pantry item pills
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _pantryItems.map((item) {
                  final active = _selected.contains(item);
                  return ChoiceChip(
                    label: Text(item),
                    selected: active,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selected.add(item);
                        } else {
                          _selected.remove(item);
                        }
                      });
                    },
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    backgroundColor: colors.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide.none,
                    ),
                    showCheckmark: false,
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Matching Recipes
              Text(
                'REKOMENDASI RESEP COCOK (${results.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: colors.secondary,
                ),
              ),
              const SizedBox(height: 12),

              if (results.isEmpty)
                const Text('Tidak ada resep yang cocok dengan bahan pilihan.'),
              ...results.map((r) {
                return InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    widget.onSelectRecipe(r);
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.platterSurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        AppCachedImage(
                          imageUrl: r.image,
                          width: 48,
                          height: 48,
                          isCircle: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${r.time} • ${r.difficulty}',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Masak',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
