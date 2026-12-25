import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction for persisting the mobile Bearer token and server base URL.
abstract interface class AnnexeTokenStore {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();

  Future<String?> readBaseUrl();
  Future<void> writeBaseUrl(String baseUrl);
}

/// Keystore/Keychain-backed token store using `flutter_secure_storage`
/// per Handover README §4 ("Keep the token in the Keychain or Keystore").
final class SecureAnnexeTokenStore implements AnnexeTokenStore {
  SecureAnnexeTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'annexe_mobile_bearer_token';
  static const _baseUrlKey = 'annexe_backend_base_url';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  @override
  Future<void> deleteToken() async {
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  @override
  Future<String?> readBaseUrl() async {
    try {
      return await _storage.read(key: _baseUrlKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeBaseUrl(String baseUrl) async {
    await _storage.write(key: _baseUrlKey, value: baseUrl);
  }
}

/// Volatile in-memory token store for unit and widget testing.
final class MemoryAnnexeTokenStore implements AnnexeTokenStore {
  String? _token;
  String? _baseUrl;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async => _token = token;

  @override
  Future<void> deleteToken() async => _token = null;

  @override
  Future<String?> readBaseUrl() async => _baseUrl;

  @override
  Future<void> writeBaseUrl(String baseUrl) async => _baseUrl = baseUrl;
}
