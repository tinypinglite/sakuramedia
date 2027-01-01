import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/validation/url_validators.dart';
import 'package:sakuramedia/features/activity/widgets/activity_job_trigger.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/strm_export_api.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/providers/strm_export_provider.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/strm_export_cards.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

const _placeholderSettings = StrmExportSettingsDto(
  enabled: false,
  exportRootPath: '/data/strm',
  baseUrl: 'https://media.example.com',
  libraryIds: <int>[],
  exportExtrafanart: false,
  secretRotatedAt: null,
  cronExpr: '*/30 * * * *',
  lastTaskRun: null,
);

/// STRM 导出设置页（桌面设置分类与移动设置子页共享）。
class StrmExportPage extends ConsumerStatefulWidget {
  const StrmExportPage({
    super.key,
    required this.mobile,
    this.active = true,
    this.onDirtyChanged,
  });

  final bool mobile;
  final bool active;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<StrmExportPage> createState() => _StrmExportPageState();
}

class _StrmExportPageState extends ConsumerState<StrmExportPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _exportRootPathController =
      TextEditingController();
  final TextEditingController _baseUrlController = TextEditingController();

  AppMobileSubpageBackInterceptorController? _backInterceptor;
  late final AppMobileSubpageBackHandler _backHandler = _handleMobileBack;

  bool _hasHydrated = false;
  bool _hasAttemptedSubmit = false;
  bool _enabled = false;
  bool _exportExtrafanart = false;
  StrmExportNfoNaming _nfoNaming = StrmExportNfoNaming.movieNfo;
  List<int> _selectedLibraryIds = <int>[];
  bool _isSaving = false;
  bool _isTriggeringSync = false;
  bool _lastReportedDirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.mobile) return;
    final interceptor = AppMobileSubpageBackInterceptor.maybeOf(context);
    if (identical(interceptor, _backInterceptor)) return;
    _backInterceptor?.detach(_backHandler);
    _backInterceptor = interceptor;
    interceptor?.attach(_backHandler);
    interceptor?.setCanPop(!_lastReportedDirty);
  }

  @override
  void didUpdateWidget(covariant StrmExportPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active && !widget.mobile) {
      _hasHydrated = false;
      _hasAttemptedSubmit = false;
      if (_lastReportedDirty) {
        _lastReportedDirty = false;
        // 避免在 build/didUpdateWidget 期间同步触发父级 setState。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_lastReportedDirty) {
            widget.onDirtyChanged?.call(false);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _backInterceptor?.detach(_backHandler);
    _exportRootPathController.dispose();
    _baseUrlController.dispose();
    super.dispose();
  }

  Future<bool> _handleMobileBack() async {
    if (!_lastReportedDirty) return true;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.configUnsavedChangesTitle,
      message: l10n.strmExportDiscardMessage,
      confirmLabel: l10n.configLeaveConfirm,
    );
    if (!mounted || !confirmed) return false;
    _setReportedDirty(false);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active && !widget.mobile) return const SizedBox.shrink();

    ref.listen<AsyncValue<StrmExportSettingsDto>>(strmExportSettingsProvider, (
      prev,
      next,
    ) {
      if (next is AsyncLoading && !next.hasValue) {
        _hasHydrated = false;
        _setReportedDirty(false);
        return;
      }
      if (!_hasHydrated && next is AsyncData<StrmExportSettingsDto>) {
        setState(() => _hydrate(next.value));
        _syncDirty(next.value);
      }
    });

    final asyncSettings = ref.watch(strmExportSettingsProvider);
    final asyncLibraries = ref.watch(mediaLibrariesProvider);
    if (!_hasHydrated && asyncSettings is AsyncData<StrmExportSettingsDto>) {
      _hydrate(asyncSettings.value);
    }

    final content = _buildContent(context, asyncSettings, asyncLibraries);
    if (widget.mobile) {
      return MobileConfigRefreshBody(onRefresh: _refresh, child: content);
    }
    return AppPageRefreshScope(onRefresh: _refresh, child: content);
  }

  Widget _buildContent(
    BuildContext context,
    AsyncValue<StrmExportSettingsDto> asyncSettings,
    AsyncValue<List<MediaLibraryDto>> asyncLibraries,
  ) {
    final l10n = AppLocalizations.of(context);
    if (asyncSettings.hasError && !asyncSettings.hasValue) {
      final message = apiErrorMessage(
        asyncSettings.error!,
        fallback: l10n.strmExportLoadFailedFallback,
        l10n: l10n,
      );
      if (widget.mobile) {
        return AppMobileSectionError(
          title: l10n.strmExportLoadFailed,
          message: message,
          onRetry: _reload,
        );
      }
      return AppSectionError(
        title: l10n.strmExportLoadFailed,
        message: message,
        onRetry: _reload,
      );
    }

    final isLoading = asyncSettings.isLoading && !asyncSettings.hasValue;
    final settings = asyncSettings.value ?? _placeholderSettings;
    final isDirty = _computeDirty(asyncSettings.value);
    final spacing = context.appSpacing;

    return AppSkeletonizer(
      enabled: isLoading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildBasicConfigCard(
            context,
            settings: settings,
            asyncLibraries: asyncLibraries,
            isDirty: isDirty,
            isLoading: isLoading,
          ),
          SizedBox(height: spacing.xl),
          StrmExportSyncCard(
            settings: settings,
            mobile: widget.mobile,
            isDirty: isDirty,
            isLoading: isLoading,
            isTriggering: _isTriggeringSync,
            onTriggerSync: _triggerSync,
          ),
          SizedBox(height: spacing.xl),
          StrmExportSecurityCard(
            settings: settings,
            mobile: widget.mobile,
            isLoading: isLoading || _isSaving,
            onResetSecret: _confirmResetSecret,
          ),
        ],
      ),
    );
  }

  Widget _buildBasicConfigCard(
    BuildContext context, {
    required StrmExportSettingsDto settings,
    required AsyncValue<List<MediaLibraryDto>> asyncLibraries,
    required bool isDirty,
    required bool isLoading,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final disabled = isLoading || _isSaving;

    final saveButton = AppButton(
      label: l10n.commonSave,
      variant: AppButtonVariant.primary,
      size: widget.mobile ? AppButtonSize.medium : AppButtonSize.small,
      isLoading: _isSaving,
      onPressed: disabled || !isDirty ? null : () => _save(settings),
    );

    return AppContentCard(
      title: l10n.strmExportBasicConfigTitle,
      padding: EdgeInsets.all(spacing.lg),
      headerBottomSpacing: spacing.md,
      headerTrailing: isDirty
          ? AppPill(label: l10n.configUnsavedBadge, tone: AppPillTone.warning)
          : null,
      child: Form(
        key: _formKey,
        autovalidateMode: _hasAttemptedSubmit
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSettingCell(
              padding: EdgeInsets.symmetric(vertical: spacing.sm),
              title: l10n.strmExportEnabledTitle,
              subtitle: l10n.strmExportEnabledSubtitle,
              subtitleMaxLines: 2,
              onTap: disabled ? null : () => _setEnabled(!_enabled, settings),
              trailing: AppSwitch(
                value: _enabled,
                onChanged: disabled
                    ? null
                    : (value) => _setEnabled(value, settings),
              ),
            ),
            SizedBox(height: spacing.sm),
            AppNoticeCard(
              leadingIcon: Icons.info_outline_rounded,
              title: l10n.strmExportThirdPartyNoticeTitle,
              description: l10n.strmExportThirdPartyNoticeBody,
            ),
            SizedBox(height: spacing.md),
            AppTextField(
              controller: _exportRootPathController,
              label: l10n.strmExportRootPathLabel,
              hintText: '/data/strm',
              helperText: l10n.strmExportRootPathHelper,
              enabled: !disabled,
              validator: (value) => _validateExportRootPath(value, l10n),
              onChanged: (_) => _handleFieldChanged(settings),
            ),
            SizedBox(height: spacing.md),
            AppTextField(
              controller: _baseUrlController,
              label: l10n.strmExportBaseUrlLabel,
              hintText: 'https://media.example.com',
              helperText: l10n.strmExportBaseUrlHelper,
              keyboardType: TextInputType.url,
              enabled: !disabled,
              validator: (value) => _validateBaseUrl(value, l10n),
              onChanged: (_) => _handleFieldChanged(settings),
            ),
            SizedBox(height: spacing.lg),
            _buildLibrariesSelector(
              context,
              settings: settings,
              asyncLibraries: asyncLibraries,
              disabled: disabled,
            ),
            if (settings.nfoNaming != null) ...[
              SizedBox(height: spacing.lg),
              _buildNfoNamingSelector(
                context,
                settings: settings,
                disabled: disabled,
              ),
            ],
            SizedBox(height: spacing.lg),
            Divider(height: 1, thickness: 1, color: context.appColors.divider),
            SizedBox(height: spacing.xs),
            AppSettingCell(
              padding: EdgeInsets.symmetric(vertical: spacing.sm),
              title: l10n.strmExportExtrafanartTitle,
              subtitle: l10n.strmExportExtrafanartSubtitle,
              subtitleMaxLines: 2,
              onTap: disabled
                  ? null
                  : () => _setExportExtrafanart(!_exportExtrafanart, settings),
              trailing: AppSwitch(
                value: _exportExtrafanart,
                onChanged: disabled
                    ? null
                    : (value) => _setExportExtrafanart(value, settings),
              ),
            ),
            SizedBox(height: spacing.lg),
            buildStrmExportCardAction(
              mobile: widget.mobile,
              button: saveButton,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLibrariesSelector(
    BuildContext context, {
    required StrmExportSettingsDto settings,
    required AsyncValue<List<MediaLibraryDto>> asyncLibraries,
    required bool disabled,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final libraries = asyncLibraries.value ?? const <MediaLibraryDto>[];
    final knownIds = <int>{for (final library in libraries) library.id};
    final unavailableIds = asyncLibraries.hasValue
        ? <int>[
            for (final id in _selectedLibraryIds)
              if (!knownIds.contains(id)) id,
          ]
        : const <int>[];
    final allSelected = _selectedLibraryIds.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.strmExportLibrariesLabel, style: context.appText.caption),
        SizedBox(height: spacing.xs),
        Text(
          l10n.strmExportLibrariesHelper,
          style: context.appText.captionMuted,
        ),
        SizedBox(height: spacing.sm),
        if (asyncLibraries.hasError && !asyncLibraries.hasValue)
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.strmExportLibrariesLoadFailed,
                  style: context.appText.captionError,
                ),
              ),
              SizedBox(width: spacing.sm),
              AppButton(
                label: l10n.commonRetry,
                size: AppButtonSize.xSmall,
                onPressed: () =>
                    ref.read(mediaLibrariesProvider.notifier).reload(),
              ),
            ],
          )
        else ...[
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            children: [
              AppPillButton(
                label: l10n.strmExportAllLibraries,
                isSelected: allSelected,
                tone: allSelected ? AppPillTone.primary : AppPillTone.neutral,
                size: AppPillSize.prominent,
                onTap: disabled ? null : () => _selectAllLibraries(settings),
              ),
              for (final library in libraries)
                AppPillButton(
                  label: library.name,
                  isSelected: _selectedLibraryIds.contains(library.id),
                  tone: _selectedLibraryIds.contains(library.id)
                      ? AppPillTone.primary
                      : AppPillTone.neutral,
                  size: AppPillSize.prominent,
                  onTap: disabled
                      ? null
                      : () => _toggleLibrary(library.id, settings),
                ),
              for (final staleId in unavailableIds)
                AppPillButton(
                  label: '#$staleId',
                  isSelected: true,
                  tone: AppPillTone.warning,
                  size: AppPillSize.prominent,
                  onTap: disabled
                      ? null
                      : () => _toggleLibrary(staleId, settings),
                ),
            ],
          ),
          if (unavailableIds.isNotEmpty) ...[
            SizedBox(height: spacing.sm),
            Text(
              l10n.strmExportUnavailableLibrariesWarning,
              style: context.appText.captionWarning,
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildNfoNamingSelector(
    BuildContext context, {
    required StrmExportSettingsDto settings,
    required bool disabled,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.strmExportNfoNamingLabel, style: context.appText.caption),
        SizedBox(height: spacing.xs),
        Text(
          l10n.strmExportNfoNamingHelper,
          style: context.appText.captionMuted,
        ),
        SizedBox(height: spacing.sm),
        AppSegmentedControl<StrmExportNfoNaming>(
          items: <AppSegmentedItem<StrmExportNfoNaming>>[
            AppSegmentedItem<StrmExportNfoNaming>(
              value: StrmExportNfoNaming.movieNfo,
              label: l10n.strmExportNfoNamingMovieNfo,
            ),
            AppSegmentedItem<StrmExportNfoNaming>(
              value: StrmExportNfoNaming.sameAsStrm,
              label: l10n.strmExportNfoNamingSameAsStrm,
            ),
            AppSegmentedItem<StrmExportNfoNaming>(
              value: StrmExportNfoNaming.both,
              label: l10n.strmExportNfoNamingBoth,
            ),
          ],
          selected: _nfoNaming,
          layout: AppSegmentedLayout.autoWrap,
          enabled: !disabled,
          onChanged: (value) => _setNfoNaming(value, settings),
        ),
      ],
    );
  }

  void _hydrate(StrmExportSettingsDto settings) {
    _hasHydrated = true;
    _hasAttemptedSubmit = false;
    _enabled = settings.enabled;
    _exportRootPathController.text = settings.exportRootPath;
    _baseUrlController.text = settings.baseUrl;
    _selectedLibraryIds = List<int>.of(settings.libraryIds);
    _exportExtrafanart = settings.exportExtrafanart;
    _nfoNaming = settings.nfoNaming ?? StrmExportNfoNaming.movieNfo;
  }

  bool _computeDirty(StrmExportSettingsDto? saved) {
    if (!_hasHydrated || saved == null) return false;
    final savedLibraries = saved.libraryIds.toSet();
    final draftLibraries = _selectedLibraryIds.toSet();
    return _enabled != saved.enabled ||
        _exportRootPathController.text.trim() != saved.exportRootPath ||
        _baseUrlController.text.trim() != saved.baseUrl ||
        _exportExtrafanart != saved.exportExtrafanart ||
        (saved.nfoNaming != null && _nfoNaming != saved.nfoNaming) ||
        savedLibraries.length != draftLibraries.length ||
        !savedLibraries.containsAll(draftLibraries);
  }

  void _syncDirty(StrmExportSettingsDto? saved) {
    _setReportedDirty(_computeDirty(saved));
  }

  void _setReportedDirty(bool dirty) {
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    _backInterceptor?.setCanPop(!dirty);
    widget.onDirtyChanged?.call(dirty);
  }

  void _handleFieldChanged(StrmExportSettingsDto saved) {
    setState(() {});
    _syncDirty(saved);
  }

  void _setEnabled(bool value, StrmExportSettingsDto saved) {
    setState(() => _enabled = value);
    _syncDirty(saved);
    if (_hasAttemptedSubmit) {
      // 关闭开关后立刻重校验，清除此前开启态留下的必填红字。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _formKey.currentState?.validate();
      });
    }
  }

  void _setExportExtrafanart(bool value, StrmExportSettingsDto saved) {
    setState(() => _exportExtrafanart = value);
    _syncDirty(saved);
  }

  void _setNfoNaming(StrmExportNfoNaming value, StrmExportSettingsDto saved) {
    if (_nfoNaming == value) return;
    setState(() => _nfoNaming = value);
    _syncDirty(saved);
  }

  void _selectAllLibraries(StrmExportSettingsDto saved) {
    if (_selectedLibraryIds.isEmpty) return;
    setState(() => _selectedLibraryIds = <int>[]);
    _syncDirty(saved);
  }

  void _toggleLibrary(int libraryId, StrmExportSettingsDto saved) {
    setState(() {
      final next = List<int>.of(_selectedLibraryIds);
      if (!next.remove(libraryId)) {
        next.add(libraryId);
      }
      _selectedLibraryIds = next;
    });
    _syncDirty(saved);
  }

  String? _validateExportRootPath(String? value, AppLocalizations l10n) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return _enabled ? l10n.strmExportRootPathRequired : null;
    }
    if (!trimmed.startsWith('/')) {
      return l10n.strmExportRootPathMustBeAbsolute;
    }
    final normalizedSlashes = trimmed.replaceAll('\\', '/');
    if (trimmed.contains('\x00') ||
        normalizedSlashes.split('/').contains('..') ||
        normalizedSlashes.replaceAll(RegExp(r'/+'), '/') == '/') {
      return l10n.strmExportRootPathInvalid;
    }
    return null;
  }

  String? _validateBaseUrl(String? value, AppLocalizations l10n) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return _enabled ? l10n.strmExportBaseUrlRequired : null;
    }
    if (RegExp(r'\s').hasMatch(trimmed) ||
        trimmed.contains('?') ||
        trimmed.contains('#') ||
        trimmed.contains(';') ||
        !isValidHttpUrl(trimmed)) {
      return l10n.strmExportBaseUrlInvalid;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return l10n.strmExportBaseUrlInvalid;
    }
    return null;
  }

  Future<void> _reload() =>
      ref.read(strmExportSettingsProvider.notifier).reload();

  Future<void> _refresh() async {
    if (_isSaving || ref.read(strmExportSettingsProvider).isLoading) return;
    if (_lastReportedDirty) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configUnsavedChangesTitle,
        message: l10n.configUnsavedChangesMessage,
        confirmLabel: l10n.commonRefresh,
      );
      if (!confirmed || !mounted) return;
    }
    final results = await Future.wait<String?>(<Future<String?>>[
      ref.read(strmExportSettingsProvider.notifier).refresh(),
      ref.read(mediaLibrariesProvider.notifier).refresh(),
    ]);
    if (!mounted) return;
    final settingsError = results[0];
    final librariesError = results[1];
    if (settingsError != null) {
      showToast(settingsError, tone: AppToastTone.error);
      return;
    }
    final latest = ref.read(strmExportSettingsProvider).value;
    if (latest != null) {
      setState(() => _hydrate(latest));
      _syncDirty(latest);
    }
    if (librariesError != null) {
      showToast(librariesError, tone: AppToastTone.error);
    }
  }

  Future<void> _save(StrmExportSettingsDto saved) async {
    if (_isSaving) return;
    if (!_hasAttemptedSubmit) {
      setState(() => _hasAttemptedSubmit = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      final updated = await ref
          .read(strmExportSettingsProvider.notifier)
          .save(<String, dynamic>{
            'enabled': _enabled,
            'export_root_path': _exportRootPathController.text.trim(),
            'base_url': _baseUrlController.text.trim(),
            'library_ids': List<int>.of(_selectedLibraryIds),
            'export_extrafanart': _exportExtrafanart,
            if (saved.nfoNaming != null) 'nfo_naming': _nfoNaming.apiValue,
          });
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _hydrate(updated);
      });
      _syncDirty(updated);
      showToast(
        AppLocalizations.of(context).strmExportSaved,
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() => _isSaving = false);
      showToast(
        apiErrorMessage(error, fallback: l10n.strmExportSaveFailed, l10n: l10n),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _triggerSync() async {
    if (_isTriggeringSync) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isTriggeringSync = true);
    try {
      final ok = await triggerActivityJobWithToast(
        context,
        trigger: () => ref
            .read(activityApiProvider)
            .triggerJob(taskKey: 'strm_export_sync'),
        successMessage: l10n.strmExportSyncTriggered,
        conflictMessage: l10n.strmExportSyncRunning,
        failureFallback: l10n.strmExportSyncTriggerFailed,
      );
      if (ok && mounted) await _reload();
    } finally {
      if (mounted) {
        setState(() => _isTriggeringSync = false);
      }
    }
  }

  Future<void> _confirmResetSecret() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.strmExportResetSecretDialogTitle,
      message: l10n.strmExportResetSecretDialogMessage,
      confirmLabel: l10n.strmExportResetSecretConfirm,
      danger: true,
      onConfirm: () async {
        await ref.read(strmExportSettingsProvider.notifier).resetSecret();
      },
      failureFallback: l10n.strmExportResetSecretFailed,
    );
    if (!confirmed || !mounted) return;
    showToast(l10n.strmExportResetSecretSuccess, tone: AppToastTone.warning);
  }
}
