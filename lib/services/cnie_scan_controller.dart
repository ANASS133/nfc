import 'dart:async';

import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/services/cnie_parser_service.dart';
import 'package:annex/services/cnie_record_merger.dart';
import 'package:annex/services/json_export_service.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

/// Focused controller for NFC-extracted citizen records, manual agent review,
/// mandatory confirmation gating, continuous office sessions, and JSON export.
class CnieScanController extends ChangeNotifier {
  CnieScanController({
    required this.nfcController,
    JsonExportService? jsonExportService,
  }) : _jsonExportService = jsonExportService ?? JsonExportService() {
    nfcController.addListener(_onNfcChanged);
  }

  final NfcLabController nfcController;
  final JsonExportService _jsonExportService;

  CnieExtractionBundle? _manualOverrideBundle;
  CnieExtractionBundle? _mergedBundle;

  final bool _isBusy = false;
  String? _statusMessage;
  String? _lastError;
  bool _ownerAuthorizationConfirmed = true;
  bool _extractedDataConfirmed = false;
  int _processedCardsCount = 0;

  CnieExtractionBundle? get mergedBundle => _mergedBundle;

  bool get isBusy => _isBusy;
  String? get statusMessage => _statusMessage;
  String? get lastError => _lastError;
  bool get ownerAuthorizationConfirmed => _ownerAuthorizationConfirmed;
  bool get extractedDataConfirmed => _extractedDataConfirmed;
  int get processedCardsCount => _processedCardsCount;

  CnieDocumentRecord get activeDocumentRecord =>
      _mergedBundle?.record ?? const CnieDocumentRecord();

  Future<void> initialize() async {
    _rebuildMerged();
    notifyListeners();
  }

  void setOwnerAuthorizationConfirmed(bool confirmed) {
    if (_ownerAuthorizationConfirmed == confirmed) return;
    _ownerAuthorizationConfirmed = confirmed;
    notifyListeners();
  }

  void setExtractedDataConfirmed(bool confirmed) {
    if (_extractedDataConfirmed == confirmed) return;
    _extractedDataConfirmed = confirmed;
    notifyListeners();
  }

  void _onNfcChanged() {
    _rebuildMerged();
    notifyListeners();
  }

  /// Applies a manual agent edit to a standardized field and resets confirmation.
  void updateFieldManually(String fieldKey, String? rawValue) {
    final base =
        _mergedBundle ??
        CnieExtractionBundle(
          record: CnieDocumentRecord(
            source: 'MANUAL',
            scannedAt: DateTime.now().toUtc().toIso8601String(),
          ),
          generation: CnieCardGeneration.unknown,
          provenance: const {},
          validationIssues: const [],
        );

    String? normalized = rawValue?.trim();
    if (normalized != null && normalized.isEmpty) {
      normalized = null;
    } else if (normalized != null &&
        (fieldKey == 'birth_date' || fieldKey == 'expiry_date')) {
      normalized =
          CnieParserService.normalizeDateToIso(normalized) ?? normalized;
    } else if (normalized != null &&
        (fieldKey == 'cin_number' ||
            fieldKey == 'gender' ||
            fieldKey == 'nationality')) {
      normalized = normalized.toUpperCase();
    }

    final updatedRecord = base.record.withFieldValue(fieldKey, normalized);
    final updatedProv = Map<String, FieldProvenance>.from(base.provenance);
    if (normalized == null) {
      updatedProv.remove(fieldKey);
    } else {
      updatedProv[fieldKey] = const FieldProvenance(
        origin: FieldOrigin.manual,
        detail: 'Manually reviewed/corrected by agent',
      );
    }

    _manualOverrideBundle = base.copyWith(
      record: updatedRecord,
      provenance: Map.unmodifiable(updatedProv),
      validationIssues: CnieParserService.validateRecord(updatedRecord),
    );
    _mergedBundle = _manualOverrideBundle;
    _extractedDataConfirmed = false;
    notifyListeners();
  }

  Future<ShareResult> exportStandardizedJson() async {
    if (!_extractedDataConfirmed) {
      throw StateError(
        'Review and explicitly confirm the extracted CNIE data before exporting.',
      );
    }
    return _jsonExportService.exportAndShareJson(activeDocumentRecord);
  }

  /// Completes current card in continuous office mode, wipes all PII,
  /// increments session counter, and prepares immediately for the next citizen.
  Future<void> completeAndPrepareNextCard() async {
    if (nfcController.identityResult?.phase == CnieReadPhase.completed) {
      _processedCardsCount++;
    }
    await wipeAllCardData(
      statusOverride:
          'Ready for next CNIE card (cards processed this session: $_processedCardsCount).',
    );
  }

  Future<void> wipeAllCardData({String? statusOverride}) async {
    _manualOverrideBundle = null;
    _mergedBundle = null;
    _extractedDataConfirmed = false;
    _lastError = null;
    _statusMessage =
        statusOverride ?? 'All sensitive CNIE & NFC data wiped from memory.';
    nfcController.wipeIdentitySession();
    notifyListeners();
  }

  void _rebuildMerged() {
    _mergedBundle = CnieRecordMerger.mergeAll(
      ocrBundleOverride: _manualOverrideBundle,
      nfcResult: nfcController.identityResult,
    );
  }

  @override
  void dispose() {
    nfcController.removeListener(_onNfcChanged);
    super.dispose();
  }
}
