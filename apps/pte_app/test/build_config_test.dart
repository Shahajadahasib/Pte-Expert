import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/config/build_config.dart';

void main() {
  BuildConfig r({
    bool release = true,
    String url = '',
    String token = '',
    String purpose = '',
    bool allowPersonal = true,
  }) => BuildConfig.resolve(
    isRelease: release,
    apiUrl: url,
    devToken: token,
    purpose: purpose,
    allowPersonal: allowPersonal,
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

  group('Review 1 R4', () {
    test('store entry point can never produce a personal build', () {
      expect(
        () => r(
          url: 'http://192.168.1.5:8000',
          token: 'jwt',
          purpose: 'personal',
          allowPersonal: false,
        ),
        throwsA(isA<BuildConfigError>()),
      );
    });
    test('personal build: plain HTTP only to local-network hosts', () {
      for (final ok in [
        'http://localhost:8000',
        'http://127.0.0.1:8000',
        'http://172.20.10.2:8000', // iPhone hotspot range
        'http://192.168.1.20:8000',
        'http://10.0.0.5:8000',
        'http://hasibs-macbook.local:8000',
      ]) {
        expect(r(url: ok, token: 'jwt', purpose: 'personal').usesApi, isTrue);
      }
      for (final bad in [
        'http://example.com:8000',
        'http://8.8.8.8',
        'http://172.32.0.1',
        'http://192.169.0.1',
      ]) {
        expect(
          () => r(url: bad, token: 'jwt', purpose: 'personal'),
          throwsA(isA<BuildConfigError>()),
          reason: bad,
        );
      }
    });
    test('isLocalNetworkHost edge cases', () {
      expect(isLocalNetworkHost('169.254.3.4'), isTrue);
      expect(isLocalNetworkHost('172.15.0.1'), isFalse);
      expect(isLocalNetworkHost('999.1.1.1'), isFalse);
      expect(isLocalNetworkHost('10.0.0'), isFalse);
    });
  });
}
