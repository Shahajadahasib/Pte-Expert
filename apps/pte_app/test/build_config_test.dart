import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/config/build_config.dart';

void main() {
  BuildConfig r({
    bool release = true,
    String url = '',
    String token = '',
    String purpose = '',
  }) => BuildConfig.resolve(
    isRelease: release,
    apiUrl: url,
    devToken: token,
    purpose: purpose,
  );

  group('release builds (store/production)', () {
    test('refuse a compiled-in dev token', () {
      expect(() => r(token: 'jwt'), throwsA(isA<BuildConfigError>()));
    });
    test('refuse plain-http API URLs', () {
      expect(
        () => r(url: 'http://192.168.1.5:8000'),
        throwsA(isA<BuildConfigError>()),
      );
    });
    test('allow https API without token, and offline builds', () {
      expect(r(url: 'https://api.example.com').usesApi, isTrue);
      expect(r().usesApi, isFalse);
    });
  });

  group('personal release build (owner device, decision D-17)', () {
    test('may use dev token and local http, and is flagged', () {
      final c = r(
        url: 'http://172.20.10.2:8000',
        token: 'jwt',
        purpose: 'personal',
      );
      expect(c.isPersonalBuild, isTrue);
      expect(c.devToken, 'jwt');
    });
    test('unknown purpose is rejected', () {
      expect(() => r(purpose: 'store'), throwsA(isA<BuildConfigError>()));
    });
  });

  test('debug builds may use dev token and http', () {
    final c = r(release: false, url: 'http://localhost:8000', token: 'jwt');
    expect(c.isPersonalBuild, isFalse);
    expect(c.devToken, 'jwt');
  });

  test('non-http schemes are rejected', () {
    expect(
      () => r(release: false, url: 'ftp://x'),
      throwsA(isA<BuildConfigError>()),
    );
  });
}
