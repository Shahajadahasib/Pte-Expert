/// Build-time configuration and its safety rules.
///
/// Values come from `--dart-define`:
///   PTE_API_URL        backend base URL (empty = offline sample bank)
///   PTE_DEV_TOKEN      development JWT (development only)
///   PTE_BUILD_PURPOSE  "personal" for the owner's own device build
///
/// Rules (decision D-17, tightened after Review 1 R4):
/// - Debug/profile builds may use a dev token and plain-HTTP URLs.
/// - **Release builds refuse a dev token and plain HTTP.** The only exception
///   is a *personal* build, which requires BOTH the personal entry point
///   (`lib/main_personal.dart`, [allowPersonal]) AND `PTE_BUILD_PURPOSE=personal`.
///   The store entry point (`lib/main.dart`) can never produce one.
/// - Even a personal build may use plain HTTP only to a loopback, private
///   (RFC 1918), link-local or `.local` host, i.e. the owner's own Mac.
/// - Dev tokens must be short-lived: the backend requires `exp` (mint with
///   `backend/scripts/mint_dev_token.py`).
library;

class BuildConfigError extends Error {
  BuildConfigError(this.message);
  final String message;
  @override
  String toString() => 'BuildConfigError: $message';
}

class BuildConfig {
  const BuildConfig({
    required this.apiUrl,
    required this.devToken,
    required this.isPersonalBuild,
  });

  final Uri? apiUrl;
  final String devToken;
  final bool isPersonalBuild;

  bool get usesApi => apiUrl != null;

  /// Validates raw values. Throws [BuildConfigError] on an unsafe release build.
  static BuildConfig resolve({
    required bool isRelease,
    required String apiUrl,
    required String devToken,
    required String purpose,
    bool allowPersonal = false,
  }) {
    final personal = purpose == 'personal';
    if (purpose.isNotEmpty && !personal) {
      throw BuildConfigError('Unknown PTE_BUILD_PURPOSE "$purpose"');
    }
    if (personal && !allowPersonal) {
      throw BuildConfigError(
        'Personal builds must use lib/main_personal.dart as the entry point',
      );
    }
    final uri = apiUrl.isEmpty ? null : Uri.parse(apiUrl);
    if (uri != null && !(uri.isScheme('https') || uri.isScheme('http'))) {
      throw BuildConfigError('PTE_API_URL must be http(s)');
    }
    if (personal &&
        uri != null &&
        uri.isScheme('http') &&
        !isLocalNetworkHost(uri.host)) {
      throw BuildConfigError(
        'Personal builds may use plain HTTP only to a local-network host',
      );
    }
    if (isRelease && !personal) {
      if (devToken.isNotEmpty) {
        throw BuildConfigError(
          'PTE_DEV_TOKEN must not be compiled into a release build',
        );
      }
      if (uri != null && !uri.isScheme('https')) {
        throw BuildConfigError('Release builds must use an https PTE_API_URL');
      }
    }
    return BuildConfig(
      apiUrl: uri,
      devToken: devToken,
      isPersonalBuild: personal,
    );
  }
}

/// Loopback, RFC 1918 private, link-local (incl. iPhone hotspot 172.20.10.x,
/// which is inside 172.16/12) or mDNS `.local` names.
bool isLocalNetworkHost(String host) {
  final h = host.toLowerCase();
  if (h == 'localhost' || h.endsWith('.local')) return true;
  final parts = h.split('.');
  if (parts.length != 4) return false;
  final o = parts.map(int.tryParse).toList();
  if (o.any((x) => x == null || x < 0 || x > 255)) return false;
  final a = o[0]!, b = o[1]!;
  return a == 127 ||
      a == 10 ||
      (a == 172 && b >= 16 && b <= 31) ||
      (a == 192 && b == 168) ||
      (a == 169 && b == 254);
}
