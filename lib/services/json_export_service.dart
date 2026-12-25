import 'dart:io';

import 'package:annex/models/cnie_ocr_models.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Handles explicit, user-initiated JSON file export and native Android sharing.
///
/// Export files are written only to the temporary cache directory upon explicit
/// user request and can be wiped immediately via [cleanupTemporaryExports].
class JsonExportService {
  static const String _filePrefix = 'cnie_export_';

  /// Writes the formatted standardized JSON to a temporary `.json` file and
  /// opens the OS share sheet so the user explicitly chooses where to send/save it.
  Future<ShareResult> exportAndShareJson(CnieDocumentRecord record) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final fileName = '$_filePrefix$timestamp.json';
    final file = File('${tempDir.path}${Platform.pathSeparator}$fileName');

    await file.writeAsString(record.toPrettyJson(), flush: true);

    return SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        fileNameOverrides: [fileName],
        subject: 'Moroccan CNIE Extracted Data ($fileName)',
        text: 'User-authorized Moroccan CNIE JSON export (${record.source}).',
      ),
    );
  }

  /// Removes temporary JSON export and processed scan image files from app cache.
  Future<void> cleanupTemporaryFiles(Iterable<String> extraPaths) async {
    for (final path in extraPaths) {
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {
        // Ignore cleanup errors on already-removed cache files.
      }
    }
    try {
      final tempDir = await getTemporaryDirectory();
      await for (final entity in tempDir.list()) {
        if (entity is File) {
          final name = entity.uri.pathSegments.last;
          if (name.startsWith(_filePrefix) || name.startsWith('cnie_')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (_) {
      // Safe to ignore in headless test environments.
    }
  }
}
