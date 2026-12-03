import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/advanced_settings_cards.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';

export 'package:sakuramedia/features/settings/widgets/advanced_settings_cards.dart'
    show buildAdvancedConfigSaveSuccessMessage;

const _bytesPerMegabyte = 1024 * 1024;
const _defaultLoggingLevel = 'INFO';
const _loggingLevels = ['DEBUG', 'INFO', 'WARNING', 'ERROR', 'CRITICAL'];

enum _AdvancedCardKind { media, scheduler, other, optionalServices }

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
  final _formKeys = {
    for (final kind in _AdvancedCardKind.values) kind: GlobalKey<FormState>(),
  };
  final _minVideoSizeController = TextEditingController();
  final _workerConcurrencyController = TextEditingController();
  final _cronControllers = {
    for (final key in AdvancedSchedulerConfigDto.cronKeys)
      key: TextEditingController(),
  };
  final _qdrantUrl = TextEditingController();
  final _qdrantKey = TextEditingController();
  final _inferenceUrl = TextEditingController();
  final _inferenceKey = TextEditingController();

  final _dirtyCards = <_AdvancedCardKind>{};
  final _savingCards = <_AdvancedCardKind>{};
  final _presentOptionalCronKeys = <String>{};

  bool _activated = false;
  bool _hasHydrated = false;
  bool _hasOptionalServices = false;
  bool _qdrantEnabled = false;
  bool _imageSearchEnabled = false;
  String _loggingLevel = _defaultLoggingLevel;
  String _savedLoggingLevel = _defaultLoggingLevel;

  @override
  void dispose() {
    for (final controller in [
      _qdrantUrl,
      _qdrantKey,
      _inferenceUrl,
      _inferenceKey,
      _minVideoSizeController,
      _workerConcurrencyController,
      ..._cronControllers.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _invalidateCapabilities() {
    // 打开/刷新高级设置时顺带重探服务器能力；延后到帧结束避免 build 阶段同步 invalidate。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(serverCapabilitiesProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.active && !_activated) {
      _activated = true;
      _invalidateCapabilities();
    }
    if (!_activated) return const SizedBox.shrink();

    ref.listen<AsyncValue<ConfigResourceDto>>(advancedConfigProvider, (
      prev,
      next,
    ) {
      if (!(prev?.hasValue ?? false) && next is AsyncData<ConfigResourceDto>) {
        setState(() {
          _hydrate(next.value);
          _dirtyCards.clear();
        });
        widget.onDirtyChanged?.call(false);
      }
    });

    final asyncConfig = ref.watch(advancedConfigProvider);
    if (!_hasHydrated && asyncConfig is AsyncData<ConfigResourceDto>) {
      _hydrate(asyncConfig.value);
    }

    final content = _buildContent(context, asyncConfig);
    return widget.active
        ? AppPageRefreshScope(onRefresh: _refresh, child: content)
        : content;
  }

  Widget _buildContent(
    BuildContext context,
    AsyncValue<ConfigResourceDto> asyncConfig,
  ) {
    final l10n = AppLocalizations.of(context);
    if (asyncConfig.hasError && !asyncConfig.hasValue) {
      return AppSectionError(
        title: l10n.errorAdvancedSettingsLoadFailed,
        message: apiErrorMessage(
          asyncConfig.error!,
          fallback: l10n.errorAdvancedSettingsLoadFailed,
          l10n: l10n,
        ),
        onRetry: _reload,
      );
    }

    final isLoading = asyncConfig.isLoading && !asyncConfig.hasValue;
    final spacing = context.appSpacing;

    AdvancedSettingsCard card({
      required _AdvancedCardKind kind,
      required String title,
      required IconData tipIcon,
      required String tipMessage,
      required VoidCallback onSave,
      required List<Widget> children,
      double? tipBottomSpacing,
    }) => AdvancedSettingsCard(
      formKey: _formKeys[kind]!,
      title: title,
      tipIcon: tipIcon,
      tipMessage: tipMessage,
      tipBottomSpacing: tipBottomSpacing,
      isDirty: _dirtyCards.contains(kind),
      isSaving: _savingCards.contains(kind),
      onSave: onSave,
      children: children,
    );

    return AppSkeletonizer(
      enabled: isLoading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          card(
            kind: _AdvancedCardKind.media,
            title: l10n.configMediaImportTitle,
            tipIcon: Icons.info_outline_rounded,
            tipMessage: l10n.configMediaImportTip,
            onSave: () => _savePartial(
              _AdvancedCardKind.media,
              () => {
                'media': {
                  'allowed_min_video_file_size':
                      int.parse(_minVideoSizeController.text.trim()) *
                      _bytesPerMegabyte,
                },
              },
              (values) => _applyMedia(values.media),
            ),
            children: [
              AdvancedSettingsFieldGrid(
                children: [
                  AppTextField(
                    controller: _minVideoSizeController,
                    label: l10n.configMinVideoSizeLabel,
                    hintText: l10n.configMinVideoSizeHint,
                    helperText: l10n.configMinVideoSizeHelper,
                    keyboardType: TextInputType.number,
                    suffix: advancedUnitSuffix(context, 'MB'),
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
          ),
          SizedBox(height: spacing.xl),
          if (_hasOptionalServices || isLoading) ...[
            card(
              kind: _AdvancedCardKind.optionalServices,
              title: l10n.configOptionalServicesTitle,
              tipIcon: Icons.info_outline_rounded,
              tipMessage: l10n.configOptionalServicesTip,
              tipBottomSpacing: spacing.md,
              onSave: _saveOptionalServices,
              children: [
                AdvancedOptionalServicesFields(
                  qdrantEnabled: _qdrantEnabled,
                  imageSearchEnabled: _imageSearchEnabled,
                  saving: _savingCards.contains(
                    _AdvancedCardKind.optionalServices,
                  ),
                  qdrantUrl: _qdrantUrl,
                  qdrantKey: _qdrantKey,
                  inferenceUrl: _inferenceUrl,
                  inferenceKey: _inferenceKey,
                  onQdrantToggle: _changeQdrantEnabled,
                  onImageSearchToggle: (value) {
                    setState(() => _imageSearchEnabled = value);
                    _markDirty(_AdvancedCardKind.optionalServices);
                  },
                  onChanged: () =>
                      _markDirty(_AdvancedCardKind.optionalServices),
                ),
              ],
            ),
            SizedBox(height: spacing.xl),
          ],
          card(
            kind: _AdvancedCardKind.scheduler,
            title: l10n.configSchedulerTitle,
            tipIcon: Icons.schedule_outlined,
            tipMessage: l10n.configSchedulerTip,
            onSave: () => _savePartial(
              _AdvancedCardKind.scheduler,
              () => {
                'scheduler': {
                  'worker_default_concurrency': int.parse(
                    _workerConcurrencyController.text.trim(),
                  ),
                  for (final key in AdvancedSchedulerConfigDto.cronKeys)
                    if (!AdvancedSchedulerConfigDto.optionalCronKeys.contains(
                          key,
                        ) ||
                        _cronControllers[key]!.text.trim().isNotEmpty)
                      '${key}_cron': _cronControllers[key]!.text.trim(),
                },
              },
              (values) => _applyScheduler(values.scheduler),
            ),
            children: [
              AdvancedSchedulerFields(
                workerConcurrencyController: _workerConcurrencyController,
                cronControllers: _cronControllers,
                optionalEmptyCronKeys: <String>{
                  for (final key in AdvancedSchedulerConfigDto.optionalCronKeys)
                    if (!_presentOptionalCronKeys.contains(key)) key,
                },
                onChanged: () => _markDirty(_AdvancedCardKind.scheduler),
              ),
            ],
          ),
          SizedBox(height: spacing.xl),
          card(
            kind: _AdvancedCardKind.other,
            title: l10n.configLoggingTitle,
            tipIcon: Icons.tune_outlined,
            tipMessage: l10n.configLoggingTip,
            onSave: _handleSaveOther,
            children: [
              AdvancedSettingsFieldGrid(
                children: [
                  AppSelectField<String>(
                    label: l10n.configLoggingLevelLabel,
                    value: _loggingLevel,
                    items: [
                      for (final level in _loggingLevels)
                        DropdownMenuItem<String>(
                          value: level,
                          child: Text(level),
                        ),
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
          ),
        ],
      ),
    );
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

  Future<void> _reload() {
    _invalidateCapabilities();
    return ref.read(advancedConfigProvider.notifier).reload();
  }

  Future<void> _refresh() async {
    if (ref.read(advancedConfigProvider).isLoading || _savingCards.isNotEmpty) {
      return;
    }
    if (_dirtyCards.isNotEmpty) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configUnsavedChangesTitle,
        message: l10n.configUnsavedChangesMessage,
        confirmLabel: l10n.commonRefresh,
      );
      if (!confirmed || !mounted) return;
    }
    await _reload();
  }

  Future<void> _saveOptionalServices() => _savePartial(
    _AdvancedCardKind.optionalServices,
    () => {
      'qdrant': {
        'enabled': _qdrantEnabled,
        'url': _qdrantUrl.text.trim(),
        'api_key': _qdrantKey.text.trim(),
      },
      'image_search': {
        'enabled': _imageSearchEnabled,
        'inference_base_url': _inferenceUrl.text.trim(),
        'inference_api_key': _inferenceKey.text.trim(),
      },
    },
    (values) => _applyOptionalServices(values.optionalServices),
  );

  Future<void> _handleSaveOther() async {
    if (_loggingLevel != _savedLoggingLevel) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirmDialog(
        context,
        title: l10n.configLoggingConfirmTitle,
        message: l10n.configLoggingConfirmMessage,
        confirmLabel: l10n.configContinueSave,
      );
      if (!confirmed || !mounted) return;
    }
    await _savePartial(
      _AdvancedCardKind.other,
      () => {
        'logging': {'level': _loggingLevel},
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
      final result = await ref
          .read(advancedConfigProvider.notifier)
          .patch(buildPayload());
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

  void _hydrate(ConfigResourceDto resource) {
    _hasHydrated = true;
    _applyOptionalServices(resource.optionalServices);
    _applyMedia(resource.media);
    _applyScheduler(resource.scheduler);
    _applyLogging(resource.logging);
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
    _minVideoSizeController.text =
        (media.allowedMinVideoFileSize ~/ _bytesPerMegabyte).toString();
  }

  void _applyScheduler(AdvancedSchedulerConfigDto scheduler) {
    _workerConcurrencyController.text = scheduler.workerDefaultConcurrency
        .toString();
    _presentOptionalCronKeys.clear();
    for (final key in AdvancedSchedulerConfigDto.cronKeys) {
      final value = scheduler.crons[key] ?? '';
      _cronControllers[key]!.text = value;
      if (AdvancedSchedulerConfigDto.optionalCronKeys.contains(key) &&
          value.trim().isNotEmpty) {
        _presentOptionalCronKeys.add(key);
      }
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
}
