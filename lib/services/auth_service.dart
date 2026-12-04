import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/api_config.dart';

class AuthUser {
  final String username;
  final String firstname;
  final String lastname;
  final int userId;
  final int permissions;
  final String role;

  const AuthUser({
    required this.username,
    required this.firstname,
    required this.lastname,
    required this.userId,
    required this.permissions,
    this.role = 'User',
  });

  String get displayName {
    if (firstname.isNotEmpty || lastname.isNotEmpty) {
      return '$firstname $lastname'.trim();
    }
    return username;
  }
}

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _keyToken = 'auth_token';
  static const _keyUser = 'auth_user';
  static const _keyRememberMe = 'remember_me';
  static const _keySavedUsername = 'saved_username';
  static const _keySavedPassword = 'saved_password';
  static const _keyFingerprintEnabled = 'fingerprint_enabled';
  static const _keyNotificationsEnabled = 'notifications_enabled';

  /// Password for fingerprint login lives only here (Android Keystore-encrypted), never in
  /// SharedPreferences (plaintext file / browser localStorage). Not used on web.
  static final FlutterSecureStorage _secure = FlutterSecureStorage();

  /// Token in memory only so that when app is killed, session is expired (back to login + fingerprint).
  String? _token;

  final StreamController<void> _sessionExpired = StreamController<void>.broadcast();

  /// Fires when the server rejects the current token (401), so the UI can return to login.
  Stream<void> get onSessionExpired => _sessionExpired.stream;

  /// Returns current token or null. Not persisted — session expires when app process is killed.
  Future<String?> getToken() async {
    return _token;
  }

  String? get currentToken => _token;

  /// Authorization header for /api calls; empty when not logged in.
  Map<String, String> authHeaders() {
    final token = _token;
    if (token == null || token.isEmpty) return <String, String>{};
    return {'Authorization': 'Bearer $token'};
  }

  /// Ends the session after a 401. [usedToken] is the token the failed request sent, so a stale
  /// response cannot end a newer session.
  void expireSession(String? usedToken) {
    if (_token == null || _token != usedToken) return;
    _token = null;
    _sessionExpired.add(null);
  }

  /// Returns stored user or null.
  Future<AuthUser?> getStoredUser() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_keyUser);
    if (json == null || json.isEmpty) return null;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(json) as Map);
      return AuthUser(
        username: map['username']?.toString() ?? '',
        firstname: map['firstname']?.toString() ?? '',
        lastname: map['lastname']?.toString() ?? '',
        userId: _int(map['user_id']),
        permissions: _int(map['permissions']),
        role: map['role']?.toString().trim() ?? 'User',
      );
    } catch (_) {
      return null;
    }
  }

  /// Login with username and password. On success saves token and user, returns AuthUser.
  Future<AuthUser?> login({required String username, required String password}) async {
    try {
      final res = await http.post(
        Uri.parse(loginApiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username.trim(), 'password': password}),
      );
      final json = _parseJson(res.body);
      if (json == null) return null;
      final success = json['success'] == true;
      if (!success) return null;
      final token = json['token']?.toString();
      final userMap = json['user'];
      if (token == null || token.isEmpty || userMap is! Map) return null;
      final user = AuthUser(
        username: (userMap['username'] ?? '').toString(),
        firstname: (userMap['firstname'] ?? '').toString(),
        lastname: (userMap['lastname'] ?? '').toString(),
        userId: _int(userMap['user_id']),
        permissions: _int(userMap['permissions']),
        role: (userMap['role']?.toString() ?? '').trim().isEmpty ? 'User' : (userMap['role']?.toString() ?? 'User').trim(),
      );
      _token = token;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUser, jsonEncode({
        'username': user.username,
        'firstname': user.firstname,
        'lastname': user.lastname,
        'user_id': user.userId,
        'permissions': user.permissions,
        'role': user.role,
      }));
      return user;
    } catch (_) {
      return null;
    }
  }

  /// Clear stored auth (logout).
  Future<void> logout() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUser);
  }

  /// Save login (remember me). The username goes to SharedPreferences. The password is kept only
  /// when [storePassword] is true (fingerprint login on), only off web, and only in secure storage.
  Future<void> saveRememberMe({
    required String username,
    required String password,
    bool storePassword = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRememberMe, true);
    await prefs.setString(_keySavedUsername, username);
    await prefs.remove(_keySavedPassword);
    if (storePassword && !kIsWeb) {
      await _writeSecurePassword(password);
    } else {
      await _deleteSecurePassword();
    }
  }

  /// Clear saved login. Call when user unchecks Remember me or logs in with Remember me off.
  Future<void> clearRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRememberMe, false);
    await prefs.remove(_keySavedUsername);
    await prefs.remove(_keySavedPassword);
    await _deleteSecurePassword();
    await clearFingerprintEnabled();
  }

  /// Whether "Remember me" was last enabled.
  Future<bool> getRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyRememberMe) ?? false;
  }

  /// Saved username when Remember me was on. Empty if none.
  Future<String> getSavedUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keySavedUsername) ?? '';
  }

  /// Password saved for fingerprint login (secure storage, never on web). Empty if none.
  /// Read it only to log in after a successful biometric check; never to prefill a field.
  Future<String> getSavedPassword() async {
    await _migrateLegacyPassword();
    if (kIsWeb) return '';
    try {
      return await _secure.read(key: _keySavedPassword) ?? '';
    } catch (_) {
      // Unreadable (e.g. Keystore key lost after a restore): drop it, the user types the password.
      await _deleteSecurePassword();
      return '';
    }
  }

  Future<void> _writeSecurePassword(String password) async {
    try {
      await _secure.write(key: _keySavedPassword, value: password);
    } catch (_) {}
  }

  Future<void> _deleteSecurePassword() async {
    if (kIsWeb) return;
    try {
      await _secure.delete(key: _keySavedPassword);
    } catch (_) {}
  }

  Future<void>? _migration;

  /// Older versions kept the password in plaintext SharedPreferences (localStorage on web).
  /// Move it to secure storage when fingerprint login is on (not web); always delete the plaintext copy.
  Future<void> _migrateLegacyPassword() => _migration ??= () async {
        try {
          final prefs = await SharedPreferences.getInstance();
          final legacy = prefs.getString(_keySavedPassword);
          if (legacy == null) return;
          final fingerprintOn = prefs.getBool(_keyFingerprintEnabled) ?? false;
          if (legacy.isNotEmpty && fingerprintOn && !kIsWeb) {
            await _writeSecurePassword(legacy);
          }
          await prefs.remove(_keySavedPassword);
        } catch (_) {}
      }();

  /// Whether fingerprint login was enabled by the user.
  Future<bool> getFingerprintEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyFingerprintEnabled) ?? false;
  }

  /// Enable or disable fingerprint login. Only meaningful when Remember me has credentials saved.
  Future<void> setFingerprintEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyFingerprintEnabled, enabled);
  }

  /// Clear fingerprint preference (e.g. when clearing remember me).
  Future<void> clearFingerprintEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyFingerprintEnabled);
  }

  /// Whether the user wants to receive notifications. Defaults to true.
  Future<bool> getNotificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyNotificationsEnabled) ?? true;
  }

  /// Enable or disable receiving notifications (toasts, etc.).
  Future<void> setNotificationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyNotificationsEnabled, enabled);
  }

  int _int(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  Map<String, dynamic>? _parseJson(String body) {
    try {
      if (body.isEmpty) return null;
      return Map<String, dynamic>.from(jsonDecode(body) as Map);
    } catch (_) {
      return null;
    }
  }
}
