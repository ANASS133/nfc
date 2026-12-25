import 'dart:async';

import 'package:annex/l10n/app_localizations.dart';
import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/models/nfc_status.dart';
import 'package:annex/screens/annexe_backend_screen.dart';
import 'package:annex/screens/auth_screen.dart';
import 'package:annex/screens/lab_tools_screen.dart';
import 'package:annex/screens/scan_workspace_screen.dart';
import 'package:annex/services/annexe_controller.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/services/locale_controller.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/widgets/annexe_branding.dart';
import 'package:annex/widgets/language_switcher.dart';
import 'package:material_ui/material_ui.dart';

final Stopwatch _appStartupWatch = Stopwatch()..start();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CnieNfcLabApp());
}

class CnieNfcLabApp extends StatefulWidget {
  const CnieNfcLabApp({
    super.key,
    this.nfcController,
    this.scanController,
    this.annexeController,
    this.localeController,
    this.requireAuthentication = false,
  });

  final NfcLabController? nfcController;
  final CnieScanController? scanController;
  final AnnexeController? annexeController;
  final LocaleController? localeController;
  final bool requireAuthentication;

  @override
  State<CnieNfcLabApp> createState() => _CnieNfcLabAppState();
}

class _CnieNfcLabAppState extends State<CnieNfcLabApp> {
  late final LocaleController _localeController;
  late final bool _ownsLocaleController;

  @override
  void initState() {
    super.initState();
    _ownsLocaleController = widget.localeController == null;
    _localeController = widget.localeController ?? LocaleController();
    unawaited(_localeController.loadSavedLocale());
  }

  @override
  void dispose() {
    if (_ownsLocaleController) _localeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const seedEmerald = AnnexePalette.emerald;

    return LocaleScope(
      controller: _localeController,
      child: ListenableBuilder(
        listenable: _localeController,
        builder: (context, _) {
          final isArabic = _localeController.isArabic;
          final fontFamily = isArabic ? 'Tajawal' : null;
          final lightScheme =
              ColorScheme.fromSeed(
                seedColor: seedEmerald,
                brightness: Brightness.light,
              ).copyWith(
                primary: AnnexePalette.emerald,
                onPrimary: Colors.white,
                surface: Colors.white,
                outlineVariant: AnnexePalette.cardBorder,
              );

          return MaterialApp(
            onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appTitle,
            debugShowCheckedModeBanner: false,
            locale: _localeController.locale,
            supportedLocales: LocaleController.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: ThemeData(
              useMaterial3: true,
              fontFamily: fontFamily,
              colorScheme: lightScheme,
              scaffoldBackgroundColor: AnnexePalette.ivoryBackground,
              appBarTheme: const AppBarTheme(
                centerTitle: false,
                elevation: 0,
                scrolledUnderElevation: 1,
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  backgroundColor: AnnexePalette.emerald,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              navigationBarTheme: NavigationBarThemeData(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                indicatorColor: const Color(0xFFE6F2EC),
                iconTheme: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return IconThemeData(
                    color: selected
                        ? AnnexePalette.emerald
                        : const Color(0xFF5A655E),
                  );
                }),
                labelTextStyle: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 12,
                    color: selected
                        ? AnnexePalette.emerald
                        : const Color(0xFF5A655E),
                  );
                }),
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: AnnexePalette.inputBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: AnnexePalette.inputBorder,
                  ),
                ),
              ),
            ),
            darkTheme: ThemeData(
              useMaterial3: true,
              fontFamily: fontFamily,
              colorScheme:
                  ColorScheme.fromSeed(
                    seedColor: seedEmerald,
                    brightness: Brightness.dark,
                  ).copyWith(
                    primary: const Color(0xFF2FA376),
                    onPrimary: Colors.white,
                  ),
              scaffoldBackgroundColor: const Color(0xFF101512),
              navigationBarTheme: NavigationBarThemeData(
                indicatorColor: AnnexePalette.emerald.withValues(alpha: 0.35),
              ),
            ),
            home: CnieMainShell(
              nfcController: widget.nfcController,
              scanController: widget.scanController,
              annexeController: widget.annexeController,
              requireAuthentication: widget.requireAuthentication,
            ),
          );
        },
      ),
    );
  }
}

class CnieMainShell extends StatefulWidget {
  const CnieMainShell({
    super.key,
    this.nfcController,
    this.scanController,
    this.annexeController,
    this.requireAuthentication = false,
  });

  final NfcLabController? nfcController;
  final CnieScanController? scanController;
  final AnnexeController? annexeController;
  final bool requireAuthentication;

  @override
  State<CnieMainShell> createState() => _CnieMainShellState();
}

class _CnieMainShellState extends State<CnieMainShell> {
  late final NfcLabController _nfcController;
  late final bool _ownsNfcController;
  late final CnieScanController _scanController;
  late final bool _ownsScanController;
  late final AnnexeController _annexeController;
  late final bool _ownsAnnexeController;
  int _selectedIndex = 0;
  bool _annexeTabInitialized = false;
  bool _offlineMode = false;

  @override
  void initState() {
    super.initState();
    _ownsNfcController = widget.nfcController == null;
    _nfcController = widget.nfcController ?? NfcLabController();
    _nfcController.initialize();

    _ownsScanController = widget.scanController == null;
    _scanController =
        widget.scanController ??
        CnieScanController(nfcController: _nfcController);
    _scanController.initialize();

    _ownsAnnexeController = widget.annexeController == null;
    _annexeController = widget.annexeController ?? AnnexeController();
    if (widget.requireAuthentication) {
      _annexeController.initialize();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_appStartupWatch.isRunning) {
        _appStartupWatch.stop();
      }
      _nfcController.recordAppStartupDurationMs(
        _appStartupWatch.elapsedMilliseconds,
      );
    });
  }

  void _onDestinationSelected(int index) {
    if (index == 1 && !_annexeTabInitialized) {
      _annexeTabInitialized = true;
      _annexeController.initialize();
    }
    if (_selectedIndex != index) {
      setState(() => _selectedIndex = index);
    }
  }

  @override
  void dispose() {
    if (_ownsScanController) _scanController.dispose();
    if (_ownsNfcController) _nfcController.dispose();
    if (_ownsAnnexeController) _annexeController.dispose();
    super.dispose();
  }

  void _openLabDiagnostics() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LabToolsScreen(
          nfcController: _nfcController,
          scanController: _scanController,
          standalone: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requireAuthentication) {
      return ListenableBuilder(
        listenable: _annexeController,
        builder: (context, _) {
          if (!_offlineMode &&
              (!_annexeController.isSignedIn ||
                  _annexeController.mustChangePassword)) {
            return AuthScreen(
              annexeController: _annexeController,
              onContinueOffline: () => setState(() => _offlineMode = true),
            );
          }
          return _buildMainShellScaffold(context);
        },
      );
    }
    return _buildMainShellScaffold(context);
  }

  Widget _buildMainShellScaffold(BuildContext context) {
    final l10n = context.l10n;
    final titles = [l10n.titleScan, l10n.titleAnnexe];
    final screens = [
      ScanWorkspaceScreen(
        scanController: _scanController,
        nfcController: _nfcController,
        onOpenLabTab: _openLabDiagnostics,
      ),
      if (_annexeTabInitialized)
        AnnexeBackendScreen(
          annexeController: _annexeController,
          scanController: _scanController,
          embedded: true,
        )
      else
        const SizedBox.shrink(),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(2.5),
          child: Divider(
            height: 2.5,
            thickness: 2.5,
            color: AnnexePalette.emerald,
          ),
        ),
        title: Row(
          children: [
            const ZellijStarEmblem(size: 24),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                titles[_selectedIndex],
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: AnnexePalette.emerald,
                ),
              ),
            ),
          ],
        ),
        actions: [
          const AppBarLanguageSwitcher(),
          ListenableBuilder(
            listenable: _annexeController,
            builder: (context, _) {
              if (_annexeController.isSignedIn) {
                return IconButton(
                  tooltip: l10n.signOutTooltip,
                  onPressed: _annexeController.isBusy
                      ? null
                      : () async {
                          await _annexeController.logout();
                          if (mounted) {
                            setState(() => _offlineMode = false);
                          }
                        },
                  icon: const Icon(Icons.logout),
                );
              }
              if (widget.requireAuthentication && _offlineMode) {
                return IconButton(
                  tooltip: l10n.signInTooltip,
                  onPressed: () => setState(() => _offlineMode = false),
                  icon: const Icon(Icons.login_rounded),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          IconButton(
            tooltip: l10n.labToolsTooltip,
            onPressed: _openLabDiagnostics,
            icon: const Icon(Icons.tune_outlined, size: 21),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ListenableBuilder(
              listenable: Listenable.merge([
                _nfcController,
                _scanController,
                _annexeController,
              ]),
              builder: (context, _) => _TopStatusIndicator(
                scanStatus: _nfcController.scanStatus,
                isBusy:
                    _nfcController.isBusy ||
                    _scanController.isBusy ||
                    _annexeController.isBusy,
              ),
            ),
          ),
        ],
      ),
      body: GuillocheBackdrop(
        child: IndexedStack(index: _selectedIndex, children: screens),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: [
          NavigationDestination(
            icon: ListenableBuilder(
              listenable: _scanController,
              builder: (context, child) {
                final inconsistencyCount =
                    _scanController.mergedBundle?.inconsistencies.length ?? 0;
                return Badge(
                  isLabelVisible: inconsistencyCount > 0,
                  label: Text('$inconsistencyCount'),
                  child: child!,
                );
              },
              child: const Icon(Icons.document_scanner_outlined),
            ),
            selectedIcon: const Icon(Icons.document_scanner),
            label: l10n.tabScan,
          ),
          NavigationDestination(
            icon: ListenableBuilder(
              listenable: _annexeController,
              builder: (context, child) => Badge(
                isLabelVisible: _annexeController.isSignedIn,
                backgroundColor: const Color(0xFF0B6E4F),
                child: child!,
              ),
              child: const Icon(Icons.cloud_outlined),
            ),
            selectedIcon: const Icon(Icons.cloud),
            label: l10n.tabAnnexe,
          ),
        ],
      ),
    );
  }
}

class _TopStatusIndicator extends StatelessWidget {
  const _TopStatusIndicator({required this.scanStatus, required this.isBusy});

  final NfcScanStatus scanStatus;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (isBusy) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2.2),
      );
    }

    final color = switch (scanStatus) {
      NfcScanStatus.connected => const Color(0xFF0B6E4F),
      NfcScanStatus.scanning || NfcScanStatus.detected => Colors.blue,
      NfcScanStatus.error => scheme.error,
      NfcScanStatus.idle => scheme.outline,
    };

    return Tooltip(
      message: scanStatus.localizedLabel(context.l10n),
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}
