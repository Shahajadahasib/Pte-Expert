import 'package:http/http.dart' as http;

/// Sends an authenticated request without following redirects (D-17a).
///
/// The bearer token is attached to this exact URL only. A redirect could
/// forward the Authorization header to another host (or downgrade to plain
/// HTTP), so any 3xx is treated as an error. Error messages never include
/// the token or the redirect target.
Future<http.Response> sendAuthorized(
  http.Client client,
  String method,
  Uri url, {
  required String token,
  Map<String, String> headers = const {},
  String? body,
}) async {
  final req = http.Request(method, url)
    ..followRedirects = false
    ..headers.addAll({'Authorization': 'Bearer $token', ...headers});
  if (body != null) req.body = body;
  final res = await http.Response.fromStream(await client.send(req));
  if (res.statusCode >= 300 && res.statusCode < 400) {
    throw RedirectRefused(res.statusCode);
  }
  return res;
}

class RedirectRefused implements Exception {
  RedirectRefused(this.statusCode);
  final int statusCode;
  @override
  String toString() =>
      'RedirectRefused($statusCode): the server answered with a redirect; '
      'credentials are not forwarded. Check PTE_API_URL.';
}
