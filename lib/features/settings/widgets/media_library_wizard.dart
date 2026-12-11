import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/settings/data/storage_connections_api.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/widgets/connection_directory_picker.dart';
import 'package:sakuramedia/features/settings/widgets/media_library_form.dart';
import 'package:sakuramedia/features/settings/widgets/media_library_scan_settings_fields.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/provider_config_form.dart';
import 'package:sakuramedia/features/settings/widgets/storage_connection_editor.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/form_submit_state.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

Future<MediaLibraryDto?> showMediaLibraryWizard(
  BuildContext context, {
  required bool mobile,
  required List<StorageConnectionDto> connections,
  required List<StorageProviderCatalogDto> providers,
  MediaLibraryDto? initialLibrary,
}) {
  return showSettingsEditorModal<MediaLibraryDto>(
    context,
    mobile: mobile,
    mobileHeightFactor: 0.85,
    builder: (dismissController) => _MediaLibraryWizard(
      mobile: mobile,
      connections: connections,
      providers: providers,
      initialLibrary: initialLibrary,
      dismissController: dismissController,
    ),
  );
}

class _MediaLibraryWizard extends ConsumerStatefulWidget {
  const _MediaLibraryWizard({
    required this.mobile,
    required this.connections,
    required this.providers,
    required this.initialLibrary,
    required this.dismissController,
  });

  final bool mobile;
  final List<StorageConnectionDto> connections;
  final List<StorageProviderCatalogDto> providers;
  final MediaLibraryDto? initialLibrary;
  final AppModalDismissController dismissController;

  @override
  ConsumerState<_MediaLibraryWizard> createState() =>
      _MediaLibraryWizardState();
}

class _MediaLibraryWizardState extends ConsumerState<_MediaLibraryWizard>
    with FormSubmitState<_MediaLibraryWizard> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _intervalController = TextEditingController();
  late ProviderConfigFormController _managedConfigController;

  late List<StorageConnectionDto> _connections;
  late int? _connectionId;
  late String _libraryMode;
  late String _contentKind;
  late String _defaultViewMode;
  final List<MediaLibraryScanRootItem> _scanRoots =
      <MediaLibraryScanRootItem>[];
  bool _autoScanEnabled = true;
  bool _preferLocalNfo = true;
  bool _fallbackOnlineScrape = true;
  bool _lockNfoMetadata = true;
  bool _importExtrafanart = false;
  bool _importSubtitles = true;

  bool get _isEdit => widget.initialLibrary != null;

  @override
  bool get usesMobileFormValidation => widget.mobile;

  StorageConnectionDto? get _selectedConnection {
    for (final conn in _connections) {
      if (conn.id == _connectionId) return conn;
    }
    return null;
  }

  StorageProviderCatalogDto? get _selectedProvider {
    final conn = _selectedConnection;
    if (conn == null) return null;
    for (final p in widget.providers) {
      if (p.providerKey == conn.providerKey) return p;
    }
    return null;
  }

  bool get _isCloudProvider {
    final key = _selectedConnection?.providerKey;
    return key != null && key != 'local';
  }

  bool get _supportsExternalScanSidecars =>
      _selectedConnection?.supportsExternalScanSidecars ?? false;

  @override
  void initState() {
    super.initState();
    _connections = List<StorageConnectionDto>.from(widget.connections);
    final initial = widget.initialLibrary;
    _nameController.text = initial?.name ?? '';
    _connectionId =
        initial?.connectionId ??
        (_connections.isNotEmpty ? _connections.first.id : null);
    _libraryMode = initial?.libraryMode ?? 'managed';
    _contentKind = initial?.contentKind ?? 'jav';
    _defaultViewMode = initial?.defaultViewMode ?? 'auto';

    final scanCfg = initial?.scanSettings ?? const <String, dynamic>{};
    final allowSidecars = _supportsExternalScanSidecars;
    _autoScanEnabled = scanCfg['auto_scan_enabled'] as bool? ?? true;
    final defaultInterval = _isCloudProvider ? 1440 : 30;
    _intervalController.text =
        '${scanCfg['scan_interval_minutes'] ?? defaultInterval}';
    _preferLocalNfo =
        allowSidecars && (scanCfg['prefer_local_nfo'] as bool? ?? true);
    _fallbackOnlineScrape = scanCfg['fallback_online_scrape'] as bool? ?? true;
    _lockNfoMetadata =
        allowSidecars && (scanCfg['lock_nfo_metadata'] as bool? ?? true);
    _importExtrafanart =
        allowSidecars &&
        (scanCfg['import_sidecar_extrafanart'] as bool? ?? false);
    _importSubtitles =
        allowSidecars && (scanCfg['import_sidecar_subtitles'] as bool? ?? true);

    final rawRoots = initial?.libraryConfig['scan_roots'];
    if (rawRoots is List) {
      for (final item in rawRoots) {
        if (item is Map && item['root_ref'] is Map) {
          _scanRoots.add(
            MediaLibraryScanRootItem(
              rootKey: item['root_key'] as String?,
              rootRef: Map<String, dynamic>.from(item['root_ref'] as Map),
              displayPath: item['display_path'] as String? ?? '',
            ),
          );
        }
      }
    }
    _managedConfigController = _buildManagedConfigController(
      initial?.libraryConfig,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _intervalController.dispose();
    _managedConfigController.dispose();
    super.dispose();
  }

  ProviderConfigFormController _buildManagedConfigController(
    Map<String, dynamic>? initialValues,
  ) {
    return ProviderConfigFormController(
      fields:
          _selectedProvider?.managedLibraryConfigFields ??
          const <ProviderConfigFieldDto>[],
      initialConfig: initialValues ?? const <String, dynamic>{},
    );
  }

  void _rebuildManagedControllers(Map<String, dynamic>? initialValues) {
    _managedConfigController.dispose();
    _managedConfigController = _buildManagedConfigController(initialValues);
  }

  void _syncDefaultsForSelectedConnection() {
    final allowSidecars = _supportsExternalScanSidecars;
    _intervalController.text = _isCloudProvider ? '1440' : '30';
    _preferLocalNfo = allowSidecars;
    _lockNfoMetadata = allowSidecars;
    _importExtrafanart = false;
    _importSubtitles = allowSidecars;
  }

  void _selectConnection(int? nextId) {
    if (nextId == null || nextId == _connectionId) return;
    setState(() {
      _connectionId = nextId;
      _scanRoots.clear();
      if (!(_selectedConnection?.supportsExternalScan ?? false)) {
        _libraryMode = 'managed';
      }
      _syncDefaultsForSelectedConnection();
      _rebuildManagedControllers(null);
    });
  }

  Future<void> _createConnectionInline() async {
    final created = await showStorageConnectionEditor(
      context,
      mobile: widget.mobile,
      providers: widget.providers,
    );
    if (!mounted || created == null) return;
    setState(() {
      if (!_connections.any((c) => c.id == created.id)) {
        _connections = <StorageConnectionDto>[..._connections, created];
      }
      _connectionId = created.id;
      _scanRoots.clear();
      if (!created.supportsExternalScan) {
        _libraryMode = 'managed';
      }
      _syncDefaultsForSelectedConnection();
      _rebuildManagedControllers(null);
    });
  }

  String? get _localAllowedRootPath {
    final conn = _selectedConnection;
    if (conn == null || conn.providerKey != 'local') return null;
    final raw = conn.connectionConfig['allowed_root_path'];
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _pickScanFolder() async {
    final conn = _selectedConnection;
    if (conn == null) return;
    final picked = await showConnectionDirectoryPicker(
      context,
      connectionId: conn.id,
      connectionName: conn.name,
      rootDisplayPath: _localAllowedRootPath,
    );
    if (!mounted || picked == null) return;
    if (_scanRoots.any((item) => item.displayPath == picked.displayPath)) {
      return;
    }
    setState(() {
      _scanRoots.add(
        MediaLibraryScanRootItem(
          rootRef: picked.rootRef,
          displayPath: picked.displayPath,
        ),
      );
    });
  }

  Future<void> _pickManagedDirectory(ProviderConfigFieldDto field) async {
    final conn = _selectedConnection;
    if (conn == null) return;
    final picked = await showConnectionDirectoryPicker(
      context,
      connectionId: conn.id,
      connectionName: conn.name,
      rootDisplayPath: _localAllowedRootPath,
    );
    if (!mounted || picked == null) return;
    final controller = _managedConfigController.controllers[field.key];
    if (controller == null) return;
    setState(() {
      controller.text = picked.displayPath;
    });
  }

  Future<void> _submit() async {
    if (isSubmitting || !validateForm()) return;
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    final conn = _selectedConnection;
    if (conn == null) {
      showToast(
        l10n.mediaLibraryWizardNoConnection,
        tone: AppToastTone.warning,
      );
      return;
    }

    final Map<String, dynamic> libConfig;
    Map<String, dynamic>? scanSettings;
    if (_libraryMode == 'external_scan') {
      if (_scanRoots.isEmpty) {
        showToast(l10n.mediaLibraryScanRootsEmpty, tone: AppToastTone.warning);
        return;
      }
      final parsedInterval = int.tryParse(_intervalController.text.trim());
      final resolvedInterval =
          (parsedInterval != null &&
              parsedInterval >= 5 &&
              parsedInterval <= 43200)
          ? parsedInterval
          : 1440;
      libConfig = <String, dynamic>{
        'scan_roots': _scanRoots.map((e) => e.toJson()).toList(),
      };
      final allowSidecars = _supportsExternalScanSidecars;
      scanSettings = <String, dynamic>{
        'auto_scan_enabled': _autoScanEnabled,
        'scan_interval_minutes': resolvedInterval,
        if (_contentKind == 'jav') ...{
          'prefer_local_nfo': allowSidecars && _preferLocalNfo,
          'fallback_online_scrape': _fallbackOnlineScrape,
          'lock_nfo_metadata':
              allowSidecars && _preferLocalNfo && _lockNfoMetadata,
          'import_sidecar_extrafanart': allowSidecars && _importExtrafanart,
          'import_sidecar_subtitles': allowSidecars && _importSubtitles,
        },
      };
    } else {
      libConfig = _managedConfigController.toSparseProviderConfig(
        isEditing: _isEdit,
        initialConfig:
            widget.initialLibrary?.libraryConfig ?? const <String, dynamic>{},
      );
    }

    setSubmitting(true);
    try {
      final MediaLibraryDto saved;
      if (_isEdit) {
        saved = await ref
            .read(mediaLibrariesProvider.notifier)
            .updateLibrary(
              libraryId: widget.initialLibrary!.id,
              payload: UpdateMediaLibraryPayload(
                name: name,
                libraryConfig: libConfig,
                scanSettings: scanSettings,
                defaultViewMode: _defaultViewMode,
              ),
            );
      } else {
        saved = await ref
            .read(mediaLibrariesProvider.notifier)
            .create(
              CreateMediaLibraryPayload(
                name: name,
                connectionId: conn.id,
                libraryMode: _libraryMode,
                contentKind: _libraryMode == 'external_scan'
                    ? _contentKind
                    : null,
                libraryConfig: libConfig,
                scanSettings: scanSettings,
                defaultViewMode: _defaultViewMode,
              ),
            );
      }
      if (!mounted) return;
      showToast(l10n.commonSaved, tone: AppToastTone.success);
      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaLibrarySaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setSubmitting(false);
    }
  }

  Widget _buildConnectionPicker(
    BuildContext context,
    AppLocalizations l10n,
    AppSpacing spacing,
  ) {
    final selectField = AppSelectField<int>(
      label: l10n.mediaLibraryWizardConnectionStep,
      value: _connectionId,
      items: [
        for (final item in _connections)
          DropdownMenuItem<int>(
            value: item.id,
            child: Text(
              '${item.name} (${item.providerDisplayName ?? item.providerKey})',
            ),
          ),
      ],
      onChanged: (!_isEdit && !isSubmitting) ? _selectConnection : null,
    );
    final createButton = !_isEdit
        ? AppButton(
            label: l10n.mediaLibraryWizardCreateConnectionInline,
            variant: AppButtonVariant.secondary,
            icon: const Icon(Icons.add_rounded),
            onPressed: isSubmitting ? null : _createConnectionInline,
          )
        : null;

    if (widget.mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          selectField,
          if (createButton != null) ...[
            SizedBox(height: spacing.sm),
            Align(alignment: Alignment.centerLeft, child: createButton),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: selectField),
        if (createButton != null) ...[
          SizedBox(width: spacing.sm),
          createButton,
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final conn = _selectedConnection;
    final provider = _selectedProvider;
    final supportsScan = conn?.supportsExternalScan ?? false;

    return SettingsEditorFormSheet(
      mobile: widget.mobile,
      formKey: formKey,
      title: _isEdit ? l10n.mediaLibraryEditTitle : l10n.mediaLibraryAdd,
      isSubmitting: isSubmitting,
      dismissController: widget.dismissController,
      onSubmit: _submit,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_connections.isEmpty) ...[
            AppNoticeCard(
              leadingIcon: Icons.cloud_off_outlined,
              description: l10n.mediaLibraryWizardNoConnection,
            ),
            SizedBox(height: spacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton(
                label: l10n.mediaLibraryWizardCreateConnectionInline,
                variant: AppButtonVariant.primary,
                icon: const Icon(Icons.add_rounded),
                onPressed: isSubmitting ? null : _createConnectionInline,
              ),
            ),
            SizedBox(height: spacing.md),
          ],
          MediaLibraryFormFields(
            nameController: _nameController,
            enabled: !isSubmitting,
            autovalidateMode: autovalidateMode,
          ),
          SizedBox(height: spacing.md),
          if (_connections.isNotEmpty)
            _buildConnectionPicker(context, l10n, spacing),
          SizedBox(height: spacing.md),
          AppSelectField<String>(
            label: l10n.mediaLibraryWizardModeStep,
            value: _libraryMode,
            items: [
              DropdownMenuItem<String>(
                value: 'managed',
                child: Text(l10n.mediaLibraryModeManaged),
              ),
              if (supportsScan || _libraryMode == 'external_scan')
                DropdownMenuItem<String>(
                  value: 'external_scan',
                  child: Text(l10n.mediaLibraryModeExternalScan),
                ),
            ],
            onChanged: (!_isEdit && !isSubmitting && supportsScan)
                ? (next) {
                    if (next != null) setState(() => _libraryMode = next);
                  }
                : null,
          ),
          SizedBox(height: spacing.sm),
          Text(
            _libraryMode == 'external_scan'
                ? l10n.mediaLibraryModeExternalScanDesc
                : l10n.mediaLibraryModeManagedDesc,
            style: context.appText.caption,
          ),
          if (_libraryMode == 'external_scan') ...[
            SizedBox(height: spacing.md),
            MediaLibraryScanSettingsFields(
              isEdit: _isEdit,
              isSubmitting: isSubmitting,
              isCloudProvider: _isCloudProvider,
              supportsSidecars: _supportsExternalScanSidecars,
              contentKind: _contentKind,
              defaultViewMode: _defaultViewMode,
              scanRoots: _scanRoots,
              autoScanEnabled: _autoScanEnabled,
              intervalController: _intervalController,
              preferLocalNfo: _preferLocalNfo,
              fallbackOnlineScrape: _fallbackOnlineScrape,
              lockNfoMetadata: _lockNfoMetadata,
              importExtrafanart: _importExtrafanart,
              importSubtitles: _importSubtitles,
              autovalidateMode: autovalidateMode,
              onContentKindChanged: (next) => setState(() {
                _contentKind = next;
                if (next == 'jav') _defaultViewMode = 'auto';
              }),
              onDefaultViewModeChanged: (next) =>
                  setState(() => _defaultViewMode = next),
              onAddScanRoot: _pickScanFolder,
              onRemoveScanRoot: (index) =>
                  setState(() => _scanRoots.removeAt(index)),
              onAutoScanChanged: (val) =>
                  setState(() => _autoScanEnabled = val),
              onIntervalChanged: () => setState(() {}),
              onPreferLocalNfoChanged: (val) => setState(() {
                _preferLocalNfo = val;
                if (!val) _lockNfoMetadata = false;
              }),
              onFallbackOnlineScrapeChanged: (val) =>
                  setState(() => _fallbackOnlineScrape = val),
              onLockNfoMetadataChanged: (val) =>
                  setState(() => _lockNfoMetadata = val),
              onImportExtrafanartChanged: (val) =>
                  setState(() => _importExtrafanart = val),
              onImportSubtitlesChanged: (val) =>
                  setState(() => _importSubtitles = val),
            ),
          ] else if (provider != null &&
              provider.managedLibraryConfigFields.any((f) => !f.readOnly)) ...[
            SizedBox(height: spacing.md),
            ProviderConfigFormFields(
              controller: _managedConfigController,
              enabled: !isSubmitting,
              autovalidateMode: autovalidateMode,
              isEditing: _isEdit,
              fieldSpacing: spacing.md,
              onPickDirectory: (conn?.supportsConnectionBrowse ?? false)
                  ? _pickManagedDirectory
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}
