import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/services/annexe_controller.dart';
import 'package:annex/services/locale_controller.dart';
import 'package:annex/widgets/annexe_branding.dart';
import 'package:annex/widgets/section_card.dart';
import 'package:annex/widgets/status_badge.dart';
import 'package:material_ui/material_ui.dart';

/// App-launch authentication gate for Annexe Digitalisee with an optional
/// offline NFC mode fallback when the backend server is unavailable.
class AuthScreen extends StatelessWidget {
  const AuthScreen({
    super.key,
    required this.annexeController,
    required this.onContinueOffline,
  });

  final AnnexeController annexeController;
  final VoidCallback onContinueOffline;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GuillocheBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: ListenableBuilder(
                  listenable: annexeController,
                  builder: (context, _) {
                    if (annexeController.isSignedIn &&
                        annexeController.mustChangePassword) {
                      return AnnexeMandatoryPasswordCard(
                        annexeController: annexeController,
                      );
                    }
                    return AnnexeSignInCard(
                      annexeController: annexeController,
                      onContinueOffline: onContinueOffline,
                      showServerSettings: true,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable Annexe Digitalisee sign-in card matching the institutional design.
class AnnexeSignInCard extends StatefulWidget {
  const AnnexeSignInCard({
    super.key,
    required this.annexeController,
    this.onContinueOffline,
    this.showServerSettings = false,
  });

  final AnnexeController annexeController;
  final VoidCallback? onContinueOffline;
  final bool showServerSettings;

  @override
  State<AnnexeSignInCard> createState() => _AnnexeSignInCardState();
}

class _AnnexeSignInCardState extends State<AnnexeSignInCard> {
  late final TextEditingController _baseUrlController;
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _showServerBox = false;

  @override
  void initState() {
    super.initState();
    _baseUrlController = TextEditingController(
      text: widget.annexeController.baseUrl,
    );
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    await widget.annexeController.updateBaseUrl(_baseUrlController.text);
    final ok = await widget.annexeController.login(
      username: _usernameController.text,
      password: _passwordController.text,
    );
    if (ok) {
      _passwordController.clear();
    }
  }

  Future<void> _testServer() async {
    FocusScope.of(context).unfocus();
    await widget.annexeController.updateBaseUrl(_baseUrlController.text);
    await widget.annexeController.testConnection();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final ctrl = widget.annexeController;
    final localeCtrl = LocaleScope.maybeOf(context);
    final isArabic = context.isArabicLocale;

    const demoAccounts = <String>[
      'guichet1',
      'agent_terr1',
      'caid1',
      'admin',
      'governor1',
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AnnexePalette.cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 4, color: AnnexePalette.emerald),
              if (ctrl.isBusy) const LinearProgressIndicator(minHeight: 2.5),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: ZellijStarEmblem(size: 42)),
                    const SizedBox(height: 10),
                    Text(
                      'Annexe Digitalisee',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: AnnexePalette.emerald,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.mobileSignInSubtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (ctrl.lastProblem != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AnnexePalette.roseErrorBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AnnexePalette.roseErrorBorder,
                          ),
                        ),
                        child: Text(
                          ctrl.lastProblem!.userMessage,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AnnexePalette.roseErrorText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      l10n.usernameLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF333B36),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _usernameController,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        hintText: 'admin',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.passwordLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF333B36),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      onSubmitted: (_) => _signIn(),
                      decoration: InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: ctrl.isBusy ? null : _signIn,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        backgroundColor: AnnexePalette.emerald,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        l10n.signInBtn,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (widget.onContinueOffline != null) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: ctrl.isBusy
                            ? null
                            : widget.onContinueOffline,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.contactless_outlined, size: 18),
                        label: Text(l10n.continueOfflineNfcBtn),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final account in demoAccounts)
                          ActionChip(
                            label: Text(
                              account,
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _usernameController.text = account,
                          ),
                      ],
                    ),
                    if (widget.showServerSettings) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _showServerBox = !_showServerBox),
                        icon: Icon(
                          _showServerBox
                              ? Icons.expand_less
                              : Icons.dns_outlined,
                          size: 16,
                        ),
                        label: Text(
                          l10n.serverSettingsToggle,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      if (_showServerBox) ...[
                        const SizedBox(height: 6),
                        TextField(
                          controller: _baseUrlController,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: l10n.backendBaseUrlLabel,
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: ctrl.isBusy ? null : _testServer,
                          child: Text(l10n.testTlsConnection),
                        ),
                        if (ctrl.connectionDetail != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            ctrl.connectionDetail!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: ctrl.isReachable
                                  ? AnnexePalette.emerald
                                  : AnnexePalette.roseErrorText,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ],
                ),
              ),
              const Divider(height: 1, color: AnnexePalette.cardBorder),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    InkWell(
                      onTap: () => localeCtrl?.setLocale(const Locale('ar')),
                      child: Text(
                        'العربية',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isArabic
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: isArabic
                              ? AnnexePalette.emerald
                              : theme.colorScheme.onSurfaceVariant,
                          decoration: isArabic
                              ? TextDecoration.underline
                              : null,
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '◆',
                        style: TextStyle(
                          color: AnnexePalette.emerald,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => localeCtrl?.setLocale(const Locale('fr')),
                      child: Text(
                        'Français',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: !isArabic
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: !isArabic
                              ? AnnexePalette.emerald
                              : theme.colorScheme.onSurfaceVariant,
                          decoration: !isArabic
                              ? TextDecoration.underline
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '© 2026 Annexe Digitalisee',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Reusable mandatory password update card shown when `mustChangePassword` is true.
class AnnexeMandatoryPasswordCard extends StatefulWidget {
  const AnnexeMandatoryPasswordCard({
    super.key,
    required this.annexeController,
  });

  final AnnexeController annexeController;

  @override
  State<AnnexeMandatoryPasswordCard> createState() =>
      _AnnexeMandatoryPasswordCardState();
}

class _AnnexeMandatoryPasswordCardState
    extends State<AnnexeMandatoryPasswordCard> {
  final TextEditingController _currentPwdController = TextEditingController();
  final TextEditingController _newPwdController = TextEditingController();

  @override
  void dispose() {
    _currentPwdController.dispose();
    _newPwdController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final ok = await widget.annexeController.changePassword(
      currentPassword: _currentPwdController.text,
      newPassword: _newPwdController.text,
    );
    if (ok) {
      _currentPwdController.clear();
      _newPwdController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ctrl = widget.annexeController;
    return SectionCard(
      title: l10n.pwdChangeTitle,
      subtitle: l10n.pwdChangeSubtitle,
      icon: Icons.password_outlined,
      trailing: StatusBadge(label: l10n.requiredBadge, tone: BadgeTone.warning),
      child: Column(
        children: [
          TextField(
            controller: _currentPwdController,
            obscureText: true,
            decoration: InputDecoration(
              labelText: l10n.currentPwdLabel,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _newPwdController,
            obscureText: true,
            decoration: InputDecoration(
              labelText: l10n.newPwdLabel,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: ctrl.isBusy ? null : _submit,
                  child: Text(l10n.updatePwdBtn),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: ctrl.isBusy ? null : ctrl.logout,
                child: Text(l10n.signOutBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
