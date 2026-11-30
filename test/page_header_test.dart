import 'package:dapurkita/widgets/page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('PageHeader menampilkan judul dan meneruskan tap avatar',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PageHeader(
          title: 'Beranda',
          onAvatarTap: () => taps++,
        ),
      ),
    ));

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.byTooltip('Notifikasi'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.person));
    expect(taps, 1);
  });

  testWidgets('Avatar tanpa onAvatarTap tidak bisa ditekan', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: PageHeader(title: 'Profil'),
      ),
    ));

    expect(
      find.ancestor(
        of: find.byIcon(Icons.person),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
  });
}
