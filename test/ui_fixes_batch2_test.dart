import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dapurkita/main.dart';
import 'package:dapurkita/screens/eksplor_screen.dart';
import 'package:dapurkita/screens/profil_screen.dart';
import 'package:dapurkita/widgets/page_header.dart';

/// Boot aplikasi dalam mode offline (tanpa Firebase) pada layar lebar agar
/// baris judul tidak meluap oleh font uji.
Future<void> boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(600, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const DapurKitaApp());
  await tester.pump();
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 3));
}

Finder searchFieldOf(Type screen) => find
    .descendant(of: find.byType(screen), matching: find.byType(TextField))
    .first;

void main() {
  testWidgets('Avatar header Profil tidak membuka pemilih foto',
      (tester) async {
    await boot(tester);
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();

    final header = tester.widget<PageHeader>(find.descendant(
        of: find.byType(ProfilScreen), matching: find.byType(PageHeader)));
    expect(header.onAvatarTap, isNull);
  });

  testWidgets('Chip kategori Eksplor menyaring, bukan menulis ke kotak cari',
      (tester) async {
    await boot(tester);
    await tester.tap(find.text('Eksplor').last);
    await tester.pumpAndSettle();

    final chips = find.descendant(
        of: find.byType(EksplorScreen), matching: find.byType(ActionChip));
    expect(chips, findsWidgets);

    await tester.ensureVisible(chips.first);
    await tester.tap(chips.first);
    await tester.pumpAndSettle();

    // Kembali ke atas: kotak cari ada di header ListView.
    tester
        .state<ScrollableState>(find
            .descendant(
                of: find.byType(EksplorScreen), matching: find.byType(Scrollable))
            .first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(searchFieldOf(EksplorScreen)).controller!.text,
        isEmpty);
    // Chip aktif ditandai warna pill, bukan warna permukaan biasa.
    expect(tester.widget<ActionChip>(chips.first).backgroundColor,
        isNot(equals(Theme.of(tester.element(chips.first)).colorScheme.surfaceContainer)));
  });

  testWidgets('Favorit hanya punya satu kontrol urutan', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Favorit').last);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.tune), findsNothing);
  });

  testWidgets('Tarik-untuk-menyegarkan tidak membongkar state tab',
      (tester) async {
    await boot(tester);
    await tester.tap(find.text('Eksplor').last);
    await tester.pumpAndSettle();

    expect(find.byType(RefreshIndicator), findsOneWidget);

    await tester.enterText(searchFieldOf(EksplorScreen), 'ayam');
    await tester.pumpAndSettle();

    final list = find
        .descendant(of: find.byType(EksplorScreen), matching: find.byType(Scrollable))
        .first;
    await tester.fling(list, const Offset(0, 400), 1200);
    await tester.pumpAndSettle();

    // Spinner penuh akan membongkar IndexedStack dan mengosongkan kotak cari.
    expect(tester.widget<TextField>(searchFieldOf(EksplorScreen)).controller!.text,
        'ayam');
    // Habiskan timer toast mode offline agar tidak dianggap bocor.
    await tester.pump(const Duration(seconds: 4));
  });
}
