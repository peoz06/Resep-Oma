import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dapurkita/models/recipe_model.dart';
import 'package:dapurkita/theme/app_theme.dart';
import 'package:dapurkita/widgets/recipe_detail_sheet.dart';

void main() {
  testWidgets('Kirim ulasan menutup dialog tanpa error Flutter', (tester) async {
    final recipe = Recipe.fromFirestore('r1', {
      'title': 'Sup Ayam',
      'description': 'Enak',
      'category': 'Nusantara',
      'image': 'https://example.com/a.jpg',
      'authorId': 'koki-lain',
      'authorName': 'Koki',
      'ingredients': [
        {'name': 'Ayam', 'amount': '500 g'},
      ],
      'steps': [
        {'title': 'Rebus', 'description': 'Rebus sampai matang.'},
      ],
    });
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme(),
      home: Scaffold(
        body: RecipeDetailSheet(
          recipe: recipe,
          currentUserId: 'owner',
          onToggleFavorite: () async => true,
          onShowToast: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final button = find.text('Tulis ulasan');
    await tester.scrollUntilVisible(button, 200, scrollable: find
        .descendant(
            of: find.byType(RecipeDetailSheet),
            matching: find.byType(Scrollable))
        .first);
    await tester.tap(button);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Mantap');
    await tester.pump();
    await tester.tap(find.text('Kirim'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(RecipeDetailSheet), findsOneWidget);
  });
}
