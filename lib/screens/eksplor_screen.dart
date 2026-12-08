import 'package:flutter/material.dart';
import '../models/recipe_model.dart';
import '../theme/app_theme.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/page_header.dart';

class EksplorScreen extends StatefulWidget {
  final List<Recipe> recipes;
  final ValueChanged<Recipe> onSelectRecipe;
  final ValueChanged<String> onToggleFavorite;
  final ToastCallback? onShowToast;
  final VoidCallback? onLoadMore;
  final bool loadingMore;
  final String? userId;
  final String? userAvatar;
  final VoidCallback? onOpenProfile;

  /// Tarik-untuk-menyegarkan; null berarti gestur tidak memuat ulang apa pun.
  final Future<void> Function()? onRefresh;

  const EksplorScreen({
    super.key,
    required this.recipes,
    required this.onSelectRecipe,
    required this.onToggleFavorite,
    this.onShowToast,
    this.onLoadMore,
    this.loadingMore = false,
    this.userId,
    this.userAvatar,
    this.onOpenProfile,
    this.onRefresh,
  });

  @override
  State<EksplorScreen> createState() => _EksplorScreenState();
}

class _EksplorScreenState extends State<EksplorScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _activeTab = 'populer';
  String? _selectedCategory;

  Map<String, int> get _categoryCounts {
    final counts = <String, int>{};
    for (final recipe in widget.recipes) {
      final category = RecipeCategory.canonical(recipe.category);
      counts.update(category, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final query = _searchController.text.trim().toLowerCase();
    final categories = _categoryCounts;

    final filtered = widget.recipes.where((r) {
      final category = _selectedCategory?.toLowerCase();
      final matchesQuery = query.isEmpty ||
          r.title.toLowerCase().contains(query) ||
          r.author.toLowerCase().contains(query) ||
          r.category.toLowerCase().contains(query) ||
          r.ingredients.any((i) => i.name.toLowerCase().contains(query));

      final matchesCat = category == null ||
          RecipeCategory.canonical(r.category).toLowerCase() == category;

      return matchesQuery && matchesCat;
    }).toList();

    if (_activeTab == 'populer') {
      filtered.sort((a, b) => b.likesCount.compareTo(a.likesCount));
    } else if (_activeTab == 'recook') {
      filtered.sort((a, b) => b.recooksCount.compareTo(a.recooksCount));
    }

    final headers = <Widget>[
      PageHeader(
        title: 'Eksplor',
        userId: widget.userId,
        avatarUrl: widget.userAvatar,
        onAvatarTap: widget.onOpenProfile,
      ),
      const SizedBox(height: 20),

      Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.search, color: colors.secondary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(fontSize: 14, color: colors.onSurface),
                      decoration: InputDecoration(
                        hintText: 'Cari resep, bahan, atau koki...',
                        hintStyle:
                            TextStyle(color: colors.secondary, fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        filled: false,
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      tooltip: 'Hapus pencarian',
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: Icon(Icons.close,
                          color: colors.secondary, size: 18),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Reset pencarian dan kategori',
            onPressed: () {
              setState(() {
                _searchController.clear();
                _selectedCategory = null;
              });
              widget.onShowToast?.call('Filter eksplorasi direset');
            },
            icon: const Icon(Icons.restart_alt, color: Colors.white, size: 20),
            style: IconButton.styleFrom(
              backgroundColor: context.activeChipBg,
              shape: const CircleBorder(),
              padding: const EdgeInsets.all(12),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),

      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            Row(
              children: [
                Icon(Icons.trending_up, color: colors.primary, size: 16),
                const SizedBox(width: 4),
                Text(
                  'KATEGORI:',
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            ...categories.keys.map((tag) {
              final active = _selectedCategory == tag;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  label: Text(tag),
                  onPressed: () {
                    setState(() {
                      _selectedCategory = active ? null : tag;
                    });
                  },
                  backgroundColor:
                      active ? context.activeChipBg : colors.surfaceContainer,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : colors.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide.none,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
              );
            }),
          ],
        ),
      ),
      const SizedBox(height: 24),

      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('Koleksi Spesial',
              style: Theme.of(context).textTheme.headlineSmall),
          TextButton(
            onPressed: () {
              setState(() {
                _searchController.clear();
                _selectedCategory = null;
              });
            },
            child: Text(
              'Lihat Semua',
              style: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),

      SizedBox(
        height: 180,
        child: ListView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          children: [
            _buildCollectionBanner(
              context: context,
              tag: RecipeCategory.asianFood,
              tagColor: AppColors.primaryContainer,
              title: 'Cita Rasa Asia Autentik',
              subtitle:
                  '${categories[RecipeCategory.asianFood] ?? 0} resep tersedia',
              image: MockImages.beefCurryExplore,
              filterValue: RecipeCategory.asianFood,
            ),
            const SizedBox(width: 16),
            _buildCollectionBanner(
              context: context,
              tag: RecipeCategory.western,
              tagColor: AppColors.tertiaryContainer,
              title: 'Kreasi Western Food Otentik',
              subtitle:
                  '${categories[RecipeCategory.western] ?? 0} resep tersedia',
              image: MockImages.westernBanner,
              filterValue: RecipeCategory.western,
            ),
            const SizedBox(width: 16),
            _buildCollectionBanner(
              context: context,
              tag: RecipeCategory.healthyDiet,
              tagColor: const Color(0xFF10B981),
              title: 'Menu Sehat Setiap Hari',
              subtitle:
                  '${categories[RecipeCategory.healthyDiet] ?? 0} resep tersedia',
              image: MockImages.salmonPokeHome,
              filterValue: RecipeCategory.healthyDiet,
            ),
            const SizedBox(width: 16),
            _buildCollectionBanner(
              context: context,
              tag: RecipeCategory.dessert,
              tagColor: AppColors.tertiary,
              title: 'Manis Penutup Sempurna',
              subtitle:
                  '${categories[RecipeCategory.dessert] ?? 0} resep tersedia',
              image: MockImages.matchaPancakeHome,
              filterValue: RecipeCategory.dessert,
            ),
            const SizedBox(width: 16),
            _buildCollectionBanner(
              context: context,
              tag: RecipeCategory.nusantara,
              tagColor: AppColors.primary,
              title: 'Sajian Hangat Meja Keluarga',
              subtitle:
                  '${categories[RecipeCategory.nusantara] ?? 0} resep tersedia',
              image: MockImages.nusantaraBanner,
              filterValue: RecipeCategory.nusantara,
            ),
          ],
        ),
      ),
      const SizedBox(height: 28),

      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('Kategori Resep',
              style: Theme.of(context).textTheme.headlineSmall),
          Text('${categories.length} Kategori',
              style: TextStyle(color: colors.secondary, fontSize: 12)),
        ],
      ),
      const SizedBox(height: 12),

      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: categories.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.95,
        ),
        itemBuilder: (context, index) {
          final cat = categories.keys.elementAt(index);
          final isSelected = _selectedCategory == cat;
          return InkWell(
            onTap: () {
              setState(() {
                _selectedCategory = isSelected ? null : cat;
              });
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected
                    ? context.primaryBadgeBg
                    : colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: isSelected
                    ? Border.all(color: colors.primary, width: 1.5)
                    : null,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.restaurant_menu,
                        color: colors.primary, size: 22),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    cat,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: colors.onSurface),
                  ),
                  Text(
                    '${categories[cat]} resep',
                    style: TextStyle(color: colors.secondary, fontSize: 10),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 28),

      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Katalog Resep',
                    style: Theme.of(context).textTheme.headlineSmall),
                Text(
                  'Resep dari komunitas koki rumahan',
                  style: TextStyle(color: colors.secondary, fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _searchController.clear();
                _selectedCategory = null;
              });
            },
            child: Text(
              'Semua',
              style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (widget.onLoadMore != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Cari dan urutkan resep yang sudah dimuat.',
            style: TextStyle(color: colors.secondary, fontSize: 12),
          ),
        ),

      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildTrendTab(context, 'populer', 'Terpopuler'),
            const SizedBox(width: 8),
            _buildTrendTab(context, 'terbaru', 'Terbaru'),
            const SizedBox(width: 8),
            _buildTrendTab(context, 'recook', 'Paling Di-recook'),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ];

    return RefreshIndicator(
      onRefresh: widget.onRefresh ?? () async {},
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        itemCount: headers.length + filtered.length + 1,
        itemBuilder: (context, index) {
          if (index < headers.length) return headers[index];
          final recipeIndex = index - headers.length;
          if (recipeIndex < filtered.length) {
            return _buildExploreRecipeCard(context, filtered[recipeIndex]);
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: [
                if (filtered.isEmpty) const Text('Tidak ada resep yang cocok.'),
                if (widget.onLoadMore != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: widget.loadingMore ? null : widget.onLoadMore,
                    child: Text(widget.loadingMore
                        ? 'Memuat...'
                        : 'Muat lebih banyak resep'),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCollectionBanner({
    required BuildContext context,
    required String tag,
    required Color tagColor,
    required String title,
    required String subtitle,
    required String image,
    required String filterValue,
  }) {
    return Container(
      width: 320,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.platterSurface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: tagColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tag,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    height: 1.2,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                InkWell(
                  onTap: () {
                    setState(() {
                      _searchController.clear();
                      _selectedCategory =
                          _selectedCategory == filterValue ? null : filterValue;
                    });
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Eksplor',
                          style: TextStyle(
                            color: AppColors.inverseSurface,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.arrow_forward,
                            size: 12, color: AppColors.inverseSurface),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppCachedImage(
            imageUrl: image,
            width: 100,
            height: 100,
            isCircle: true,
          ),
        ],
      ),
    );
  }

  Widget _buildTrendTab(BuildContext context, String id, String label) {
    final active = _activeTab == id;
    final colors = context.colors;
    return InkWell(
      onTap: () => setState(() => _activeTab = id),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: context.motionFast,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? context.activeChipBg : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: AnimatedDefaultTextStyle(
          duration: context.motionFast,
          style: TextStyle(
            color: active ? Colors.white : colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          child: Text(label),
        ),
      ),
    );
  }

  Widget _buildExploreRecipeCard(BuildContext context, Recipe recipe) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.platterSurface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(32),
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: () => widget.onSelectRecipe(recipe),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white12,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                recipe.category,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 11),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.thumb_up,
                                  color: AppColors.primaryFixedDim, size: 13),
                              const SizedBox(width: 4),
                              Text(
                                recipe.likes,
                                style: const TextStyle(
                                  color: AppColors.primaryFixedDim,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: recipe.isFavorite
                          ? 'Hapus dari favorit'
                          : 'Simpan ke favorit',
                      onPressed: () => widget.onToggleFavorite(recipe.id),
                      icon: AnimatedSwitcher(
                        duration: context.motionFast,
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: Icon(
                          recipe.isFavorite
                              ? Icons.favorite
                              : Icons.favorite_border,
                          key: ValueKey(recipe.isFavorite),
                          color: recipe.isFavorite
                              ? const Color(0xFFFF4D6D)
                              : Colors.white70,
                          size: 20,
                        ),
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white12,
                        padding: const EdgeInsets.all(8),
                        minimumSize: const Size(38, 38),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    AppCachedImage(
                      imageUrl: recipe.image,
                      width: 90,
                      height: 90,
                      isCircle: true,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            recipe.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              AppCachedImage(
                                imageUrl: recipe.authorAvatar ?? '',
                                width: 20,
                                height: 20,
                                isCircle: true,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  recipe.author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.schedule,
                                      color: Colors.white60, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    recipe.time,
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 11),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.repeat,
                                      color: AppColors.primaryFixedDim,
                                      size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    recipe.recooks ?? '0 recook',
                                    style: const TextStyle(
                                        color: AppColors.primaryFixedDim,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Tingkat: ${recipe.difficulty}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Lihat Resep',
                          style: TextStyle(
                            color: AppColors.primaryFixedDim,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Icon(Icons.chevron_right,
                            color: AppColors.primaryFixedDim, size: 18),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
