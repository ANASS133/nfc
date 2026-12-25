import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:annex/models/annexe_api_models.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Annexe Administrative Backend HTTP client (OpenAPI Contract 1.2.0).
///
/// Security guarantees per Handover README §1 & §4:
/// - Loads `assets/certs/annexe-ca.crt` into Dart's `SecurityContext` so TLS
///   verification strictly validates against the private Annexe development CA.
/// - Never disables certificate checks (`badCertificateCallback` is NOT bypassed).
/// - Sends `Authorization: Bearer <token>` obtained via `client: "mobile"`.
class AnnexeApiService {
  AnnexeApiService({
    String baseUrl = defaultBaseUrl,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 15),
  }) : _baseUrl = _normalizeBaseUrl(baseUrl),
       _injectedClient = httpClient;

  /// Default handover server address on the local network (Handover README).
  static const String defaultBaseUrl = 'https://172.16.20.45:8443';
  static const String contractVersion = '1.2.0';
  static const String caAssetPath = 'assets/certs/annexe-ca.crt';

  String _baseUrl;
  String? bearerToken;
  final http.Client? _injectedClient;
  http.Client? _managedClient;
  final Duration timeout;
  bool _caLoaded = false;

  String get baseUrl => _baseUrl;
  bool get isCaCertificateLoaded => _caLoaded || _injectedClient != null;

  set baseUrl(String value) {
    _baseUrl = _normalizeBaseUrl(value);
  }

  /// Lazily constructs an `IOClient` trusting system CAs + bundled `annexe-ca.crt`.
  Future<http.Client> _client() async {
    if (_injectedClient != null) return _injectedClient;
    if (_managedClient != null) return _managedClient!;

    final context = SecurityContext(withTrustedRoots: true);
    final certData = await rootBundle.load(caAssetPath);
    context.setTrustedCertificatesBytes(certData.buffer.asUint8List());
    _caLoaded = true;

    final ioHttp = HttpClient(context: context)..connectionTimeout = timeout;
    _managedClient = IOClient(ioHttp);
    return _managedClient!;
  }

  /// Tests TLS & network connectivity per Handover README §2 (`GET /api/auth/me`).
  ///
  /// Both HTTP 200 (signed in) and HTTP 401 `not_signed_in` prove that the
  /// backend is reachable and the private CA certificate validated cleanly.
  Future<({bool reachable, String detail, AnnexeUser? currentUser})>
  testConnection() async {
    try {
      final user = await getMe();
      return (
        reachable: true,
        detail:
            'Connected over verified TLS to $_baseUrl (signed in as ${user.username}).',
        currentUser: user,
      );
    } on AnnexeProblem catch (problem) {
      if (problem.isNotSignedIn) {
        return (
          reachable: true,
          detail:
              'Connected over verified TLS to $_baseUrl (HTTP 401 not_signed_in — expected when signed out).',
          currentUser: null,
        );
      }
      if (problem.isPasswordChangeRequired) {
        return (
          reachable: true,
          detail:
              'Connected over verified TLS to $_baseUrl (temporary password change required).',
          currentUser: null,
        );
      }
      return (
        reachable: true,
        detail: 'Server reached at $_baseUrl: ${problem.userMessage}',
        currentUser: null,
      );
    } on HandshakeException catch (error) {
      return (
        reachable: false,
        detail:
            'TLS certificate verification failed (${error.message}). Verify annexe-ca.crt matches the server CA.',
        currentUser: null,
      );
    } on SocketException catch (error) {
      return (
        reachable: false,
        detail:
            'Cannot reach $_baseUrl (${error.message}). Confirm you are on the same network and the backend is running.',
        currentUser: null,
      );
    } on TimeoutException {
      return (
        reachable: false,
        detail:
            'Connection to $_baseUrl timed out. Check network/VPN and server IP.',
        currentUser: null,
      );
    }
  }

  // --- LIVE: Auth ---

  /// `POST /api/auth/login` with `client: "mobile"` (returns Bearer token).
  Future<AnnexeLoginResult> login({
    required String username,
    required String password,
  }) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/api/auth/login',
      body: {
        'username': username.trim(),
        'password': password,
        'client': 'mobile',
      },
      authenticated: false,
    );
    final result = AnnexeLoginResult.fromJson(json);
    if (result.token != null && result.token!.isNotEmpty) {
      bearerToken = result.token;
    }
    return result;
  }

  /// `GET /api/auth/me`
  Future<AnnexeUser> getMe() async {
    final json = await _sendJson(method: 'GET', path: '/api/auth/me');
    return AnnexeUser.fromJson(json);
  }

  /// `PUT /api/auth/password` (required when `mustChangePassword` is true).
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _sendNoContent(
      method: 'PUT',
      path: '/api/auth/password',
      body: {'current': currentPassword, 'new': newPassword},
    );
  }

  /// `POST /api/auth/logout`
  Future<void> logout() async {
    try {
      await _sendNoContent(method: 'POST', path: '/api/auth/logout');
    } finally {
      bearerToken = null;
    }
  }

  // --- LIVE: Territory ---

  /// `GET /api/territory/offices`
  Future<List<AnnexeOffice>> listOffices() async {
    final json = await _sendJson(method: 'GET', path: '/api/territory/offices');
    final items = (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => AnnexeOffice.fromJson(m.cast<String, dynamic>()))
        .toList(growable: false);
    return items;
  }

  /// `GET /api/territory/quartiers` (supports opaque cursor pagination).
  Future<AnnexePaginatedList<AnnexeQuartier>> listQuartiers({
    String? officeId,
    String? cursor,
  }) async {
    final query = <String, String>{
      if (officeId != null && officeId.isNotEmpty) 'officeId': officeId,
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
    };
    final json = await _sendJson(
      method: 'GET',
      path: '/api/territory/quartiers',
      queryParameters: query.isEmpty ? null : query,
    );
    final items = (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => AnnexeQuartier.fromJson(m.cast<String, dynamic>()))
        .toList(growable: false);
    return AnnexePaginatedList(
      items: items,
      nextCursor: json['nextCursor']?.toString(),
    );
  }

  // --- LIVE: Citizens (reception & counter roles) ---

  /// `GET /api/citizens/{id}` (live: e.g., `citizen-1`, `citizen-2`, `citizen-3`).
  Future<AnnexeCitizen> getCitizen(String id) async {
    final encoded = Uri.encodeComponent(id.trim());
    final json = await _sendJson(method: 'GET', path: '/api/citizens/$encoded');
    return AnnexeCitizen.fromJson(json);
  }

  /// `PATCH /api/citizens/{id}` (live: updates address with optimistic `version`).
  Future<AnnexeCitizen> updateCitizenAddress({
    required String id,
    required int version,
    required AnnexeAddress address,
  }) async {
    final encoded = Uri.encodeComponent(id.trim());
    final json = await _sendJson(
      method: 'PATCH',
      path: '/api/citizens/$encoded',
      body: {'version': version, 'address': address.toJson()},
    );
    return AnnexeCitizen.fromJson(json);
  }

  // --- LIVE: Caïd Unassigned Requests ---

  /// `GET /api/requests/unassigned` (live for `caid` role).
  Future<AnnexePaginatedList<AnnexeRequestItem>> listUnassignedRequests({
    String? cursor,
  }) async {
    final json = await _sendJson(
      method: 'GET',
      path: '/api/requests/unassigned',
      queryParameters: cursor != null && cursor.isNotEmpty
          ? {'cursor': cursor}
          : null,
    );
    final items = (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => AnnexeRequestItem.fromJson(m.cast<String, dynamic>()))
        .toList(growable: false);
    return AnnexePaginatedList(
      items: items,
      nextCursor: json['nextCursor']?.toString(),
    );
  }

  // --- PLANNED (Contract 1.2.0 — works against Prism mock, returns 501 on current live server) ---

  /// `GET /api/citizens?q=...` (planned, roles: reception, counter).
  Future<AnnexePaginatedList<AnnexeCitizen>> searchCitizens(
    String query, {
    String? cursor,
  }) async {
    final json = await _sendJson(
      method: 'GET',
      path: '/api/citizens',
      queryParameters: {
        'q': query.trim(),
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      },
    );
    final items = (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => AnnexeCitizen.fromJson(m.cast<String, dynamic>()))
        .toList(growable: false);
    return AnnexePaginatedList(
      items: items,
      nextCursor: json['nextCursor']?.toString(),
    );
  }

  /// `POST /api/citizens` (planned, roles: reception, counter).
  Future<AnnexeCitizen> createCitizen(AnnexeCitizenDraft draft) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/api/citizens',
      body: draft.toJson(),
    );
    return AnnexeCitizen.fromJson(json);
  }

  /// `POST /api/kiosk/lookup` (planned, role: kiosk).
  Future<AnnexeVisit> kioskLookup(String cin) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/api/kiosk/lookup',
      body: {'cin': cin.trim()},
    );
    return AnnexeVisit.fromJson(json);
  }

  /// `POST /api/kiosk/citizens` (planned, role: kiosk).
  Future<AnnexeVisit> kioskRegister(AnnexeCitizenDraft draft) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/api/kiosk/citizens',
      body: draft.toJson(),
    );
    return AnnexeVisit.fromJson(json);
  }

  /// `POST /api/kiosk/requests` (planned, role: kiosk, with Idempotency-Key).
  Future<int> kioskCreateRequest({
    required String typeId,
    required String language,
    required String visitToken,
    required String idempotencyKey,
    String? purpose,
  }) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/api/kiosk/requests',
      extraHeaders: {'Idempotency-Key': idempotencyKey},
      body: {
        'typeId': typeId,
        'language': language,
        'visitToken': visitToken,
        if (purpose != null && purpose.trim().isNotEmpty)
          'purpose': purpose.trim(),
      },
    );
    return (json['id'] as num?)?.toInt() ?? 0;
  }

  /// `GET /api/certificate-types` (planned, all roles except governor).
  Future<List<AnnexeCertificateType>> listCertificateTypes() async {
    final json = await _sendJson(method: 'GET', path: '/api/certificate-types');
    return (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => AnnexeCertificateType.fromJson(m.cast<String, dynamic>()))
        .toList(growable: false);
  }

  /// `POST /api/files` (`multipart/form-data`, planned, purpose: `portrait` or `document`).
  Future<List<({String id, String status})>> uploadFile({
    required Uint8List bytes,
    required String filename,
    required String purpose,
  }) async {
    final client = await _client();
    final uri = _buildUri('/api/files');
    final request = http.MultipartRequest('POST', uri)
      ..fields['purpose'] = purpose
      ..files.add(
        http.MultipartFile.fromBytes('files', bytes, filename: filename),
      );
    if (bearerToken != null && bearerToken!.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $bearerToken';
    }
    request.headers['Accept'] = 'application/json, application/problem+json';

    final streamed = await client.send(request).timeout(timeout);
    final response = await http.Response.fromStream(streamed);
    final data = _decodeResponse(response);
    final items = (data['items'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (m) => (
            id: m['id']?.toString() ?? '',
            status: m['status']?.toString() ?? 'processing',
          ),
        )
        .toList(growable: false);
    return items;
  }

  // --- Low-level HTTP helpers ---

  Future<Map<String, dynamic>> _sendJson({
    required String method,
    required String path,
    Map<String, String>? queryParameters,
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
    bool authenticated = true,
  }) async {
    final response = await _send(
      method: method,
      path: path,
      queryParameters: queryParameters,
      body: body,
      extraHeaders: extraHeaders,
      authenticated: authenticated,
    );
    return _decodeResponse(response);
  }

  Future<void> _sendNoContent({
    required String method,
    required String path,
    Map<String, dynamic>? body,
  }) async {
    final response = await _send(method: method, path: path, body: body);
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    _decodeResponse(response);
  }

  Future<http.Response> _send({
    required String method,
    required String path,
    Map<String, String>? queryParameters,
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
    bool authenticated = true,
  }) async {
    final client = await _client();
    final uri = _buildUri(path, queryParameters: queryParameters);
    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json, application/problem+json';
    if (authenticated && bearerToken != null && bearerToken!.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $bearerToken';
    }
    if (extraHeaders != null) {
      request.headers.addAll(extraHeaders);
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final streamed = await client.send(request).timeout(timeout);
    return http.Response.fromStream(streamed);
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    final status = response.statusCode;
    final retryAfter = int.tryParse(response.headers['retry-after'] ?? '');

    if (status >= 200 && status < 300) {
      if (response.bodyBytes.isEmpty) return const {};
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
      return {'data': decoded};
    }

    if ((status == 502 || status == 503 || status == 504) &&
        response.bodyBytes.isEmpty) {
      throw AnnexeProblem(
        status: status,
        code: 'service_unavailable',
        title: 'Service Unavailable',
        retryAfterSeconds: retryAfter,
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        throw AnnexeProblem.fromJson(
          decoded,
          fallbackStatus: status,
          retryAfterSeconds: retryAfter,
        );
      }
    } on FormatException {
      // Non-JSON error body
    }

    throw AnnexeProblem(
      status: status,
      code: status == 501 ? 'not_implemented' : 'http_$status',
      title: 'HTTP $status',
      detail: response.body.isEmpty ? null : response.body,
      retryAfterSeconds: retryAfter,
    );
  }

  Uri _buildUri(String path, {Map<String, String>? queryParameters}) {
    final base = Uri.parse(_baseUrl);
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return base.replace(
      path: '${base.path.replaceAll(RegExp(r'/$'), '')}$normalizedPath',
      queryParameters: queryParameters,
    );
  }

  static String _normalizeBaseUrl(String raw) =>
      raw.trim().replaceAll(RegExp(r'/+$'), '');

  void dispose() {
    _managedClient?.close();
    _managedClient = null;
  }
}
