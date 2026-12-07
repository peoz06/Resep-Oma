// Smoke test sederhana: memastikan aplikasi Resep Oma bisa dibangun
// dengan lapisan Firebase (Firebase belum dikonfigurasi di lingkungan test,
// jadi aplikasi berjalan dalam mode offline / data contoh).
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:dapurkita/main.dart';
import 'package:dapurkita/screens/beranda_screen.dart';
import 'package:dapurkita/screens/eksplor_screen.dart';
import 'package:dapurkita/screens/main_navigation_screen.dart';
import 'package:dapurkita/theme/app_theme.dart';

void main() {
  /// Majukan jam fake hingga bootstrap (inisialisasi Firebase + muat resep)
  /// selesai beserta toast mode-offline yang menyertainya.
  Future<void> bootstrap(WidgetTester tester) async {
    await tester.pump(); // frame pertama: layar pemuatan
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
  }

  testWidgets('Aplikasi Resep Oma bisa dibangun', (WidgetTester tester) async {
    await tester.pumpWidget(const DapurKitaApp());
    await bootstrap(tester);

    // Tidak ada exception saat membangun widget.
    expect(tester.takeException(), isNull);

    // Beranda harus sudah menampilkan data resep (mode demo/offline).
    expect(find.byType(MainNavigationScreen), findsOneWidget);
    expect(find.textContaining('Halo,'), findsOneWidget);
  });

  testWidgets('Mode gelap awal dari preferensi diteruskan ke tema', (tester) async {
    await tester.pumpWidget(const DapurKitaApp(initialDarkMode: true));
    await bootstrap(tester);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
  });

  testWidgets('Kartu rekomendasi dan filter bisa digeser dengan mouse',
      (tester) async {
    await tester.pumpWidget(const DapurKitaApp());
    await bootstrap(tester);

    final carousel = find.descendant(
      of: find.byType(BerandaScreen),
      matching: find.byWidgetPredicate((widget) =>
          widget is ListView && widget.scrollDirection == Axis.horizontal),
    ).first;
    final position = tester.state<ScrollableState>(find.descendant(
      of: carousel, matching: find.byType(Scrollable),
    )).position;
    await tester.dragFrom(tester.getCenter(carousel), const Offset(-170, 0),
        kind: PointerDeviceKind.mouse);
    expect(position.pixels, greaterThan(0));
    await tester.dragFrom(tester.getCenter(carousel), const Offset(170, 0),
        kind: PointerDeviceKind.mouse);
    expect(position.pixels, 0);

    final mainScrollable = find.descendant(of: find.byType(BerandaScreen),
        matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Kategori'), 250,
        scrollable: mainScrollable);
    await tester.pumpAndSettle();

    // Tinggi header halaman menggeser posisi baris chip kategori, jadi
    // pastikan barisnya terpasang lalu tampil di viewport sebelum digeser.
    final categoriesFinder = find.descendant(
      of: find.byType(BerandaScreen),
      matching: find.byWidgetPredicate((widget) => widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal),
    );
    await tester.scrollUntilVisible(categoriesFinder, 250,
        scrollable: mainScrollable);
    await tester.pumpAndSettle();
    final categories = categoriesFinder.first;
    final categoryPosition = tester.state<ScrollableState>(find.descendant(
      of: categories, matching: find.byType(Scrollable),
    )).position;
    await tester.dragFrom(tester.getCenter(categories), const Offset(-170, 0),
        kind: PointerDeviceKind.mouse);
    expect(categoryPosition.pixels, greaterThan(0));
    await tester.dragFrom(tester.getCenter(categories), const Offset(170, 0),
        kind: PointerDeviceKind.mouse);
    expect(categoryPosition.pixels, 0);

    await tester.tap(find.text('Favorit').last);
    await tester.pumpAndSettle();
    expect(find.text('0 Resep Ditampilkan'), findsOneWidget);
  });

  testWidgets('Ganti mode gelap dianimasikan, bukan berganti seketika',
      (tester) async {
    await tester.pumpWidget(const DapurKitaApp());
    await bootstrap(tester);

    Color surface() =>
        Theme.of(tester.element(find.byType(MainNavigationScreen)))
            .colorScheme
            .surface;
    Color platter() => tester
        .element(find.byType(MainNavigationScreen))
        .palette
        .platterSurface;
    final before = surface();
    expect(before, isNot(AppColors.darkSurface));

    tester
        .widget<MainNavigationScreen>(find.byType(MainNavigationScreen))
        .onToggleDarkMode(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    final middle = surface();
    expect(middle, isNot(before), reason: 'warna sudah harus bergerak');
    expect(middle, isNot(AppColors.darkSurface),
        reason: 'belum boleh langsung berubah total');
    // Warna turunan (platter/badge) harus ikut diinterpolasi, bukan patah.
    expect(platter(), isNot(AppPalette.light.platterSurface));
    expect(platter(), isNot(AppPalette.dark.platterSurface));

    await tester.pumpAndSettle();
    expect(surface(), AppColors.darkSurface);
    expect(platter(), AppPalette.dark.platterSurface);
  });

  testWidgets('Isi pencarian Eksplor tetap ada setelah berpindah tab',
      (tester) async {
    // Lebar 600 menghindari shell desktop 430 dp yang membuat font uji bawaan
    // (tiap glif selebar em) meluber di baris judul.
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DapurKitaApp());
    await bootstrap(tester);

    await tester.tap(find.text('Eksplor').last);
    await tester.pumpAndSettle();
    final search = find
        .descendant(
            of: find.byType(EksplorScreen), matching: find.byType(TextField))
        .first;
    await tester.enterText(search, 'ayam');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beranda').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eksplor').last);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find
              .descendant(
                  of: find.byType(EksplorScreen),
                  matching: find.byType(TextField))
              .first)
          .controller
          ?.text,
      'ayam',
    );
  });
}
