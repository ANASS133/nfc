import 'dart:async';
import 'dart:math';

import 'package:annex/models/annexe_api_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/services/annexe_api_service.dart';
import 'package:annex/services/annexe_token_store.dart';
import 'package:flutter/foundation.dart';

/// Manages Annexe backend connectivity, mobile Bearer auth, password-change gate,
/// live territory/citizen/request operations, and planned CNIE-to-backend flows.
class AnnexeController extends ChangeNotifier {
  AnnexeController({AnnexeApiService? apiService, AnnexeTokenStore? tokenStore})
    : _api = apiService ?? AnnexeApiService(),
      _store = tokenStore ?? SecureAnnexeTokenStore();

  final AnnexeApiService _api;
  final AnnexeTokenStore _store;

  bool _isBusy = false;
  bool _connectionChecked = false;
  bool _isReachable = false;
  String? _connectionDetail;

  AnnexeUser? _currentUser;
  String? _sessionExpiresAt;
  bool _passwordChangeRequired = false;

  List<AnnexeOffice> _offices = const [];
  List<AnnexeQuartier> _quartiers = const [];
  AnnexeCitizen? _loadedCitizen;
  List<AnnexeCitizen> _searchResults = const [];
  String? _searchNextCursor;
  AnnexeVisit? _kioskVisit;
  List<AnnexeRequestItem> _unassignedRequests = const [];
  String? _unassignedNextCursor;

  String? _statusMessage;
  AnnexeProblem? _lastProblem;

  bool get isBusy => _isBusy;
  String get baseUrl => _api.baseUrl;
  bool get connectionChecked => _connectionChecked;
  bool get isReachable => _isReachable;
  String? get connectionDetail => _connectionDetail;

  AnnexeUser? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null;
  String? get sessionExpiresAt => _sessionExpiresAt;
  bool get mustChangePassword =>
      _passwordChangeRequired || (_currentUser?.mustChangePassword ?? false);

  List<AnnexeOffice> get offices => _offices;
  List<AnnexeQuartier> get quartiers => _quartiers;
  AnnexeCitizen? get loadedCitizen => _loadedCitizen;
  List<AnnexeCitizen> get searchResults => _searchResults;
  String? get searchNextCursor => _searchNextCursor;
  AnnexeVisit? get kioskVisit => _kioskVisit;
  List<AnnexeRequestItem> get unassignedRequests => _unassignedRequests;
  String? get unassignedNextCursor => _unassignedNextCursor;

  String? get statusMessage => _statusMessage;
  AnnexeProblem? get lastProblem => _lastProblem;

  /// Restores saved base URL and Keystore Bearer token on app startup.
  Future<void> initialize() async {
    final savedUrl = await _store.readBaseUrl();
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _api.baseUrl = savedUrl;
    }
    final savedToken = await _store.readToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      _api.bearerToken = savedToken;
      await refreshSession();
    }
    notifyListeners();
  }

  Future<void> updateBaseUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    _api.baseUrl = trimmed;
    await _store.writeBaseUrl(trimmed);
    _connectionChecked = false;
    _connectionDetail = null;
    notifyListeners();
  }

  Future<void> testConnection() async {
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      final result = await _api.testConnection();
      _connectionChecked = true;
      _isReachable = result.reachable;
      _connectionDetail = result.detail;
      if (result.currentUser != null) {
        _currentUser = result.currentUser;
        _passwordChangeRequired = result.currentUser!.mustChangePassword;
      }
      _statusMessage = result.detail;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      final res = await _api.login(username: username, password: password);
      _currentUser = res.user;
      _sessionExpiresAt = res.expiresAt;
      _passwordChangeRequired = res.user.mustChangePassword;
      _connectionChecked = true;
      _isReachable = true;
      if (res.token != null && res.token!.isNotEmpty) {
        await _store.writeToken(res.token!);
      }
      _statusMessage = _passwordChangeRequired
          ? 'Signed in as ${res.user.username}. Temporary password change required.'
          : 'Signed in as ${res.user.name} (${res.user.roles.join(', ')}).';
      if (!_passwordChangeRequired && !res.user.isGovernorOnly) {
        await _loadInitialRoleData();
      }
      return true;
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
      return false;
    } catch (error) {
      _statusMessage = 'Sign-in failed: $error';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> refreshSession() async {
    try {
      final user = await _api.getMe();
      _currentUser = user;
      _passwordChangeRequired = user.mustChangePassword;
      _connectionChecked = true;
      _isReachable = true;
      if (!_passwordChangeRequired && !user.isGovernorOnly) {
        await _loadInitialRoleData();
      }
    } on AnnexeProblem catch (problem) {
      if (problem.isNotSignedIn) {
        await _clearLocalSession();
      } else if (problem.isPasswordChangeRequired) {
        _passwordChangeRequired = true;
      }
      _lastProblem = problem;
    } catch (_) {
      // Offline or backend stopped; preserve token until explicitly signed out or 401.
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      await _api.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _passwordChangeRequired = false;
      // Re-fetch `me` to refresh user version & mustChangePassword flag.
      _currentUser = await _api.getMe();
      _statusMessage = 'Password updated. Other devices were signed out.';
      if (!_currentUser!.isGovernorOnly) {
        await _loadInitialRoleData();
      }
      return true;
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
      return false;
    } catch (error) {
      _statusMessage = 'Password change failed: $error';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _isBusy = true;
    notifyListeners();
    try {
      await _api.logout();
    } catch (_) {
      // Always clear local session even if server already expired the token.
    } finally {
      await _clearLocalSession();
      _statusMessage = 'Signed out.';
      _isBusy = false;
      notifyListeners();
    }
  }

  // --- LIVE: Territory ---

  Future<void> loadTerritory() async {
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      await _loadInitialRoleData();
      _statusMessage =
          'Loaded ${_offices.length} office(s) and ${_quartiers.length} quartier(s).';
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
    } catch (error) {
      _statusMessage = 'Failed to load territory: $error';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> _loadInitialRoleData() async {
    final user = _currentUser;
    if (user == null || user.isGovernorOnly) return;

    try {
      _offices = await _api.listOffices();
      final qPage = await _api.listQuartiers();
      _quartiers = qPage.items;
      if (user.isCaid) {
        final reqPage = await _api.listUnassignedRequests();
        _unassignedRequests = reqPage.items;
        _unassignedNextCursor = reqPage.nextCursor;
      }
    } on AnnexeProblem catch (problem) {
      if (problem.isPasswordChangeRequired) {
        _passwordChangeRequired = true;
      }
      rethrow;
    }
  }

  // --- LIVE: Citizen Fetch & Address Patch ---

  Future<void> loadCitizenById(String citizenId) async {
    if (citizenId.trim().isEmpty) return;
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      _loadedCitizen = await _api.getCitizen(citizenId);
      _statusMessage =
          'Loaded citizen ${_loadedCitizen!.id} (v${_loadedCitizen!.version}).';
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
    } catch (error) {
      _statusMessage = 'Failed to load citizen: $error';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> patchLoadedCitizenAddress({
    required String quartierId,
    String? addressFr,
    String? addressAr,
  }) async {
    final current = _loadedCitizen;
    if (current == null) return false;
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      final updated = await _api.updateCitizenAddress(
        id: current.id,
        version: current.version,
        address: AnnexeAddress(
          quartierId: quartierId,
          fr: addressFr,
          ar: addressAr,
        ),
      );
      _loadedCitizen = updated;
      _statusMessage =
          'Address updated for ${updated.id} (now v${updated.version}, office: ${updated.officeId}).';
      return true;
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
      if (problem.isVersionConflict) {
        // Per Handover README §6: on 409 changed, read again and show new data.
        try {
          _loadedCitizen = await _api.getCitizen(current.id);
        } catch (_) {}
      }
      return false;
    } catch (error) {
      _statusMessage = 'Address update failed: $error';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  // --- LIVE: Caïd Unassigned Requests ---

  Future<void> loadMoreUnassignedRequests() async {
    if (_unassignedNextCursor == null) return;
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      final page = await _api.listUnassignedRequests(
        cursor: _unassignedNextCursor,
      );
      _unassignedRequests = [..._unassignedRequests, ...page.items];
      _unassignedNextCursor = page.nextCursor;
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  // --- PLANNED (Contract 1.2.0): CNIE -> Kiosk / Citizen Registration & Search ---

  Future<void> searchCitizens(String query, {bool loadMore = false}) async {
    if (query.trim().length < 2) return;
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      final page = await _api.searchCitizens(
        query,
        cursor: loadMore ? _searchNextCursor : null,
      );
      _searchResults = loadMore
          ? [..._searchResults, ...page.items]
          : page.items;
      _searchNextCursor = page.nextCursor;
      _statusMessage = 'Found ${_searchResults.length} citizen(s).';
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
    } catch (error) {
      _statusMessage = 'Citizen search failed: $error';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Submits a scanned CNIE record to `POST /api/citizens` (reception/counter) or
  /// `POST /api/kiosk/citizens` (kiosk) — Contract 1.2.0 planned routes.
  Future<void> registerCitizenFromCnie({
    required CnieDocumentRecord record,
    required String quartierId,
    String? phone,
  }) async {
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      final draft = AnnexeCitizenDraft.fromCnieRecord(
        record,
        quartierId: quartierId,
        phone: phone,
      );
      if (_currentUser?.isKiosk == true) {
        _kioskVisit = await _api.kioskRegister(draft);
        _statusMessage =
            'Kiosk registration succeeded. Visit token expires at ${_kioskVisit!.expiresAt}.';
      } else {
        _loadedCitizen = await _api.createCitizen(draft);
        _statusMessage =
            'Registered citizen ${_loadedCitizen!.id} (${_loadedCitizen!.displayIdentityNumber}).';
      }
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
    } catch (error) {
      _statusMessage = 'Registration failed: $error';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Calls `POST /api/kiosk/lookup` using a scanned CNIE CIN (Contract 1.2.0 planned).
  Future<void> kioskLookupByCin(String cin) async {
    _isBusy = true;
    _lastProblem = null;
    notifyListeners();
    try {
      _kioskVisit = await _api.kioskLookup(cin);
      _statusMessage =
          'Kiosk lookup matched ${_kioskVisit!.name.fr.full}. Visit token expires at ${_kioskVisit!.expiresAt}.';
    } on AnnexeProblem catch (problem) {
      _handleProblem(problem);
    } catch (error) {
      _statusMessage = 'Kiosk lookup failed: $error';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Generates a random Idempotency-Key for `POST /api/kiosk/requests` (max 64 chars).
  static String generateIdempotencyKey() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  void _handleProblem(AnnexeProblem problem) {
    _lastProblem = problem;
    _statusMessage = problem.userMessage;
    if (problem.isNotSignedIn) {
      unawaited(_clearLocalSession());
    } else if (problem.isPasswordChangeRequired) {
      _passwordChangeRequired = true;
    }
  }

  Future<void> _clearLocalSession() async {
    _api.bearerToken = null;
    _currentUser = null;
    _sessionExpiresAt = null;
    _passwordChangeRequired = false;
    _offices = const [];
    _quartiers = const [];
    _loadedCitizen = null;
    _searchResults = const [];
    _searchNextCursor = null;
    _kioskVisit = null;
    _unassignedRequests = const [];
    _unassignedNextCursor = null;
    await _store.deleteToken();
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }
}
