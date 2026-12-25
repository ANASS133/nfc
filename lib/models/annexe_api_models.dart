import 'package:annex/models/cnie_ocr_models.dart';

/// RFC 7807 `application/problem+json` error structure from Contract 1.2.0.
///
/// Translates `code` (not `title`) and preserves `requestId`, `fields`, `params`,
/// and `Retry-After` seconds per Handover README §6.
final class AnnexeProblem implements Exception {
  const AnnexeProblem({
    required this.status,
    required this.code,
    required this.title,
    this.detail,
    this.fields = const {},
    this.params = const {},
    this.requestId,
    this.retryAfterSeconds,
  });

  factory AnnexeProblem.fromJson(
    Map<String, dynamic> json, {
    int? fallbackStatus,
    int? retryAfterSeconds,
  }) {
    final rawFields = json['fields'];
    final fields = <String, String>{};
    if (rawFields is Map) {
      for (final entry in rawFields.entries) {
        fields[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }

    final rawParams = json['params'];
    final params = <String, String>{};
    if (rawParams is Map) {
      for (final entry in rawParams.entries) {
        params[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }

    return AnnexeProblem(
      status: (json['status'] as num?)?.toInt() ?? fallbackStatus ?? 500,
      code: json['code']?.toString() ?? 'unknown_error',
      title: json['title']?.toString() ?? 'Error',
      detail: json['detail']?.toString(),
      fields: Map.unmodifiable(fields),
      params: Map.unmodifiable(params),
      requestId: json['requestId']?.toString(),
      retryAfterSeconds: retryAfterSeconds,
    );
  }

  final int status;
  final String code;
  final String title;
  final String? detail;
  final Map<String, String> fields;
  final Map<String, String> params;
  final String? requestId;
  final int? retryAfterSeconds;

  bool get isNotSignedIn => status == 401 && code == 'not_signed_in';
  bool get isPasswordChangeRequired =>
      status == 403 && code == 'password_change_required';
  bool get isVersionConflict =>
      status == 409 && (code == 'version_conflict' || code == 'changed');
  bool get isNotImplemented => status == 501 || code == 'not_implemented';

  /// Translates stable API error `code` (plus `fields`/`params`) into user-facing text.
  String get userMessage {
    final base = switch (code) {
      'not_signed_in' =>
        'Your session is not signed in or has expired. Please sign in.',
      'bad_login' => 'Incorrect username or password.',
      'temporary_password_expired' => 'Your temporary password has expired. Ask an administrator for a new one.',
      'password_change_required' =>
        'You must change your temporary password before continuing.',
      'forbidden' =>
        'Your account role does not have permission for this action.',
      'cross_site' => 'Request rejected (cross_site). Check server Host header / proxy configuration.',
      'changed' || 'version_conflict' => 'This record was modified elsewhere. Reload the latest version and try again.',
      'duplicate_cin' => 'A citizen with this CIN is already registered.',
      'governor_conversion' =>
        'Cannot convert this account to or from the governor role.',
      'outside_annexe' => _outsideAnnexeMessage(),
      'visit_expired' =>
        'The 5-minute kiosk visit token expired. Look up the citizen again.',
      'invalid_fields' => _invalidFieldsMessage(),
      'too_many_attempts' =>
        retryAfterSeconds != null
            ? 'Too many failed attempts. Wait $retryAfterSeconds seconds before retrying.'
            : 'Too many failed attempts. Please wait before retrying.',
      'not_found' => 'The requested record was not found.',
      'not_implemented' => 'This route is planned in Contract 1.2.0 and not yet live on this backend (HTTP 501). Use the Prism mock or wait for the next backend release.',
      'bad_json' => 'Malformed JSON payload sent to server.',
      'too_large' => 'Request or file exceeds the maximum allowed size.',
      'service_unavailable' =>
        'The backend service is temporarily unavailable. Please retry.',
      _ => 'Server returned error "$code" (HTTP $status).',
    };

    if (requestId != null && requestId!.isNotEmpty) {
      return '$base (Request ID: $requestId)';
    }
    return base;
  }

  String _outsideAnnexeMessage() {
    final officeFr = params['officeFr'];
    final officeAr = params['officeAr'];
    final officeId = params['officeId'];
    final target = [
      if (officeFr != null && officeFr.isNotEmpty) officeFr,
      if (officeAr != null && officeAr.isNotEmpty) officeAr,
      if (officeId != null && officeId.isNotEmpty) '($officeId)',
    ].join(' / ');
    return target.isEmpty
        ? 'This citizen belongs to another annexe.'
        : 'This citizen belongs to another annexe: $target.';
  }

  String _invalidFieldsMessage() {
    if (fields.isEmpty) return 'One or more submitted fields are invalid.';
    final summary = fields.entries
        .map((e) => '${e.key}: ${_translateFieldReason(e.value)}')
        .join(', ');
    return 'Invalid fields — $summary.';
  }

  static String _translateFieldReason(String reason) => switch (reason) {
    'required' => 'required',
    'format' => 'invalid format',
    'wrong' => 'incorrect value',
    'too_short' => 'too short (minimum 10 characters)',
    'too_long' => 'too long',
    'same' => 'must differ from current password',
    'unknown' => 'unknown reference',
    'governor_alone' => 'governor role cannot be combined with other roles',
    'not_allowed' => 'not allowed for this role',
    _ => reason,
  };

  @override
  String toString() => 'AnnexeProblem($status, $code): $userMessage';
}

/// Bilingual label (`ar`, `fr`).
final class AnnexeLabel {
  const AnnexeLabel({required this.ar, required this.fr});

  factory AnnexeLabel.fromJson(Map<String, dynamic> json) => AnnexeLabel(
    ar: json['ar']?.toString() ?? '',
    fr: json['fr']?.toString() ?? '',
  );

  final String ar;
  final String fr;

  Map<String, dynamic> toJson() => {'ar': ar, 'fr': fr};

  String get display =>
      fr.isNotEmpty && ar.isNotEmpty ? '$fr / $ar' : (fr.isNotEmpty ? fr : ar);
}

final class AnnexePersonName {
  const AnnexePersonName({required this.first, required this.last});

  factory AnnexePersonName.fromJson(Map<String, dynamic> json) =>
      AnnexePersonName(
        first: json['first']?.toString() ?? '',
        last: json['last']?.toString() ?? '',
      );

  final String first;
  final String last;

  Map<String, dynamic> toJson() => {'first': first, 'last': last};

  String get full => '$first $last'.trim();
}

final class AnnexeName {
  const AnnexeName({required this.ar, required this.fr});

  factory AnnexeName.fromJson(Map<String, dynamic> json) => AnnexeName(
    ar: AnnexePersonName.fromJson(
      (json['ar'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    fr: AnnexePersonName.fromJson(
      (json['fr'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
  );

  final AnnexePersonName ar;
  final AnnexePersonName fr;

  Map<String, dynamic> toJson() => {'ar': ar.toJson(), 'fr': fr.toJson()};
}

final class AnnexeBirth {
  const AnnexeBirth({required this.date, required this.place});

  factory AnnexeBirth.fromJson(Map<String, dynamic> json) => AnnexeBirth(
    date: json['date']?.toString() ?? '',
    place: json['place']?.toString() ?? '',
  );

  final String date;
  final String place;

  Map<String, dynamic> toJson() => {'date': date, 'place': place};
}

final class AnnexeAddress {
  const AnnexeAddress({required this.quartierId, this.ar, this.fr});

  factory AnnexeAddress.fromJson(Map<String, dynamic> json) => AnnexeAddress(
    quartierId: json['quartierId']?.toString() ?? '',
    ar: json['ar']?.toString(),
    fr: json['fr']?.toString(),
  );

  final String quartierId;
  final String? ar;
  final String? fr;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'quartierId': quartierId,
    if (ar != null && ar!.trim().isNotEmpty) 'ar': ar!.trim(),
    if (fr != null && fr!.trim().isNotEmpty) 'fr': fr!.trim(),
  };
}

/// Signed-in user returned by `POST /api/auth/login` and `GET /api/auth/me`.
final class AnnexeUser {
  const AnnexeUser({
    required this.id,
    required this.username,
    required this.name,
    required this.roles,
    required this.quartierIds,
    required this.sectorIds,
    required this.active,
    required this.version,
    required this.mustChangePassword,
    this.officeId,
  });

  factory AnnexeUser.fromJson(Map<String, dynamic> json) => AnnexeUser(
    id: json['id']?.toString() ?? '',
    username: json['username']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    roles: List.unmodifiable(
      (json['roles'] as List? ?? const []).map((e) => e.toString()),
    ),
    officeId: json['officeId']?.toString(),
    quartierIds: List.unmodifiable(
      (json['quartierIds'] as List? ?? const []).map((e) => e.toString()),
    ),
    sectorIds: List.unmodifiable(
      (json['sectorIds'] as List? ?? const []).map((e) => e.toString()),
    ),
    active: json['active'] as bool? ?? true,
    version: (json['version'] as num?)?.toInt() ?? 0,
    mustChangePassword: json['mustChangePassword'] as bool? ?? false,
  );

  final String id;
  final String username;
  final String name;
  final List<String> roles;
  final String? officeId;
  final List<String> quartierIds;
  final List<String> sectorIds;
  final bool active;
  final int version;
  final bool mustChangePassword;

  bool hasRole(String role) => roles.contains(role);
  bool get isGovernorOnly => roles.length == 1 && roles.first == 'governor';
  bool get canReadOrEditCitizens => hasRole('reception') || hasRole('counter');
  bool get isKiosk => hasRole('kiosk');
  bool get isCaid => hasRole('caid');
  bool get isAdmin => hasRole('admin');
}

final class AnnexeLoginResult {
  const AnnexeLoginResult({
    required this.user,
    required this.expiresAt,
    this.token,
  });

  factory AnnexeLoginResult.fromJson(Map<String, dynamic> json) =>
      AnnexeLoginResult(
        user: AnnexeUser.fromJson(
          (json['user'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        expiresAt: json['expiresAt']?.toString() ?? '',
        token: json['token']?.toString(),
      );

  final AnnexeUser user;
  final String expiresAt;
  final String? token;
}

final class AnnexeOffice {
  const AnnexeOffice({
    required this.id,
    required this.name,
    required this.version,
  });

  factory AnnexeOffice.fromJson(Map<String, dynamic> json) => AnnexeOffice(
    id: json['id']?.toString() ?? '',
    name: AnnexeLabel.fromJson(
      (json['name'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    version: (json['version'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final AnnexeLabel name;
  final int version;
}

final class AnnexeQuartier {
  const AnnexeQuartier({
    required this.id,
    required this.officeId,
    required this.name,
    required this.covered,
    this.active,
    this.version,
  });

  factory AnnexeQuartier.fromJson(Map<String, dynamic> json) => AnnexeQuartier(
    id: json['id']?.toString() ?? '',
    officeId: json['officeId']?.toString() ?? '',
    name: AnnexeLabel.fromJson(
      (json['name'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    covered: json['covered'] as bool? ?? false,
    active: json['active'] as bool?,
    version: (json['version'] as num?)?.toInt(),
  );

  final String id;
  final String officeId;
  final AnnexeLabel name;
  final bool covered;
  final bool? active;
  final int? version;
}

/// Citizen record returned by `GET /api/citizens/{id}`, `PATCH /api/citizens/{id}`, etc.
///
/// Treats `cin` as optional per Contract 1.0.0+ and supports `idType` / `idNumber` per 1.2.0.
final class AnnexeCitizen {
  const AnnexeCitizen({
    required this.id,
    required this.name,
    required this.birth,
    required this.gender,
    required this.address,
    required this.officeId,
    required this.source,
    required this.version,
    this.cin,
    this.idType,
    this.idNumber,
    this.phone,
    this.photoFileId,
  });

  factory AnnexeCitizen.fromJson(Map<String, dynamic> json) => AnnexeCitizen(
    id: json['id']?.toString() ?? '',
    cin: json['cin']?.toString(),
    idType: json['idType']?.toString(),
    idNumber: json['idNumber']?.toString(),
    name: AnnexeName.fromJson(
      (json['name'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    birth: AnnexeBirth.fromJson(
      (json['birth'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    gender: json['gender']?.toString() ?? '',
    phone: json['phone']?.toString(),
    address: AnnexeAddress.fromJson(
      (json['address'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    photoFileId: json['photoFileId']?.toString(),
    officeId: json['officeId']?.toString() ?? '',
    source: json['source']?.toString() ?? '',
    version: (json['version'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String? cin;
  final String? idType;
  final String? idNumber;
  final AnnexeName name;
  final AnnexeBirth birth;
  final String gender;
  final String? phone;
  final AnnexeAddress address;
  final String? photoFileId;
  final String officeId;
  final String source;
  final int version;

  /// Label for the citizen's identity number per Changelog 1.2.0 (`idType`).
  String get identityLabel => switch (idType) {
    'residence_card' => 'Residence Card Number',
    'none' => 'Civil Registry Number',
    _ => 'CIN',
  };

  String get displayIdentityNumber => switch (idType) {
    'residence_card' || 'none' => idNumber ?? '—',
    _ => cin ?? idNumber ?? '—',
  };
}

/// Request payload builder mapping our local NFC+OCR `CnieDocumentRecord` to Contract 1.2.0 `CitizenInput`.
final class AnnexeCitizenDraft {
  const AnnexeCitizenDraft({
    required this.name,
    required this.birth,
    required this.gender,
    required this.address,
    this.cin,
    this.phone,
    this.photoFileId,
  });

  /// Builds a Contract 1.2.0 `CitizenInput` draft from our scanned `CnieDocumentRecord`.
  factory AnnexeCitizenDraft.fromCnieRecord(
    CnieDocumentRecord record, {
    required String quartierId,
    String? phone,
    String? photoFileId,
  }) {
    final normalizedGender = switch (record.gender?.toUpperCase()) {
      'F' => 'f',
      'M' => 'm',
      _ => '',
    };
    return AnnexeCitizenDraft(
      cin: record.cinNumber,
      name: AnnexeName(
        ar: AnnexePersonName(
          first: record.firstNameAr ?? '',
          last: record.lastNameAr ?? '',
        ),
        fr: AnnexePersonName(
          first: record.firstNameFr ?? '',
          last: record.lastNameFr ?? '',
        ),
      ),
      birth: AnnexeBirth(
        date: record.birthDate ?? '',
        place: record.birthPlaceFr ?? record.birthPlaceAr ?? '',
      ),
      gender: normalizedGender,
      phone: phone,
      address: AnnexeAddress(quartierId: quartierId, fr: record.address),
      photoFileId: photoFileId,
    );
  }

  final String? cin;
  final AnnexeName name;
  final AnnexeBirth birth;
  final String gender;
  final String? phone;
  final AnnexeAddress address;
  final String? photoFileId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (cin != null && cin!.trim().isNotEmpty) 'cin': cin!.trim(),
    'name': name.toJson(),
    'birth': birth.toJson(),
    'gender': gender,
    if (phone != null && phone!.trim().isNotEmpty) 'phone': phone!.trim(),
    'address': address.toJson(),
    if (photoFileId != null && photoFileId!.trim().isNotEmpty)
      'photoFileId': photoFileId!.trim(),
  };
}

/// Kiosk visit response returned by `POST /api/kiosk/lookup` or `POST /api/kiosk/citizens`.
final class AnnexeVisit {
  const AnnexeVisit({
    required this.visitToken,
    required this.expiresAt,
    required this.name,
    this.photoUrl,
  });

  factory AnnexeVisit.fromJson(Map<String, dynamic> json) => AnnexeVisit(
    visitToken: json['visitToken']?.toString() ?? '',
    expiresAt: json['expiresAt']?.toString() ?? '',
    name: AnnexeName.fromJson(
      (json['name'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    photoUrl: json['photoUrl']?.toString(),
  );

  final String visitToken;
  final String expiresAt;
  final AnnexeName name;
  final String? photoUrl;
}

/// Request summary returned by `GET /api/requests/unassigned` (live) and other request routes.
final class AnnexeRequestItem {
  const AnnexeRequestItem({
    required this.id,
    required this.typeId,
    required this.status,
    required this.language,
    required this.citizenId,
    required this.officeId,
    required this.quartierId,
    required this.createdAt,
    required this.version,
    this.purpose,
    this.citizenCin,
    this.citizenNameFr,
  });

  factory AnnexeRequestItem.fromJson(Map<String, dynamic> json) {
    final citizenMap = (json['citizen'] as Map?)?.cast<String, dynamic>();
    final nameMap = (citizenMap?['name'] as Map?)?.cast<String, dynamic>();
    final frMap = (nameMap?['fr'] as Map?)?.cast<String, dynamic>();
    final frFull = frMap == null
        ? null
        : '${frMap['first'] ?? ''} ${frMap['last'] ?? ''}'.trim();
    return AnnexeRequestItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      typeId: json['typeId']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      language: json['language']?.toString() ?? '',
      purpose: json['purpose']?.toString(),
      citizenId: json['citizenId']?.toString() ?? '',
      officeId: json['officeId']?.toString() ?? '',
      quartierId: json['quartierId']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
      version: (json['version'] as num?)?.toInt() ?? 0,
      citizenCin: citizenMap?['cin']?.toString(),
      citizenNameFr: frFull == null || frFull.isEmpty ? null : frFull,
    );
  }

  final int id;
  final String typeId;
  final String status;
  final String language;
  final String? purpose;
  final String citizenId;
  final String officeId;
  final String quartierId;
  final String createdAt;
  final int version;
  final String? citizenCin;
  final String? citizenNameFr;
}

final class AnnexeCertificateType {
  const AnnexeCertificateType({
    required this.id,
    required this.name,
    required this.active,
    required this.version,
  });

  factory AnnexeCertificateType.fromJson(Map<String, dynamic> json) =>
      AnnexeCertificateType(
        id: json['id']?.toString() ?? '',
        name: AnnexeLabel.fromJson(
          (json['name'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
        active: json['active'] as bool? ?? true,
        version: (json['version'] as num?)?.toInt() ?? 0,
      );

  final String id;
  final AnnexeLabel name;
  final bool active;
  final int version;
}

final class AnnexePaginatedList<T> {
  const AnnexePaginatedList({required this.items, this.nextCursor});

  final List<T> items;
  final String? nextCursor;
}
