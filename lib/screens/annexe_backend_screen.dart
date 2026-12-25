import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/models/annexe_api_models.dart';
import 'package:annex/screens/auth_screen.dart';
import 'package:annex/services/annexe_api_service.dart';
import 'package:annex/services/annexe_controller.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/widgets/info_row.dart';
import 'package:annex/widgets/language_switcher.dart';
import 'package:annex/widgets/section_card.dart';
import 'package:annex/widgets/status_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Annexe Administrative Backend integration screen (Handover Contract 1.2.0).
///
/// Supports strict private CA TLS (`annexe-ca.crt`), mobile Bearer sign-in,
/// mandatory temporary password change, live territory/citizen/unassigned-request
/// routes, and planned CNIE-to-Citizen/Kiosk routes (mock-ready, honest 501 handling).
class AnnexeBackendScreen extends StatefulWidget {
  const AnnexeBackendScreen({
    super.key,
    required this.annexeController,
    required this.scanController,
    this.embedded = false,
  });

  final AnnexeController annexeController;
  final CnieScanController scanController;
  final bool embedded;

  @override
  State<AnnexeBackendScreen> createState() => _AnnexeBackendScreenState();
}

class _AnnexeBackendScreenState extends State<AnnexeBackendScreen> {
  late final TextEditingController _baseUrlController;
  final TextEditingController _citizenIdController = TextEditingController(
    text: 'citizen-1',
  );
  final TextEditingController _addressFrController = TextEditingController();
  final TextEditingController _addressArController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  String? _selectedQuartierId;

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
    _citizenIdController.dispose();
    _addressFrController.dispose();
    _addressArController.dispose();
    _phoneController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _applyUrlAndTest() async {
    FocusScope.of(context).unfocus();
    await widget.annexeController.updateBaseUrl(_baseUrlController.text);
    await widget.annexeController.testConnection();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.annexeController,
        widget.scanController,
      ]),
      builder: (context, _) {
        final l10n = context.l10n;
        final ctrl = widget.annexeController;
        final cnie = widget.scanController;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final user = ctrl.currentUser;
        final quartiers = ctrl.quartiers;

        final effectiveQuartierId =
            _selectedQuartierId != null &&
                quartiers.any((q) => q.id == _selectedQuartierId)
            ? _selectedQuartierId
            : (quartiers.isNotEmpty ? quartiers.first.id : null);

        final bodyList = ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (ctrl.isBusy) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 10),
            ],
            if (ctrl.lastProblem != null && ctrl.isSignedIn) ...[
              _ProblemAlertCard(problem: ctrl.lastProblem!),
              const SizedBox(height: 14),
            ],

            // 1. Authentication first — clean Annexe Digitalisee sign-in card
            if (!ctrl.isSignedIn)
              AnnexeSignInCard(annexeController: ctrl, showServerSettings: true)
            else if (ctrl.mustChangePassword)
              AnnexeMandatoryPasswordCard(annexeController: ctrl)
            else ...[
              _buildSignedInProfileCard(context, ctrl, user!),
              if (user.isGovernorOnly) ...[
                const SizedBox(height: 16),
                SectionCard(
                  title: l10n.governorHomeTitle,
                  subtitle: l10n.governorHomeSubtitle,
                  icon: Icons.account_balance_outlined,
                  child: Text(
                    l10n.governorHomeDesc,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 16),
                _buildTerritoryCard(context, ctrl),
                if (user.canReadOrEditCitizens) ...[
                  const SizedBox(height: 16),
                  _buildLiveCitizensCard(
                    context,
                    ctrl,
                    cnie,
                    effectiveQuartierId,
                  ),
                ],
                if (user.isCaid) ...[
                  const SizedBox(height: 16),
                  _buildCaidUnassignedCard(context, ctrl),
                ],
                if (user.canReadOrEditCitizens || user.isKiosk) ...[
                  const SizedBox(height: 16),
                  _buildPlannedCnieSyncCard(
                    context,
                    ctrl,
                    cnie,
                    user,
                    effectiveQuartierId,
                  ),
                ],
              ],
            ],
            const SizedBox(height: 16),
            // Advanced server settings tucked cleanly at the bottom for admins
            Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: ExpansionTile(
                dense: true,
                leading: const Icon(Icons.settings_outlined, size: 18),
                title: Text(
                  l10n.serverTrustTitle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                trailing: StatusBadge(
                  label: !ctrl.connectionChecked
                      ? l10n.untestedBadge
                      : ctrl.isReachable
                      ? l10n.reachableBadge
                      : l10n.unreachableBadge,
                  tone: !ctrl.connectionChecked
                      ? BadgeTone.neutral
                      : ctrl.isReachable
                      ? BadgeTone.success
                      : BadgeTone.error,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _baseUrlController,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n.backendBaseUrlLabel,
                            hintText: AnnexeApiService.defaultBaseUrl,
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: ctrl.isBusy ? null : _applyUrlAndTest,
                            icon: const Icon(Icons.wifi_tethering_outlined),
                            label: Text(l10n.testTlsConnection),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        if (widget.embedded) return bodyList;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              l10n.titleAnnexe,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              const AppBarLanguageSwitcher(),
              if (ctrl.isSignedIn)
                IconButton(
                  tooltip: l10n.signOutTooltip,
                  onPressed: ctrl.isBusy ? null : ctrl.logout,
                  icon: const Icon(Icons.logout),
                ),
            ],
          ),
          body: bodyList,
        );
      },
    );
  }

  Widget _buildSignedInProfileCard(
    BuildContext context,
    AnnexeController ctrl,
    AnnexeUser user,
  ) {
    final l10n = context.l10n;
    return SectionCard(
      title: user.name.isNotEmpty ? user.name : user.username,
      subtitle: l10n.signedInSubtitle,
      icon: Icons.verified_user_outlined,
      trailing: StatusBadge(
        label: user.roles.join(', '),
        tone: BadgeTone.success,
      ),
      child: Column(
        children: [
          InfoRow(
            label: l10n.usernameLabel,
            value: user.username,
            monospace: true,
          ),
          InfoRow(label: l10n.userIdLabel, value: user.id, monospace: true),
          InfoRow(
            label: l10n.officeLabel,
            value: user.officeId ?? l10n.noneLabel,
          ),
          if (ctrl.sessionExpiresAt != null)
            InfoRow(
              label: l10n.tokenExpiresLabel,
              value: ctrl.sessionExpiresAt!,
              monospace: true,
              showDivider: false,
            ),
        ],
      ),
    );
  }

  Widget _buildTerritoryCard(BuildContext context, AnnexeController ctrl) {
    final l10n = context.l10n;
    return SectionCard(
      title: l10n.territoryTitle,
      subtitle: 'GET /api/territory/offices & GET /api/territory/quartiers',
      icon: Icons.map_outlined,
      trailing: IconButton(
        tooltip: l10n.reloadTerritoryTooltip,
        onPressed: ctrl.isBusy ? null : ctrl.loadTerritory,
        icon: const Icon(Icons.refresh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoRow(
            label: l10n.officesLoadedLabel,
            value: ctrl.offices.isEmpty
                ? l10n.noneLabel
                : ctrl.offices.map((o) => '${o.id} (${o.name.fr})').join(', '),
          ),
          InfoRow(
            label: l10n.quartiersLoadedLabel,
            value: '${ctrl.quartiers.length}',
            showDivider: ctrl.quartiers.isNotEmpty,
          ),
          if (ctrl.quartiers.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final q in ctrl.quartiers)
                  Chip(
                    label: Text(
                      '${q.id}: ${context.isArabicLocale && q.name.ar.isNotEmpty ? q.name.ar : q.name.fr}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveCitizensCard(
    BuildContext context,
    AnnexeController ctrl,
    CnieScanController cnie,
    String? effectiveQuartierId,
  ) {
    final l10n = context.l10n;
    final citizen = ctrl.loadedCitizen;
    final scannedCin = cnie.activeDocumentRecord.cinNumber;

    return SectionCard(
      title: l10n.citizensLiveTitle,
      subtitle: 'GET & PATCH /api/citizens/{id}',
      icon: Icons.people_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final demoId in const [
                'citizen-1',
                'citizen-2',
                'citizen-3',
              ])
                ActionChip(
                  label: Text(demoId),
                  visualDensity: VisualDensity.compact,
                  onPressed: ctrl.isBusy
                      ? null
                      : () {
                          _citizenIdController.text = demoId;
                          ctrl.loadCitizenById(demoId);
                        },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _citizenIdController,
                  decoration: InputDecoration(
                    labelText: l10n.citizenIdLabel,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: ctrl.isBusy
                    ? null
                    : () => ctrl.loadCitizenById(_citizenIdController.text),
                child: Text(l10n.loadBtn),
              ),
            ],
          ),
          if (citizen != null) ...[
            const SizedBox(height: 14),
            InfoRow(
              label: citizen.identityLabel,
              value: citizen.displayIdentityNumber,
              monospace: true,
            ),
            InfoRow(label: l10n.fieldLastNameFr, value: citizen.name.fr.full),
            InfoRow(label: l10n.fieldLastNameAr, value: citizen.name.ar.full),
            InfoRow(
              label: l10n.fieldBirthDate,
              value: '${citizen.birth.date} (${citizen.birth.place})',
            ),
            InfoRow(
              label: l10n.officeVersionLabel,
              value: '${citizen.officeId} • v${citizen.version}',
              monospace: true,
            ),
            InfoRow(
              label: l10n.fieldAddress,
              value:
                  '${citizen.address.quartierId}: ${citizen.address.fr ?? citizen.address.ar ?? '—'}',
              showDivider: false,
            ),
            if (scannedCin != null && citizen.cin != null) ...[
              const SizedBox(height: 8),
              StatusBadge(
                label: scannedCin.toUpperCase() == citizen.cin!.toUpperCase()
                    ? 'CIN == ${citizen.cin}'
                    : 'CIN ($scannedCin) != (${citizen.cin})',
                tone: scannedCin.toUpperCase() == citizen.cin!.toUpperCase()
                    ? BadgeTone.success
                    : BadgeTone.warning,
              ),
            ],
            const SizedBox(height: 14),
            if (ctrl.quartiers.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: effectiveQuartierId,
                decoration: InputDecoration(
                  labelText: l10n.newQuartierLabel,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  isDense: true,
                ),
                items: [
                  for (final q in ctrl.quartiers)
                    DropdownMenuItem(
                      value: q.id,
                      child: Text('${q.id} — ${q.name.display}'),
                    ),
                ],
                onChanged: (val) => setState(() => _selectedQuartierId = val),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _addressFrController,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.newAddressFrLabel,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _addressArController,
                textDirection: TextDirection.rtl,
                decoration: InputDecoration(
                  labelText: l10n.newAddressArLabel,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: ctrl.isBusy || effectiveQuartierId == null
                      ? null
                      : () => ctrl.patchLoadedCitizenAddress(
                          quartierId: effectiveQuartierId,
                          addressFr: _addressFrController.text,
                          addressAr: _addressArController.text,
                        ),
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: Text(l10n.patchAddressBtn(citizen.version)),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildCaidUnassignedCard(BuildContext context, AnnexeController ctrl) {
    final l10n = context.l10n;
    return SectionCard(
      title: l10n.unassignedTitle,
      subtitle: 'GET /api/requests/unassigned',
      icon: Icons.assignment_late_outlined,
      child: ctrl.unassignedRequests.isEmpty
          ? Text(l10n.noUnassignedRequests)
          : Column(
              children: [
                for (final req in ctrl.unassignedRequests)
                  InfoRow(
                    label: '#${req.id} (${req.typeId})',
                    value:
                        '${req.citizenNameFr ?? req.citizenId} • ${req.quartierId} • ${req.status}',
                  ),
                if (ctrl.unassignedNextCursor != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton(
                      onPressed: ctrl.isBusy
                          ? null
                          : ctrl.loadMoreUnassignedRequests,
                      child: Text(l10n.loadNextPage),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildPlannedCnieSyncCard(
    BuildContext context,
    AnnexeController ctrl,
    CnieScanController cnie,
    AnnexeUser user,
    String? effectiveQuartierId,
  ) {
    final l10n = context.l10n;
    final record = cnie.activeDocumentRecord;
    final hasCnieData = record.cinNumber != null || record.firstNameFr != null;

    return SectionCard(
      title: l10n.plannedSyncTitle,
      subtitle: l10n.plannedSyncSubtitle,
      icon: Icons.cloud_upload_outlined,
      trailing: StatusBadge(label: l10n.plannedBadge, tone: BadgeTone.info),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoRow(
            label: l10n.localCnieSourceLabel,
            value: hasCnieData
                ? '${record.source} (${record.cinNumber ?? 'null'})'
                : l10n.noCnieScannedYet,
          ),
          if (user.canReadOrEditCitizens) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      labelText: l10n.searchCitizensLabel,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: ctrl.isBusy
                      ? null
                      : () => ctrl.searchCitizens(_searchController.text),
                  child: Text(l10n.searchBtn),
                ),
              ],
            ),
          ],
          if (user.isKiosk && record.cinNumber != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: ctrl.isBusy
                    ? null
                    : () => ctrl.kioskLookupByCin(record.cinNumber!),
                icon: const Icon(Icons.search),
                label: Text(l10n.kioskLookupBtn(record.cinNumber!)),
              ),
            ),
          ],
          if (hasCnieData && effectiveQuartierId != null) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: l10n.optionalPhoneLabel,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: ctrl.isBusy
                    ? null
                    : () => ctrl.registerCitizenFromCnie(
                        record: record,
                        quartierId: effectiveQuartierId,
                        phone: _phoneController.text,
                      ),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: Text(
                  user.isKiosk
                      ? l10n.registerCitizenKiosk
                      : l10n.registerCitizenAgent,
                ),
              ),
            ),
          ],
          if (ctrl.kioskVisit != null) ...[
            const SizedBox(height: 10),
            InfoRow(
              label: l10n.kioskVisitLabel,
              value:
                  '${ctrl.kioskVisit!.name.fr.full} (${ctrl.kioskVisit!.expiresAt})',
              showDivider: false,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProblemAlertCard extends StatelessWidget {
  const _ProblemAlertCard({required this.problem});

  final AnnexeProblem problem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPlanned501 = problem.isNotImplemented;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isPlanned501 ? const Color(0xFFDCEBFF) : scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPlanned501 ? Icons.info_outline : Icons.error_outline,
                color: isPlanned501
                    ? const Color(0xFF0F4C81)
                    : scheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'HTTP ${problem.status} • ${problem.code}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w800,
                    color: isPlanned501
                        ? const Color(0xFF0F4C81)
                        : scheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            problem.userMessage,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isPlanned501
                  ? const Color(0xFF0F4C81)
                  : scheme.onErrorContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
