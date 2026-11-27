import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/validation/url_validators.dart';
import 'package:sakuramedia/features/configuration/data/api/config_api.dart';
import 'package:sakuramedia/features/configuration/data/dto/config_dto.dart';
import 'package:sakuramedia/features/status/presentation/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

class DesktopAdvancedSettingsSection extends ConsumerStatefulWidget {
  const DesktopAdvancedSettingsSection({
    super.key,
    required this.active,
    this.onDirtyChanged,
  });

  final bool active;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<DesktopAdvancedSettingsSection> createState() =>
      _DesktopAdvancedSettingsSectionState();
}

class _DesktopAdvancedSettingsSectionState
    extends ConsumerState<DesktopAdvancedSettingsSection> {
  final Map<_AdvancedCardKind, GlobalKey<FormState>> _formKeys = {
    for (final kind in _AdvancedCardKind.values) kind: GlobalKey<FormState>(),
  };
  final TextEditingController _allowedMinVideoFileSizeController =
      TextEditingController();
  final TextEditingController _workerDefaultConcurrencyController =
      TextEditingController();
  final Map<String, TextEditingController> _cronControllers = {
    for (final key in AdvancedSchedulerConfigDto.cronKeys)
      key: TextEditingController(),
  };
  final TextEditingController _qdrantUrl = TextEditingController();
  final TextEditingController _qdrantKey = TextEditingController();
  final TextEditingController _inferenceUrl = TextEditingController();
  final TextEditingController _inferenceKey = TextEditingController();

  final Set<_AdvancedCardKind> _dirtyCards = <_AdvancedCardKind>{};
  final Set<_AdvancedCardKind> _savingCards = <_AdvancedCardKind>{};

  bool _hasOptionalServices = false;
  bool _qdrantEnabled = false;
  bool _imageSearchEnabled = false;
  bool _initialized = false;
  bool _isLoading = false;
  String? _errorMessage;
  String _loggingLevel = _defaultLoggingLevel;
  String _savedLoggingLevel = _defaultLoggingLevel;

  ConfigApi get _api => ref.read(configApiProvider);

  @override
  void initState() {
    super.initState();
    if (widget.active) unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant DesktopAdvancedSettingsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_initialized && !_isLoading) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _qdrantUrl.dispose();
    _qdrantKey.dispose();
    _inferenceUrl.dispose();
    _inferenceKey.dispose();
    _allowedMinVideoFileSizeController.dispose();
    _workerDefaultConcurrencyController.dispose();
    for (final controller in _cronControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized && !widget.active) return const SizedBox.shrink();
    final content = _buildContent(context);
    return widget.active
        ? AppPageRefreshScope(onRefresh: _refresh, child: content)
        : content;
  }

  Widget _buildContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_isLoading && _errorMessage != null) {
      return AppSectionError(
        title: l10n.errorAdvancedSettingsLoadFailed,
        message: _errorMessage!,
        onRetry: _load,
      );
    }

    final spacing = context.appSpacing;
    return AppSkeletonizer(
      enabled: _isLoading && !_initialized,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildMediaCard(context),
          SizedBox(height: spacing.xl),
          if (_hasOptionalServices || _isLoading) ...[
            _buildOptionalServicesCard(context),
            SizedBox(height: spacing.xl),
          ],
          _buildSchedulerCard(context),
          SizedBox(height: spacing.xl),
          _buildOtherCard(context),
        ],
      ),
    );
  }

  Widget _buildOptionalServicesCard(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final saving = _savingCards.contains(_AdvancedCardKind.optionalServices);
    return _AdvancedCard(
      cardKey: const Key('configuration-optional-services-card'),
      title: l10n.configOptionalServicesTitle,
      formKey: _formKeys[_AdvancedCardKind.optionalServices]!,
      dirty: _dirtyCards.contains(_AdvancedCardKind.optionalServices),
      saving: saving,
      saveButtonKey: const Key('configuration-optional-services-save'),
      onSave: _saveOptionalServices,
      children: [
        _CardTip(
          icon: Icons.info_outline_rounded,
          message: l10n.configOptionalServicesTip,
        ),
        SizedBox(height: spacing.md),
        ..._buildOptionalServiceSection(
          context,
          switchKey: const Key('configuration-qdrant-enabled'),
          title: l10n.configQdrantEnabledTitle,
          subtitle: l10n.configQdrantEnabledSubtitle,
          enabled: _qdrantEnabled,
          saving: saving,
          onToggle: saving ? null : _changeQdrantEnabled,
          urlFieldKey: const Key('configuration-qdrant-url'),
          urlController: _qdrantUrl,
          urlLabel: l10n.configQdrantUrlLabel,
          urlHint: 'http://qdrant:6333',
          keyController: _qdrantKey,
          keyLabel: l10n.configQdrantApiKeyLabel,
        ),
        SizedBox(height: spacing.md),
        ..._buildOptionalServiceSection(
          context,
          switchKey: const Key('configuration-image-search-enabled'),
          title: l10n.configImageSearchEnabledTitle,
          subtitle: _qdrantEnabled
              ? l10n.configImageSearchEnabledSubtitle
              : l10n.configImageSearchRequiresQdrant,
          enabled: _imageSearchEnabled,
          saving: saving,
          onToggle: saving || !_qdrantEnabled
              ? null
              : (value) {
                  setState(() => _imageSearchEnabled = value);
                  _markDirty(_AdvancedCardKind.optionalServices);
                },
          urlFieldKey: const Key('configuration-inference-url'),
          urlController: _inferenceUrl,
          urlLabel: l10n.configEmbeddingUrlLabel,
          urlHint: 'http://siglip2-embed:8080',
          keyController: _inferenceKey,
          keyLabel: l10n.configEmbeddingApiKeyLabel,
        ),
      ],
    );
  }

  List<Widget> _buildOptionalServiceSection(
    BuildContext context, {
    required Key switchKey,
    required String title,
    required String subtitle,
    required bool enabled,
    required bool saving,
    required ValueChanged<bool>? onToggle,
    required Key urlFieldKey,
    required TextEditingController urlController,
    required String urlLabel,
    required String urlHint,
    required TextEditingController keyController,
    required String keyLabel,
  }) {
    final l10n = AppLocalizations.of(context);
    return [
      AppSettingCell(
        padding: EdgeInsets.symmetric(vertical: context.appSpacing.md),
        title: title,
        subtitle: subtitle,
        onTap: onToggle == null ? null : () => onToggle(!enabled),
        trailing: AppSwitch(
          key: switchKey,
          value: enabled,
          onChanged: onToggle,
        ),
      ),
      if (enabled)
        _buildFieldGrid(
          context,
          children: [
            AppTextField(
              controller: urlController,
              label: urlLabel,
              hintText: urlHint,
              helperText: l10n.configComposeDefaultHelper,
              fieldKey: urlFieldKey,
              enabled: !saving,
              validator: (value) => isValidHttpUrl(value ?? '')
                  ? null
                  : l10n.configInvalidHttpUrl,
              onChanged: (_) => _markDirty(_AdvancedCardKind.optionalServices),
            ),
            AppPasswordField(
              controller: keyController,
              label: keyLabel,
              enabled: !saving,
              onChanged: (_) => _markDirty(_AdvancedCardKind.optionalServices),
            ),
          ],
        ),
    ];
  }

  Future<void> _changeQdrantEnabled(bool value) async {
    final l10n = AppLocalizations.of(context);
    if (!value && _imageSearchEnabled) {
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configDisableVectorTitle,
        message: l10n.configDisableVectorMessage,
        confirmLabel: l10n.configDisableVectorConfirm,
      );
      if (!confirmed || !mounted) return;
    }
    setState(() {
      _qdrantEnabled = value;
      if (!value) _imageSearchEnabled = false;
    });
    _markDirty(_AdvancedCardKind.optionalServices);
  }

  Widget _buildMediaCard(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return _AdvancedCard(
      cardKey: const Key('configuration-advanced-media-card'),
      title: l10n.configMediaImportTitle,
      formKey: _formKeys[_AdvancedCardKind.media]!,
      dirty: _dirtyCards.contains(_AdvancedCardKind.media),
      saving: _savingCards.contains(_AdvancedCardKind.media),
      saveButtonKey: const Key('configuration-advanced-media-save-button'),
      onSave: () => _savePartial(
        _AdvancedCardKind.media,
        () => <String, dynamic>{
          'media': <String, dynamic>{
            'allowed_min_video_file_size':
                int.parse(_allowedMinVideoFileSizeController.text.trim()) *
                _bytesPerMegabyte,
          },
        },
        (values) => _applyMedia(values.media),
      ),
      children: [
        _CardTip(
          icon: Icons.info_outline_rounded,
          message: l10n.configMediaImportTip,
        ),
        SizedBox(height: spacing.lg),
        _buildFieldGrid(
          context,
          children: [
            AppTextField(
              fieldKey: const Key(
                'configuration-advanced-min-video-size-field',
              ),
              controller: _allowedMinVideoFileSizeController,
              label: l10n.configMinVideoSizeLabel,
              hintText: l10n.configMinVideoSizeHint,
              helperText: l10n.configMinVideoSizeHelper,
              keyboardType: TextInputType.number,
              suffix: _unitSuffix(context, 'MB'),
              tightSuffix: true,
              validator: (value) {
                final parsed = int.tryParse(value?.trim() ?? '');
                return (parsed == null || parsed <= 0)
                    ? l10n.configPositiveIntRequired(
                        l10n.configMinVideoSizeShort,
                      )
                    : null;
              },
              onChanged: (_) => _markDirty(_AdvancedCardKind.media),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSchedulerCard(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final cronGroups = _buildCronGroups(l10n);
    return _AdvancedCard(
      cardKey: const Key('configuration-advanced-scheduler-card'),
      title: l10n.configSchedulerTitle,
      formKey: _formKeys[_AdvancedCardKind.scheduler]!,
      dirty: _dirtyCards.contains(_AdvancedCardKind.scheduler),
      saving: _savingCards.contains(_AdvancedCardKind.scheduler),
      saveButtonKey: const Key('configuration-advanced-scheduler-save-button'),
      onSave: () => _savePartial(
        _AdvancedCardKind.scheduler,
        () => <String, dynamic>{
          'scheduler': <String, dynamic>{
            'worker_default_concurrency': int.parse(
              _workerDefaultConcurrencyController.text.trim(),
            ),
            for (final key in AdvancedSchedulerConfigDto.cronKeys)
              '${key}_cron': _cronControllers[key]!.text.trim(),
          },
        },
        (values) => _applyScheduler(values.scheduler),
      ),
      children: [
        _CardTip(
          icon: Icons.schedule_outlined,
          message: l10n.configSchedulerTip,
        ),
        SizedBox(height: spacing.lg),
        Text(l10n.configWorkerSectionTitle, style: context.appText.bodyBold),
        SizedBox(height: spacing.md),
        _buildFieldGrid(
          context,
          children: [
            AppTextField(
              fieldKey: const Key(
                'configuration-advanced-worker-default-concurrency-field',
              ),
              controller: _workerDefaultConcurrencyController,
              label: l10n.configWorkerConcurrencyLabel,
              hintText: '4',
              helperText: l10n.configWorkerConcurrencyHelper,
              keyboardType: TextInputType.number,
              suffix: _unitSuffix(context, l10n.configWorkerConcurrencyUnit),
              tightSuffix: true,
              validator: (value) {
                final parsed = int.tryParse(value?.trim() ?? '');
                return (parsed == null ||
                        parsed < _workerConcurrencyMin ||
                        parsed > _workerConcurrencyMax)
                    ? l10n.configWorkerConcurrencyRange(
                        _workerConcurrencyMin,
                        _workerConcurrencyMax,
                      )
                    : null;
              },
              onChanged: (_) => _markDirty(_AdvancedCardKind.scheduler),
            ),
          ],
        ),
        SizedBox(height: spacing.lg),
        for (var i = 0; i < cronGroups.length; i++) ...[
          if (i > 0) SizedBox(height: spacing.lg),
          Text(cronGroups[i].title, style: context.appText.bodyBold),
          SizedBox(height: spacing.md),
          _buildFieldGrid(
            context,
            children: [
              for (final field in cronGroups[i].fields)
                AppTextField(
                  fieldKey: Key(
                    'configuration-advanced-cron-${field.key}-field',
                  ),
                  controller: _cronControllers[field.key],
                  label: field.label,
                  hintText: '0 2 * * *',
                  helperText: field.helper,
                  validator: (value) => _cronError(l10n, value),
                  onChanged: (_) => _markDirty(_AdvancedCardKind.scheduler),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildOtherCard(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return _AdvancedCard(
      cardKey: const Key('configuration-advanced-other-card'),
      title: l10n.configLoggingTitle,
      formKey: _formKeys[_AdvancedCardKind.other]!,
      dirty: _dirtyCards.contains(_AdvancedCardKind.other),
      saving: _savingCards.contains(_AdvancedCardKind.other),
      saveButtonKey: const Key('configuration-advanced-other-save-button'),
      onSave: _handleSaveOther,
      children: [
        _CardTip(icon: Icons.tune_outlined, message: l10n.configLoggingTip),
        SizedBox(height: spacing.lg),
        _buildFieldGrid(
          context,
          children: [
            AppSelectField<String>(
              key: const Key('configuration-advanced-logging-level-field'),
              label: l10n.configLoggingLevelLabel,
              value: _loggingLevel,
              items: [
                for (final level in _loggingLevels)
                  DropdownMenuItem<String>(value: level, child: Text(level)),
              ],
              onChanged: _savingCards.contains(_AdvancedCardKind.other)
                  ? null
                  : (value) {
                      if (value == null || value == _loggingLevel) return;
                      setState(() => _loggingLevel = value);
                      _markDirty(_AdvancedCardKind.other);
                    },
            ),
          ],
        ),
      ],
    );
  }

  Widget _unitSuffix(BuildContext context, String label) {
    return Align(
      widthFactor: 1,
      heightFactor: 1,
      alignment: Alignment.centerRight,
      child: Padding(
        padding: EdgeInsets.only(right: context.appSpacing.md),
        child: Text(label, style: context.appText.captionMuted),
      ),
    );
  }

  Widget _buildFieldGrid(
    BuildContext context, {
    required List<Widget> children,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = context.appSpacing;
        final minTwoColumnWidth =
            context.appLayoutTokens.filterFieldWidthXl * 2 + spacing.md;
        final fieldWidth = constraints.maxWidth >= minTwoColumnWidth
            ? (constraints.maxWidth - spacing.md) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: spacing.md,
          runSpacing: spacing.md,
          children: [
            for (final child in children)
              SizedBox(width: fieldWidth, child: child),
          ],
        );
      },
    );
  }

  Future<void> _load() async {
    if (_isLoading) return;
    // 打开/刷新高级设置时顺带重探服务器能力；延后到帧结束避免 build 阶段同步 invalidate。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(serverCapabilitiesProvider);
    });
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final resource = await _api.get();
      if (!mounted) return;
      setState(() {
        _applyOptionalServices(resource.optionalServices);
        _applyMedia(resource.media);
        _applyScheduler(resource.scheduler);
        _applyLogging(resource.logging);
        _dirtyCards.clear();
        _initialized = true;
        _isLoading = false;
      });
      widget.onDirtyChanged?.call(false);
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _initialized = true;
        _isLoading = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.errorAdvancedSettingsLoadFailed,
          l10n: l10n,
        );
      });
    }
  }

  Future<void> _refresh() async {
    if (_isLoading || _savingCards.isNotEmpty) return;
    if (_dirtyCards.isNotEmpty) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configUnsavedChangesTitle,
        message: l10n.configUnsavedChangesMessage,
        confirmLabel: l10n.commonRefresh,
        dialogKey: const Key('configuration-advanced-refresh-confirm-dialog'),
        confirmKey: const Key('configuration-advanced-refresh-confirm-button'),
        cancelKey: const Key('configuration-advanced-refresh-cancel-button'),
      );
      if (!confirmed || !mounted) return;
    }
    await _load();
  }

  Future<void> _saveOptionalServices() {
    return _savePartial(
      _AdvancedCardKind.optionalServices,
      () => <String, dynamic>{
        'qdrant': <String, dynamic>{
          'enabled': _qdrantEnabled,
          'url': _qdrantUrl.text.trim(),
          'api_key': _qdrantKey.text.trim(),
        },
        'image_search': <String, dynamic>{
          'enabled': _imageSearchEnabled,
          'inference_base_url': _inferenceUrl.text.trim(),
          'inference_api_key': _inferenceKey.text.trim(),
        },
      },
      (values) => _applyOptionalServices(values.optionalServices),
    );
  }

  Future<void> _handleSaveOther() async {
    if (_loggingLevel != _savedLoggingLevel) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configLoggingConfirmTitle,
        message: l10n.configLoggingConfirmMessage,
        confirmLabel: l10n.configContinueSave,
        dialogKey: const Key('configuration-advanced-logging-confirm-dialog'),
        confirmKey: const Key('configuration-advanced-logging-confirm-button'),
        cancelKey: const Key('configuration-advanced-logging-cancel-button'),
      );
      if (!confirmed || !mounted) return;
    }
    await _savePartial(
      _AdvancedCardKind.other,
      () => <String, dynamic>{
        'logging': <String, dynamic>{'level': _loggingLevel},
      },
      (values) => _applyLogging(values.logging),
    );
  }

  Future<void> _savePartial(
    _AdvancedCardKind card,
    Map<String, dynamic> Function() buildPayload,
    void Function(ConfigResourceDto values) applyValues,
  ) async {
    if (_savingCards.contains(card)) return;
    if (!(_formKeys[card]!.currentState?.validate() ?? false)) return;
    setState(() => _savingCards.add(card));

    try {
      final result = await _api.patch(buildPayload());
      if (!mounted) return;
      setState(() {
        applyValues(result.values);
        _savingCards.remove(card);
        _dirtyCards.remove(card);
      });
      widget.onDirtyChanged?.call(_dirtyCards.isNotEmpty);
      showToast(
        buildAdvancedConfigSaveSuccessMessage(
          result.restartRequired,
          AppLocalizations.of(context),
        ),
        tone: AppToastTone.warning,
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() => _savingCards.remove(card));
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.errorAdvancedSettingsSaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  void _applyOptionalServices(OptionalServicesConfigDto? config) {
    _hasOptionalServices = config != null;
    if (config == null) return;
    _qdrantEnabled = config.qdrantEnabled;
    _imageSearchEnabled = config.imageSearchEnabled;
    _qdrantUrl.text = config.qdrantUrl;
    _qdrantKey.text = config.qdrantApiKey;
    _inferenceUrl.text = config.inferenceUrl;
    _inferenceKey.text = config.inferenceApiKey;
  }

  void _applyMedia(AdvancedMediaConfigDto media) {
    _allowedMinVideoFileSizeController.text =
        (media.allowedMinVideoFileSize ~/ _bytesPerMegabyte).toString();
  }

  void _applyScheduler(AdvancedSchedulerConfigDto scheduler) {
    _workerDefaultConcurrencyController.text = scheduler
        .workerDefaultConcurrency
        .toString();
    for (final key in AdvancedSchedulerConfigDto.cronKeys) {
      _cronControllers[key]!.text = scheduler.crons[key]!;
    }
  }

  void _applyLogging(AdvancedLoggingConfigDto logging) {
    _loggingLevel = _loggingLevels.contains(logging.level)
        ? logging.level
        : _defaultLoggingLevel;
    _savedLoggingLevel = _loggingLevel;
  }

  void _markDirty(_AdvancedCardKind card) {
    setState(() => _dirtyCards.add(card));
    widget.onDirtyChanged?.call(true);
  }

  String? _cronError(AppLocalizations l10n, String? value) {
    final trimmed = value?.trim() ?? '';
    final count = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
    return count == _cronPartCount ? null : l10n.configCronRequired;
  }
}

enum _AdvancedCardKind { media, scheduler, other, optionalServices }

/// 根据 `PATCH /config` 响应里的 `restart_required` 列表拼保存成功后的 toast 文案。
String buildAdvancedConfigSaveSuccessMessage(
  List<String> restartRequired,
  AppLocalizations l10n,
) {
  final saved = l10n.commonSaved;
  return restartRequired.isEmpty ? saved : l10n.restartRequiredMessage(saved);
}

class _AdvancedCard extends StatelessWidget {
  const _AdvancedCard({
    required this.cardKey,
    required this.title,
    required this.formKey,
    required this.dirty,
    required this.saving,
    required this.saveButtonKey,
    required this.onSave,
    required this.children,
  });

  final Key cardKey;
  final String title;
  final GlobalKey<FormState> formKey;
  final bool dirty;
  final bool saving;
  final Key saveButtonKey;
  final VoidCallback onSave;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return AppContentCard(
      key: cardKey,
      title: title,
      padding: EdgeInsets.all(spacing.lg),
      headerBottomSpacing: spacing.md,
      headerTrailing: Wrap(
        spacing: spacing.sm,
        runSpacing: spacing.xs,
        alignment: WrapAlignment.end,
        children: [
          AppBadge(
            label: l10n.configRestartRequiredBadge,
            tone: AppBadgeTone.warning,
          ),
          if (dirty)
            AppBadge(
              label: l10n.configUnsavedBadge,
              tone: AppBadgeTone.warning,
            ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...children,
            SizedBox(height: spacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: context.appLayoutTokens.filterFieldWidthMd,
                child: AppButton(
                  key: saveButtonKey,
                  label: l10n.commonSave,
                  variant: AppButtonVariant.primary,
                  isLoading: saving,
                  onPressed: onSave,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardTip extends StatelessWidget {
  const _CardTip({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: context.appColors.noticeSurface,
        borderRadius: context.appRadius.mdBorder,
        border: Border.all(color: context.appColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: context.appComponentTokens.iconSizeSm,
            color: context.appTextPalette.muted,
          ),
          SizedBox(width: spacing.sm),
          Expanded(child: Text(message, style: context.appText.caption)),
        ],
      ),
    );
  }
}

typedef _CronFieldSpec = ({String key, String label, String helper});
typedef _CronGroupSpec = ({String title, List<_CronFieldSpec> fields});

const int _bytesPerMegabyte = 1024 * 1024;
const int _cronPartCount = 5;
const int _workerConcurrencyMin = 1;
const int _workerConcurrencyMax = 32;
const String _defaultLoggingLevel = 'INFO';
const List<String> _loggingLevels = <String>[
  'DEBUG',
  'INFO',
  'WARNING',
  'ERROR',
  'CRITICAL',
];

List<_CronGroupSpec> _buildCronGroups(AppLocalizations l10n) =>
    <_CronGroupSpec>[
      (
        title: l10n.configCronGroupDownloadImport,
        fields: <_CronFieldSpec>[
          (
            key: 'download_task_sync',
            label: l10n.taskNameDownloadTaskSync,
            helper: l10n.taskHelpDownloadTaskSync,
          ),
          (
            key: 'download_task_auto_import',
            label: l10n.taskNameDownloadTaskAutoImport,
            helper: l10n.taskHelpDownloadTaskAutoImport,
          ),
          (
            key: 'subscribed_movie_auto_download',
            label: l10n.taskNameSubscribedMovieAutoDownload,
            helper: l10n.taskHelpSubscribedMovieAutoDownload,
          ),
        ],
      ),
      (
        title: l10n.configCronGroupScrapeBackfill,
        fields: <_CronFieldSpec>[
          (
            key: 'actor_subscription_sync',
            label: l10n.taskNameActorSubscriptionSync,
            helper: l10n.taskHelpActorSubscriptionSync,
          ),
          (
            key: 'media_file_hash_backfill',
            label: l10n.taskNameMediaFileHashBackfill,
            helper: l10n.taskHelpMediaFileHashBackfill,
          ),
          (
            key: 'gfriends_filetree_refresh',
            label: l10n.taskNameGfriendsFiletreeRefresh,
            helper: l10n.taskHelpGfriendsFiletreeRefresh,
          ),
        ],
      ),
      (
        title: l10n.configOptionalServicesTitle,
        fields: <_CronFieldSpec>[
          (
            key: 'image_search_index',
            label: l10n.taskNameImageSearchIndex,
            helper: l10n.taskHelpImageSearchIndex,
          ),
          (
            key: 'movie_similarity_recompute',
            label: l10n.taskNameMovieSimilarityRecompute,
            helper: l10n.taskHelpMovieSimilarityRecompute,
          ),
        ],
      ),
      (
        title: l10n.configCronGroupRecommendation,
        fields: <_CronFieldSpec>[
          (
            key: 'moment_recommendation_generate',
            label: l10n.taskNameMomentRecommendationGenerate,
            helper: l10n.taskHelpMomentRecommendationGenerate,
          ),
          (
            key: 'daily_recommendation_generate',
            label: l10n.taskNameDailyRecommendationGenerate,
            helper: l10n.taskHelpDailyRecommendationGenerate,
          ),
        ],
      ),
      (
        title: l10n.configCronGroupMaintenance,
        fields: <_CronFieldSpec>[
          (
            key: 'media_thumbnail',
            label: l10n.taskNameMediaThumbnailGeneration,
            helper: l10n.taskHelpMediaThumbnailGeneration,
          ),
          (
            key: 'movie_stats_sync',
            label: l10n.taskNameMovieStatsSync,
            helper: l10n.taskHelpMovieStatsSync,
          ),
          (
            key: 'media_file_scan',
            label: l10n.taskNameMediaFileScan,
            helper: l10n.taskHelpMediaFileScan,
          ),
          (
            key: 'activity_cleanup',
            label: l10n.taskNameActivityRecordCleanup,
            helper: l10n.taskHelpActivityRecordCleanup,
          ),
        ],
      ),
    ];
