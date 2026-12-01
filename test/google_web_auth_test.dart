// Mock platform Firebase agar pengujian browser tidak membuka akun atau layanan nyata.
// ignore_for_file: depend_on_referenced_packages
@TestOn('browser')
library;

import 'package:dapurkita/services/auth_service.dart';
import 'package:dapurkita/services/firebase_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseApp;
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';

class _CoreMock extends MockFirebaseApp {
  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [];

  @override
  Future<CoreInitializeResponse> initializeApp(
          String name, CoreFirebaseOptions options) async =>
      CoreInitializeResponse(name: name, options: options, pluginConstants: {});
}

class _PopupAuth extends FirebaseAuthPlatform {
  final providers = <GoogleAuthProvider>[];

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    InternalUserDetails? currentUser,
    String? languageCode,
  }) => this;

  @override
  UserPlatform? get currentUser => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<UserCredentialPlatform> signInWithPopup(AuthProvider provider) async {
    providers.add(provider as GoogleAuthProvider);
    throw FirebaseAuthException(code: 'popup-closed-by-user');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Setiap login Google web meminta pemilihan akun, termasuk setelah logout', () async {
    FirebasePlatform.instance = MethodChannelFirebase();
    TestFirebaseCoreHostApi.setUp(_CoreMock());
    final auth = _PopupAuth();
    FirebaseAuthPlatform.instance = auth;
    await FirebaseService.init();
    expect(FirebaseService.isReady, isTrue);

    for (var attempt = 0; attempt < 2; attempt++) {
      await AuthService.signOut();
      final result = await AuthService.signInWithGoogle();
      expect(result.ok, isFalse);
      expect(FirebaseAuth.instance.currentUser, isNull);
      expect(auth.providers, hasLength(attempt + 1));
      expect(auth.providers.last.parameters['prompt'], 'select_account',
          reason: 'Sesi Google browser tidak ikut berakhir saat logout Firebase');
    }
  });
}
