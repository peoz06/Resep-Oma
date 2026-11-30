import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/recipe_model.dart';
import '../services/recipe_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_fridge_sheet.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/page_header.dart';

class BerandaScreen extends StatefulWidget {
  final List<Recipe> recipes;
  final ValueChanged<Recipe> onSelectRecipe;
  final ValueChanged<String> onToggleFavorite;
  final VoidCallback onNavigateToExplore;
  final String userName;
  final String? userId;
  final String? userAvatar;
  final VoidCallback? onOpenProfile;

  const BerandaScreen({
    super.key,
    required this.recipes,
    required this.onSelectRecipe,
    required this.onToggleFavorite,
    required this.onNavigateToExplore,
    this.userName = 'Tamu',
    this.userId,
    this.userAvatar,
    this.onOpenProfile,
  });

  @override
  State<BerandaScreen> createState() => _BerandaScreenState();
}

class _BerandaScreenState extends State<BerandaScreen> {
  String _selectedCategory = 'Populer';
  Stream<QuerySnapshot<Map<String, dynamic>>>? _unreadNotifications;

  @override
  void initState() {
    super.initState();
    if (widget.userId != null && RecipeService.isReady) {
      _unreadNotifications =
          RecipeService.watchNotifications(widget.userId!, unreadOnly: true);
    }
  }

  @override
  void didUpdateWidget(covariant BerandaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId) {
      _unreadNotifications = widget.userId != null && RecipeService.isReady
          ? RecipeService.watchNotifications(widget.userId!, unreadOnly: true)
          : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final recommended = widget.recipes.take(3).toList();
    final categories = [
      'Populer',
      ...widget.recipes
          .map((recipe) => recipe.category)
          .where((cat) => cat.isNotEmpty)
          .toSet(),
    ];

    late final List<Recipe> showcase;
    if (_selectedCategory == 'Populer') {
      final byLikes = [...widget.recipes]
        ..sort((a, b) => b.likesCount.compareTo(a.likesCount));
      showcase = byLikes.take(6).toList();
    } else {
      showcase = widget.recipes
          .where((recipe) => recipe.category == _selectedCategory)
          .toList();
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      children: [
        // Header halaman: judul + notifikasi + avatar
        PageHeader(
          title: 'Beranda',
          userId: widget.userId,
          avatarUrl: widget.userAvatar,
          onAvatarTap: widget.onOpenProfile,
          showUnreadIndicator: false,
        ),
        const SizedBox(height: 12),

        // Top Greeting & Icons Bar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Selamat Memasak!',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'Halo, ${widget.userName}!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ],
              ),
            ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Cari resep',
                  onPressed: widget.onNavigateToExplore,
                  icon: const Icon(Icons.search, size: 22),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.surfaceContainer,
                    foregroundColor: colors.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Stack(
                  children: [
                    IconButton(
                      tooltip: 'Notifikasi',
                      onPressed: () =>
                          NotificationsSheet.show(context, uid: widget.userId),
                      icon: const Icon(Icons.notifications_outlined, size: 22),
                      style: IconButton.styleFrom(
                        backgroundColor: colors.surfaceContainer,
                        foregroundColor: colors.onSurface,
                      ),
                    ),
                    if (widget.userId != null && RecipeService.isReady)
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _unreadNotifications,
                        builder: (context, snap) =>
                            snap.data?.docs.isNotEmpty == true
                                ? Positioned(
                                    top: 10,
                                    right: 10,
                                    child: Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                            color: AppColors.primary,
                                            shape: BoxShape.circle)))
                                : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Section 1: Resep Terbaru
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      'Resep Terbaru',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: widget.onNavigateToExplore,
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
        const SizedBox(height: 12),

        // Carousel of Recommended Cards
        if (recommended.isEmpty)
          _buildEmptySection(context, 'Belum ada resep terbaru saat ini.')
        else
          SizedBox(
            height: 290,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: recommended.length,
              separatorBuilder: (context, index) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                final recipe = recommended[index];
                return _buildRecommendedCard(context, recipe);
              },
            ),
          ),
        const SizedBox(height: 28),

        // Section 2: Kategori
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Kategori',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            TextButton(
              onPressed: widget.onNavigateToExplore,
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

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: categories.map((cat) {
              final isActive = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(cat),
                  selected: isActive,
                  onSelected: (val) {
                    setState(() {
                      _selectedCategory = cat;
                    });
                  },
                  backgroundColor: colors.surfaceContainer,
                  selectedColor: context.activeChipBg,
                  labelStyle: TextStyle(
                    color: isActive ? Colors.white : colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide.none,
                  ),
                  showCheckmark: false,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 20),

        // Section 3: Popular Recipe Showcase
        if (showcase.isEmpty)
          _buildEmptySection(
              context, 'Belum ada resep pada kategori $_selectedCategory.')
        else
          SizedBox(
            height: 218,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: showcase.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = showcase[index];
                return _buildShowcaseCard(context, item);
              },
            ),
          ),
        const SizedBox(height: 24),

        // Cari resep berdasarkan bahan.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.kitchen_outlined,
                    color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bingung mau masak apa?',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Cari resep dari bahan di kulkasmu.',
                      style: TextStyle(
                          color: colors.onSurfaceVariant, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => AiFridgeSheet.show(
                  context,
                  recipes: widget.recipes,
                  onSelectRecipe: widget.onSelectRecipe,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryContainer,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Cocokkan bahan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildEmptySection(BuildContext context, String message) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: colors.secondary, fontSize: 13),
      ),
    );
  }

  Widget _buildRecommendedCard(BuildContext context, Recipe recipe) {
    return GestureDetector(
      onTap: () => widget.onSelectRecipe(recipe),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.platterSurface,
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top Favorite Toggle
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: recipe.isFavorite
                    ? 'Hapus dari favorit'
                    : 'Simpan ke favorit',
                onPressed: () => widget.onToggleFavorite(recipe.id),
                icon: Icon(
                  recipe.isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: recipe.isFavorite
                      ? const Color(0xFFFF4D6D)
                      : Colors.white70,
                  size: 18,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  minimumSize: const Size(38, 38),
                  padding: const EdgeInsets.all(8),
                ),
              ),
            ),

            // Circular Food Plate
            Center(
              child: Container(
                width: 126,
                height: 126,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.15),
                      Colors.transparent
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: AppCachedImage(
                  imageUrl: recipe.image,
                  isCircle: true,
                ),
              ),
            ),

            // Meta Info
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          recipe.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Row(
                      children: [
                        const Icon(Icons.thumb_up,
                            color: AppColors.primaryFixedDim, size: 13),
                        const SizedBox(width: 4),
                        Text(
                          recipe.likes,
                          style: const TextStyle(
                            color: AppColors.primaryFixedDim,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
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
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShowcaseCard(BuildContext context, Recipe item) {
    return GestureDetector(
      onTap: () => widget.onSelectRecipe(item),
      child: Container(
        width: 158,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.platterSurface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.thumb_up,
                        color: AppColors.primaryFixedDim, size: 12),
                    const SizedBox(width: 3),
                    Text(
                      item.likes,
                      style: const TextStyle(
                        color: AppColors.primaryFixedDim,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  tooltip: item.isFavorite
                      ? 'Hapus dari favorit'
                      : 'Simpan ke favorit',
                  onPressed: () => widget.onToggleFavorite(item.id),
                  icon: Icon(
                    item.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: item.isFavorite
                        ? const Color(0xFFFF4D6D)
                        : Colors.white60,
                    size: 16,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    minimumSize: const Size(34, 34),
                    padding: const EdgeInsets.all(6),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            Center(
              child: AppCachedImage(
                imageUrl: item.image,
                width: 74,
                height: 74,
                isCircle: true,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    item.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  item.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
