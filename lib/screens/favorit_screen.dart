import 'package:flutter/material.dart';
import '../models/recipe_model.dart';
import '../theme/app_theme.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/page_header.dart';

class FavoritScreen extends StatefulWidget {
  final List<Recipe> recipes;
  final ValueChanged<Recipe> onSelectRecipe;
  final ValueChanged<String> onToggleFavorite;
  final ValueChanged<String>? onShowToast;
  final VoidCallback? onLoadMore;
  final bool loadingMore;
  final String? userId;
  final String? userAvatar;
  final VoidCallback? onOpenProfile;

  const FavoritScreen({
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
  });

  @override
  State<FavoritScreen> createState() => _FavoritScreenState();
}

class _FavoritScreenState extends State<FavoritScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _activeCategory = 'all';
  String _sortOrder = 'newest'; // 'newest' or 'popular'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final query = _searchController.text.trim().toLowerCase();
    final chips = [
      {'id': 'all', 'label': 'Semua'},
      for (final category in widget.recipes
          .where((recipe) => recipe.isFavorite)
          .map((recipe) => recipe.category)
          .toSet())
        {'id': category.toLowerCase(), 'label': category},
    ];

    final favorites = widget.recipes.where((r) => r.isFavorite).where((r) {
      final matchCat = _activeCategory == 'all' ||
          r.filterKey.toLowerCase().contains(_activeCategory) ||
          r.category.toLowerCase().contains(_activeCategory);

      final matchSearch = query.isEmpty ||
          r.title.toLowerCase().contains(query) ||
          r.author.toLowerCase().contains(query);

      return matchCat && matchSearch;
    }).toList();

    if (_sortOrder == 'popular') {
      favorites.sort((a, b) => b.likesCount.compareTo(a.likesCount));
    } else {
      favorites.sort((a, b) => (b.favoritedAt ?? DateTime(1970))
          .compareTo(a.favoritedAt ?? DateTime(1970)));
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header halaman: judul + notifikasi + avatar
        PageHeader(
          title: 'Favorit',
          userId: widget.userId,
          avatarUrl: widget.userAvatar,
          onAvatarTap: widget.onOpenProfile,
        ),
        const SizedBox(height: 20),

        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Resep Favorit',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Kumpulan inspirasi masakan yang kamu simpan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: colors.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: context.primaryBadgeBg,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.bookmark,
                  color: context.primaryBadgeFg, size: 22),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Search Field
        Row(
          children: [
            Expanded(
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(Icons.search, color: colors.secondary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() {}),
                        style: TextStyle(fontSize: 14, color: colors.onSurface),
                        decoration: InputDecoration(
                          hintText: 'Cari di resep favorit...',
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
                        constraints: const BoxConstraints(
                            minWidth: 32, minHeight: 32),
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
              tooltip: 'Ubah urutan resep favorit',
              onPressed: () {
                setState(() {
                  _sortOrder = _sortOrder == 'newest' ? 'popular' : 'newest';
                });
                widget.onShowToast?.call(
                  'Diurutkan berdasarkan ${_sortOrder == 'newest' ? 'Terbaru Disimpan' : 'Paling Disukai'}',
                );
              },
              icon: Icon(Icons.tune, color: colors.onSurface, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: colors.surfaceContainerHigh,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                minimumSize: const Size(48, 48),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Filter Chips Row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: chips.map((chip) {
              final active = _activeCategory == chip['id'];
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(chip['label']!),
                  selected: active,
                  onSelected: (val) {
                    if (val) setState(() => _activeCategory = chip['id']!);
                  },
                  selectedColor: context.activeChipBg,
                  backgroundColor: colors.surfaceContainerHigh,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide.none,
                  ),
                  showCheckmark: false,
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),

        // Count & Sort Selector
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${favorites.length} Resep Ditampilkan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
              ),
            ),
            InkWell(
              onTap: () {
                setState(() {
                  _sortOrder = _sortOrder == 'newest' ? 'popular' : 'newest';
                });
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Text(
                      _sortOrder == 'newest'
                          ? 'Terbaru Disimpan'
                          : 'Paling Disukai',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: colors.onSurface),
                    ),
                    Icon(Icons.expand_more, size: 16, color: colors.secondary),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (widget.onLoadMore != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Cari dan filter pada favorit yang sudah dimuat.',
              style: TextStyle(color: colors.secondary, fontSize: 11),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      itemCount: favorites.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) return header;
        if (index <= favorites.length) {
          return _buildFavoriteCard(context, favorites[index - 1]);
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            children: [
              if (favorites.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.ramen_dining,
                            color: colors.primary, size: 28),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        query.isEmpty && _activeCategory == 'all'
                            ? 'Belum Ada Resep Favorit'
                            : 'Resep Tidak Ditemukan',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        query.isEmpty && _activeCategory == 'all'
                            ? 'Ketuk ikon hati pada resep yang kamu suka untuk menyimpannya di sini.'
                            : 'Coba kata kunci lain atau telusuri koleksi kategori resep lainnya.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.secondary, fontSize: 12),
                      ),
                      if (query.isNotEmpty || _activeCategory != 'all') ...[
                        const SizedBox(height: 14),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _activeCategory = 'all';
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.activeChipBg,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                          ),
                          child: const Text('Reset Pencarian'),
                        ),
                      ],
                    ],
                  ),
                ),
              if (widget.onLoadMore != null) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: widget.loadingMore ? null : widget.onLoadMore,
                  child: Text(widget.loadingMore
                      ? 'Memuat...'
                      : 'Muat lebih banyak favorit'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildFavoriteCard(BuildContext context, Recipe recipe) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.platterSurface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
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
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppCachedImage(
                          imageUrl: recipe.image,
                          width: 90,
                          height: 90,
                          isCircle: true,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 40),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white12,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    recipe.category,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 10),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  recipe.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  recipe.author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white60, fontSize: 12),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.schedule,
                                            color: Colors.white60, size: 13),
                                        const SizedBox(width: 4),
                                        Text(
                                          recipe.time,
                                          style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 11),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.equalizer,
                                            color: Colors.white60, size: 13),
                                        const SizedBox(width: 4),
                                        Text(
                                          recipe.difficulty,
                                          style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.thumb_up,
                                color: AppColors.primaryFixedDim, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '${recipe.likes} Suka',
                              style: const TextStyle(
                                color: AppColors.primaryFixedDim,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton(
                          onPressed: () => widget.onSelectRecipe(recipe),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryContainer,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 8),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                          ),
                          child: const Text('Lihat Resep',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    tooltip: 'Hapus dari favorit',
                    onPressed: () => widget.onToggleFavorite(recipe.id),
                    icon: const Icon(Icons.favorite,
                        color: Color(0xFFFF4D6D), size: 18),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white12,
                      minimumSize: const Size(36, 36),
                      padding: const EdgeInsets.all(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
