import 'package:dapurkita/models/recipe_model.dart';
import 'package:dapurkita/screens/beranda_screen.dart';
import 'package:dapurkita/screens/eksplor_screen.dart';
import 'package:dapurkita/widgets/notifications_sheet.dart';
import 'package:dapurkita/widgets/recipe_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Tamu melihat resep Firestore di Beranda dan Eksplor',
      (tester) async {
    final recipe = Recipe.fromFirestore('resep-cloud', {
      'title': 'Resep Cloud',
      'authorName': 'Koki',
      'authorId': 'uid',
      'image': '',
      'category': 'Nusantara',
      'likesCount': 1,
    });
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: BerandaScreen(
      recipes: [recipe],
      userName: 'Tamu',
      onSelectRecipe: (_) {},
      onToggleFavorite: (_) {},
      onNavigateToExplore: () {},
    ))));
    expect(find.text('Resep Cloud'), findsWidgets);

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: EksplorScreen(
      recipes: [recipe],
      onSelectRecipe: (_) {},
      onToggleFavorite: (_) {},
    ))));
    expect(find.text('1 Kategori'), findsOneWidget);
    expect(find.text('Nusantara'), findsWidgets);
  });

  test('Resep menyimpan identitas penulis, metrik, galeri, dan favorit', () {
    final date = DateTime(2026, 11, 20);
    final recipe = Recipe.fromFirestore(
        'r1',
        {
          'title': 'Sup',
          'authorId': 'uid1',
          'authorName': 'Oma',
          'likesCount': 12,
          'recooksCount': 10,
          'images': ['foto1', 'foto2'],
        },
        currentUid: 'uid1',
        isLiked: true,
        isFavorite: true,
        favoritedAt: date);
    expect(recipe.authorId, 'uid1');
    expect(recipe.isMyRecipe, isTrue);
    expect(recipe.isLiked, isTrue);
    expect(recipe.recooksCount, 10);
    expect(recipe.secondaryImages, ['foto1', 'foto2']);
    expect(recipe.copyWith(isFavorite: false).favoritedAt, isNull);
    expect(recipe.copyWith(isFavorite: true).favoritedAt, date);
    expect(MockData.getInitialRecipes().map((recipe) => recipe.recooksCount),
        everyElement(greaterThan(0)));
  });

  testWidgets('Kategori eksplor berasal dari resep, bukan angka hardcoded',
      (tester) async {
    final recipes = MockData.getInitialRecipes().take(3).toList();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: EksplorScreen(
      recipes: recipes,
      onSelectRecipe: (_) {},
      onToggleFavorite: (_) {},
    ))));
    final categories = recipes.map((recipe) => recipe.category).toSet();
    expect(find.text('${categories.length} Kategori'), findsOneWidget);
    expect(find.text('84 resep'), findsNothing);
  });

  testWidgets('Notifikasi tamu tidak menampilkan aktivitas palsu',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
      body: NotificationsSheet(),
    )));
    expect(find.text('Masuk akun untuk melihat aktivitas resep Anda.'),
        findsOneWidget);
    expect(find.textContaining('Chef Kenji'), findsNothing);
  });

  testWidgets('Pencocokan bahan dari kulkas sudah dihapus dari Beranda',
      (tester) async {
    final recipe = MockData.getInitialRecipes().first;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: BerandaScreen(
          recipes: [recipe],
          userName: 'Tamu',
          onSelectRecipe: (_) {},
          onToggleFavorite: (_) {},
          onNavigateToExplore: () {},
        ),
      ),
    ));
    expect(find.text('Bingung mau masak apa?'), findsNothing);
    expect(find.text('Cocokkan bahan'), findsNothing);
  });

  test('Kategori lama dipetakan ke lima kategori resmi', () {
    expect(RecipeCategory.all, hasLength(5));
    expect(RecipeCategory.canonical('Japanese'), 'Asian Food');
    expect(RecipeCategory.canonical('Asian Fusion'), 'Asian Food');
    expect(RecipeCategory.canonical('Western Food'), 'Western');
    expect(RecipeCategory.canonical('Dessert'), 'Dessert');
    expect(RecipeCategory.canonical('Nusantara'), 'Nusantara');
    expect(RecipeCategory.canonical('Asian Healthy'), 'Healthy Diet');

    final counts = <String, int>{};
    for (final recipe in MockData.getInitialRecipes()) {
      final category = RecipeCategory.canonical(recipe.category);
      counts.update(category, (count) => count + 1, ifAbsent: () => 1);
    }
    expect(counts.keys.toSet().difference(RecipeCategory.all.toSet()), isEmpty,
        reason: 'semua data contoh harus masuk salah satu kategori resmi');
    expect(counts[RecipeCategory.healthyDiet], greaterThan(0));
    expect(counts[RecipeCategory.nusantara], greaterThan(0));
  });

  testWidgets('Koleksi Spesial menampilkan lima banner', (tester) async {
    tester.view.physicalSize = const Size(2400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: EksplorScreen(
          recipes: MockData.getInitialRecipes(),
          onSelectRecipe: (_) {},
          onToggleFavorite: (_) {},
        ),
      ),
    ));

    for (final title in const [
      'Cita Rasa Asia Autentik',
      'Kreasi Western Food Otentik',
      'Menu Sehat Setiap Hari',
      'Manis Penutup Sempurna',
      'Sajian Hangat Meja Keluarga',
    ]) {
      expect(find.text(title), findsOneWidget, reason: 'banner "$title"');
    }
  });

  test('Teks bagikan memuat tautan aplikasi dan judul resep', () {
    final recipe = MockData.getInitialRecipes().first;
    final text = buildRecipeShareText(recipe);
    expect(text, contains(recipe.title));
    expect(text, contains(recipeShareAppUrl));
    expect(recipeShareAppUrl, startsWith('https://'));
  });

  testWidgets('Recook meminta konfirmasi sebelum mencatat', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final toasts = <String>[];
    final recipe = MockData.getInitialRecipes().first.copyWith(
      authorId: 'koki-lain',
      ingredients: [Ingredient(id: 'i1', name: 'Ayam', amount: '500 g')],
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RecipeDetailSheet(
          recipe: recipe,
          onToggleFavorite: () async => false,
          onShowToast: (message, {bool error = false}) => toasts.add(message),
          currentUserId: 'pengguna',
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final recookButton = find.text('Tandai sudah memasak (Recook)');
    await tester.ensureVisible(recookButton);
    await tester.pumpAndSettle();
    await tester.tap(recookButton);
    await tester.pumpAndSettle();

    expect(find.text('Tandai sudah memasak?'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(toasts, isEmpty, reason: 'batal tidak boleh mencatat recook');
    expect(find.text('Tandai sudah memasak (Recook)'), findsOneWidget);

    await tester.tap(find.text('Tandai sudah memasak (Recook)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, sudah'));
    await tester.pumpAndSettle();

    expect(toasts, isNotEmpty, reason: 'konfirmasi harus memanggil markRecook');
  });
}
