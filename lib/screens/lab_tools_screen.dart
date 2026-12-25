import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/screens/apdu_console_screen.dart';
import 'package:annex/screens/card_info_screen.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/widgets/language_switcher.dart';
import 'package:material_ui/material_ui.dart';

enum _LabSection { cardInfo, apduConsole }

/// Technical Diagnostics & Lab screen (launched from the AppBar diagnostics icon):
/// Houses ISO-DEP Card Information and APDU Console
/// cleanly separated from everyday office counter screens.
class LabToolsScreen extends StatefulWidget {
  const LabToolsScreen({
    super.key,
    required this.nfcController,
    required this.scanController,
    this.standalone = false,
  });

  final NfcLabController nfcController;
  final CnieScanController scanController;
  final bool standalone;

  @override
  State<LabToolsScreen> createState() => _LabToolsScreenState();
}

class _LabToolsScreenState extends State<LabToolsScreen> {
  _LabSection _section = _LabSection.cardInfo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final content = ListenableBuilder(
      listenable: Listenable.merge([
        widget.nfcController,
        widget.scanController,
      ]),
      builder: (context, _) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_LabSection>(
                segments: [
                  ButtonSegment(
                    value: _LabSection.cardInfo,
                    label: Text(l10n.labCardInfo),
                    icon: const Icon(Icons.memory_outlined, size: 17),
                  ),
                  ButtonSegment(
                    value: _LabSection.apduConsole,
                    label: Text(
                      l10n.labApdu(widget.nfcController.apduLogs.length),
                    ),
                    icon: const Icon(Icons.terminal_outlined, size: 17),
                  ),
                ],
                selected: {_section},
                onSelectionChanged: (sel) =>
                    setState(() => _section = sel.first),
              ),
            ),
          ),
          Expanded(
            child: switch (_section) {
              _LabSection.cardInfo => CardInfoScreen(
                controller: widget.nfcController,
                scanController: widget.scanController,
              ),
              _LabSection.apduConsole => ApduConsoleScreen(
                controller: widget.nfcController,
              ),
            },
          ),
        ],
      ),
    );

    if (!widget.standalone) return content;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.titleLab,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: const [AppBarLanguageSwitcher()],
      ),
      body: content,
    );
  }
}
