import 'package:http/http.dart' as http;

import 'auth_service.dart';

/// GET an /api endpoint with the session's Bearer token (every /api route except login needs it).
/// A 401 means the token is no longer valid, so the session ends and the app returns to login.
Future<http.Response> apiGet(Uri uri) async {
  final token = AuthService.instance.currentToken;
  final res = await http.get(uri, headers: AuthService.instance.authHeaders());
  if (res.statusCode == 401) AuthService.instance.expireSession(token);
  return res;
}
