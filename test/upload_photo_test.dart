import 'package:dapurkita/screens/unggah_resep_screen.dart';
import 'package:dapurkita/widgets/app_cached_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Regresi: foto yang sudah dipilih tidak boleh dianggap kosong saat terbit.

const _pickedPath = '/tmp/picked.jpg';

Future<List<String>> _mount(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final toasts = <String>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/image_picker'),
    (_) async => _pickedPath,
  );
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: UnggahResepScreen(
        userId: 'owner',
        onPublishRecipe: () {},
        onShowToast: (message, {bool error = false}) => toasts.add(message),
      ),
    ),
  ));
  await _settle(tester);
  return toasts;
}

// pumpAndSettle tidak dipakai: layar memuat indikator yang tidak pernah diam.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pickFromGallery(WidgetTester tester) async {
  await tester.tap(find.text('Pilih dari Galeri'));
  await _settle(tester);
}

String _heroUrl(WidgetTester tester) =>
    tester.widget<AppCachedImage>(find.byType(AppCachedImage).first).imageUrl;

void main() {
  testWidgets('tap "Pilih dari Galeri" mengisi foto utama', (tester) async {
    final toasts = await _mount(tester);
    await tester.tap(find.byType(AppCachedImage).first);
    await _settle(tester);
    await _pickFromGallery(tester);
    expect(_heroUrl(tester), _pickedPath);
    expect(toasts, contains('Foto utama resep berhasil diperbarui'));
  });

  testWidgets('foto lewat tombol "+" mengisi slot utama bila masih kosong',
      (tester) async {
    await _mount(tester);
    await tester.tap(find.byIcon(Icons.add).first);
    await _settle(tester);
    await _pickFromGallery(tester);
    expect(_heroUrl(tester), _pickedPath);
  });

  testWidgets('foto kedua masuk pendamping dan tidak menyisakan entri kosong',
      (tester) async {
    await _mount(tester);
    await tester.tap(find.byType(AppCachedImage).first);
    await _settle(tester);
    await _pickFromGallery(tester);
    await tester.tap(find.byIcon(Icons.add).first);
    await _settle(tester);
    await _pickFromGallery(tester);

    final urls = tester
        .widgetList<AppCachedImage>(find.byType(AppCachedImage))
        .map((widget) => widget.imageUrl)
        .toList();
    expect(urls.where((url) => url == _pickedPath).length, 2);
    expect(urls, isNot(contains('')));
  });
}
