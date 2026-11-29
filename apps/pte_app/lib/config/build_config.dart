/// Build-time configuration and its safety rules.
///
/// Values come from `--dart-define`:
///   PTE_API_URL        backend base URL (empty = offline sample bank)
///   PTE_DEV_TOKEN      development JWT (development only)
///   PTE_BUILD_PURPOSE  "personal" for the owner's own device build
///
/// Rules (decision D-17):
/// - Debug/profile builds may use a dev token and plain-HTTP URLs.
/// - **Release builds refuse a dev token and plain HTTP**, unless the build is
///   explicitly marked `PTE_BUILD_PURPOSE=personal` (the owner's own iPhone,
///   pointing at the owner's own Mac). Store/production builds never set it.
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
  }) {
    final personal = purpose == 'personal';
    if (purpose.isNotEmpty && !personal) {
      throw BuildConfigError('Unknown PTE_BUILD_PURPOSE "$purpose"');
    }
    final uri = apiUrl.isEmpty ? null : Uri.parse(apiUrl);
    if (uri != null && !(uri.isScheme('https') || uri.isScheme('http'))) {
      throw BuildConfigError('PTE_API_URL must be http(s)');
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
