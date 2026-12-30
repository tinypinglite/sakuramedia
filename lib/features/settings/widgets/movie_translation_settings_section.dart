import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/validation/url_validators.dart';
import 'package:sakuramedia/features/settings/data/movie_translation_api.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/advanced_settings_cards.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

const _timeoutMaxSeconds = 300.0;
const _minReleaseYearLower = 1950;
const _minReleaseYearUpper = 2100;

/// 内置影片标题与简介翻译配置与连通性测试卡片（实时生效，无需重启）。
class MovieTranslationSettingsSection extends ConsumerStatefulWidget {
  const MovieTranslationSettingsSection({
    super.key,
    this.mobile,
    this.onDirtyChanged,
    this.onSavingChanged,
  });

  final bool? mobile;
  final ValueChanged<bool>? onDirtyChanged;
  final ValueChanged<bool>? onSavingChanged;

  @override
  ConsumerState<MovieTranslationSettingsSection> createState() =>
      _MovieTranslationSettingsSectionState();
}

class _MovieTranslationSettingsSectionState
    extends ConsumerState<MovieTranslationSettingsSection> {
  final _formKey = GlobalKey<FormState>();
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _modelController = TextEditingController();
  final _timeoutController = TextEditingController();
  final _minReleaseYearController = TextEditingController();

  MovieTranslationSettingsDto? _saved;
  bool _enabled = false;
  MovieTranslationApiType _apiType = MovieTranslationApiType.chatCompletions;
  MovieTranslationReasoningEffort _reasoningEffort =
      MovieTranslationReasoningEffort.none;
  MovieTranslationTargetLanguage _targetLanguage =
      MovieTranslationTargetLanguage.zhCN;
  bool _clearApiKey = false;
  bool _saving = false;
  bool _testing = false;
  bool _reportedDirty = false;
  bool _validatingForTest = false;
  MovieTranslationTestResultDto? _testResult;
  String? _testRequestError;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void dispose() {
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _timeoutController.dispose();
    _minReleaseYearController.dispose();
    super.dispose();
  }

  bool get _dirty {
    final saved = _saved;
    if (saved == null) return false;
    return _enabled != saved.enabled ||
        _baseUrlController.text.trim() != saved.baseUrl ||
        _modelController.text.trim() != saved.model ||
        _apiType != saved.apiType ||
        _reasoningEffort != saved.reasoningEffort ||
        _timeoutController.text.trim() !=
            _formatTimeout(saved.timeoutSeconds) ||
        _minReleaseYearController.text.trim() !=
            (saved.minReleaseYear?.toString() ?? '') ||
        _targetLanguage != saved.targetLanguage ||
        _apiKeyController.text.trim().isNotEmpty ||
        _clearApiKey;
  }

  void _syncDirty() {
    final nextDirty = _dirty;
    if (_reportedDirty == nextDirty) return;
    _reportedDirty = nextDirty;
    widget.onDirtyChanged?.call(nextDirty);
  }

  void _handleTextChanged() {
    setState(() {});
    _syncDirty();
  }

  void _hydrate(MovieTranslationSettingsDto settings) {
    _saved = settings;
    _enabled = settings.enabled;
    _baseUrlController.text = settings.baseUrl;
    _apiKeyController.clear();
    _clearApiKey = false;
    _modelController.text = settings.model;
    _apiType = settings.apiType;
    _reasoningEffort = settings.reasoningEffort;
    _timeoutController.text = _formatTimeout(settings.timeoutSeconds);
    _minReleaseYearController.text = settings.minReleaseYear?.toString() ?? '';
    _targetLanguage = settings.targetLanguage;
  }

  String? _validateBaseUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    final required = _enabled || _validatingForTest;
    if (trimmed.isEmpty) {
      return required ? _l10n.movieTranslationBaseUrlRequired : null;
    }
    if (!isValidHttpUrl(trimmed)) {
      return _l10n.movieTranslationBaseUrlInvalid;
    }
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null ||
        parsed.userInfo.isNotEmpty ||
        parsed.hasQuery ||
        parsed.hasFragment) {
      return _l10n.movieTranslationBaseUrlInvalid;
    }
    final normalizedPath = parsed.path.replaceFirst(RegExp(r'/+$'), '');
    if (normalizedPath.endsWith('/chat/completions') ||
        normalizedPath.endsWith('/responses')) {
      return _l10n.movieTranslationBaseUrlNoEndpointSuffix;
    }
    return null;
  }

  String? _validateModel(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if ((_enabled || _validatingForTest) && trimmed.isEmpty) {
      return _l10n.movieTranslationModelRequired;
    }
    return null;
  }

  String? _validateTimeout(String? raw) {
    final parsed = double.tryParse(raw?.trim() ?? '');
    if (parsed == null || parsed <= 0 || parsed > _timeoutMaxSeconds) {
      return _l10n.movieTranslationTimeoutRange;
    }
    return null;
  }

  String? _validateMinReleaseYear(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null ||
        parsed < _minReleaseYearLower ||
        parsed > _minReleaseYearUpper) {
      return _l10n.movieTranslationMinReleaseYearRange;
    }
    return null;
  }

  bool _validateForm({required bool forTest}) {
    _validatingForTest = forTest;
    final valid = _formKey.currentState?.validate() ?? false;
    _validatingForTest = false;
    return valid;
  }

  Map<String, dynamic> _buildRequestPayload({required bool includeSaveFields}) {
    final yearText = _minReleaseYearController.text.trim();
    final typedKey = _apiKeyController.text.trim();
    return <String, dynamic>{
      if (includeSaveFields) 'enabled': _enabled,
      'base_url': _baseUrlController.text.trim(),
      'model': _modelController.text.trim(),
      'api_type': _apiType.apiValue,
      'reasoning_effort': _reasoningEffort.apiValue,
      'timeout_seconds': double.parse(_timeoutController.text.trim()),
      'target_language': _targetLanguage.apiValue,
      if (includeSaveFields)
        'min_release_year': yearText.isEmpty ? null : int.parse(yearText),
      if (typedKey.isNotEmpty)
        'api_key': typedKey
      else if (_clearApiKey)
        'api_key': '',
    };
  }

  Future<void> _save() async {
    if (_saving || _testing || !_dirty) return;
    if (!_validateForm(forTest: false)) return;
    final languageChanged =
        _saved != null && _targetLanguage != _saved!.targetLanguage;
    setState(() => _saving = true);
    widget.onSavingChanged?.call(true);

    try {
      final updated = await ref
          .read(movieTranslationSettingsProvider.notifier)
          .save(_buildRequestPayload(includeSaveFields: true));
      if (!mounted) return;
      setState(() {
        _saving = false;
        _hydrate(updated);
      });
      widget.onSavingChanged?.call(false);
      _syncDirty();
      showToast(
        languageChanged && updated.enabled
            ? _l10n.movieTranslationSavedLanguageChanged
            : _l10n.movieTranslationSaved,
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      widget.onSavingChanged?.call(false);
      showToast(
        apiErrorMessage(
          error,
          fallback: _l10n.movieTranslationSaveFailed,
          l10n: _l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _resetTranslations() async {
    if (_saving || _testing || _dirty) return;
    final l10n = _l10n;
    await showAppConfirmDialog(
      context,
      title: l10n.movieTranslationResetConfirmTitle,
      message: l10n.movieTranslationResetConfirmMessage,
      confirmLabel: l10n.movieTranslationResetAction,
      failureFallback: l10n.movieTranslationResetFailed,
      onConfirm: () async {
        final resetCount = await ref
            .read(movieTranslationSettingsProvider.notifier)
            .resetTranslations();
        if (!mounted) return;
        showToast(
          resetCount > 0
              ? _l10n.movieTranslationResetSuccess(resetCount)
              : _l10n.movieTranslationResetEmpty,
          tone: AppToastTone.success,
        );
      },
    );
  }

  Future<void> _testConnection() async {
    if (_testing || _saving) return;
    if (!_validateForm(forTest: true)) return;
    setState(() {
      _testing = true;
      _testResult = null;
      _testRequestError = null;
    });

    try {
      final result = await ref
          .read(movieTranslationSettingsProvider.notifier)
          .testConnection(_buildRequestPayload(includeSaveFields: false));
      if (!mounted) return;
      setState(() {
        _testing = false;
        _testResult = result;
      });
      if (result.ok) {
        showToast(
          _l10n.movieTranslationTestSuccess(result.durationMs),
          tone: AppToastTone.success,
        );
      } else {
        final detail =
            result.errorMessage ??
            result.errorCode ??
            _l10n.movieTranslationTestFailed;
        showToast(
          _l10n.movieTranslationTestFailedWithDetail(result.durationMs, detail),
          tone: AppToastTone.error,
        );
      }
    } catch (error) {
      if (!mounted) return;
      final message = apiErrorMessage(
        error,
        fallback: _l10n.movieTranslationTestFailed,
        l10n: _l10n,
      );
      setState(() {
        _testing = false;
        _testRequestError = message;
      });
      showToast(message, tone: AppToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<MovieTranslationSettingsDto>>(
      movieTranslationSettingsProvider,
      (prev, next) {
        if (next is AsyncLoading) {
          if (_saved != null ||
              _testResult != null ||
              _testRequestError != null) {
            setState(() {
              _saved = null;
              _testResult = null;
              _testRequestError = null;
            });
            _syncDirty();
          }
          return;
        }
        if (_saved == null && next is AsyncData<MovieTranslationSettingsDto>) {
          setState(() => _hydrate(next.value));
          _syncDirty();
        }
      },
    );

    final asyncSettings = ref.watch(movieTranslationSettingsProvider);
    if (_saved == null &&
        asyncSettings is AsyncData<MovieTranslationSettingsDto>) {
      _hydrate(asyncSettings.value);
    }

    if (asyncSettings.hasError && !asyncSettings.hasValue) {
      final isMobile =
          widget.mobile ??
          AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
      final message = apiErrorMessage(
        asyncSettings.error!,
        fallback: _l10n.movieTranslationLoadFailed,
        l10n: _l10n,
      );
      Future<void> retry() =>
          ref.read(movieTranslationSettingsProvider.notifier).reload();
      return isMobile
          ? AppMobileSectionError(
              title: _l10n.movieTranslationTitle,
              message: message,
              onRetry: retry,
            )
          : AppSectionError(
              title: _l10n.movieTranslationTitle,
              message: message,
              onRetry: retry,
            );
    }

    final isLoading = asyncSettings.isLoading && !asyncSettings.hasValue;
    return AppSkeletonizer(
      enabled: isLoading,
      child: _buildCard(context, loading: isLoading),
    );
  }

  Widget _buildCard(BuildContext context, {required bool loading}) {
    final spacing = context.appSpacing;
    final l10n = _l10n;
    final busy = loading || _saving || _testing;
    final hasSavedApiKey = _saved?.hasApiKey ?? false;
    final hasTypedKey = _apiKeyController.text.trim().isNotEmpty;

    final apiKeyHint = hasSavedApiKey && !_clearApiKey
        ? l10n.movieTranslationApiKeyConfiguredHint
        : l10n.movieTranslationApiKeyPlaceholder;
    final apiKeyHelper = hasSavedApiKey
        ? (_clearApiKey
              ? l10n.movieTranslationApiKeyWillClearHelper
              : l10n.movieTranslationApiKeyConfiguredHelper)
        : null;

    return AppContentCard(
      key: const Key('movie-translation-settings-card'),
      title: l10n.movieTranslationTitle,
      headerTrailing: _dirty
          ? AppPill(label: l10n.configUnsavedBadge, tone: AppPillTone.warning)
          : null,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.movieTranslationDescription,
              style: context.appText.caption,
            ),
            SizedBox(height: spacing.md),
            AppSettingCell(
              padding: EdgeInsets.symmetric(vertical: spacing.sm),
              title: l10n.movieTranslationEnabledTitle,
              subtitle: l10n.movieTranslationEnabledSubtitle,
              onTap: busy
                  ? null
                  : () {
                      setState(() => _enabled = !_enabled);
                      _syncDirty();
                    },
              trailing: AppSwitch(
                value: _enabled,
                onChanged: busy
                    ? null
                    : (value) {
                        setState(() => _enabled = value);
                        _syncDirty();
                      },
              ),
            ),
            SizedBox(height: spacing.md),
            AdvancedSettingsFieldGrid(
              children: [
                AppSelectField<MovieTranslationTargetLanguage>(
                  label: l10n.movieTranslationTargetLanguageLabel,
                  value: _targetLanguage,
                  onChanged: busy
                      ? null
                      : (next) {
                          if (next == null || next == _targetLanguage) return;
                          setState(() => _targetLanguage = next);
                          _syncDirty();
                        },
                  items: <DropdownMenuItem<MovieTranslationTargetLanguage>>[
                    for (final language
                        in MovieTranslationTargetLanguage.values)
                      DropdownMenuItem<MovieTranslationTargetLanguage>(
                        value: language,
                        child: Text(_targetLanguageLabel(language, l10n)),
                      ),
                  ],
                ),
                AppTextField(
                  controller: _baseUrlController,
                  label: l10n.movieTranslationBaseUrlLabel,
                  hintText: l10n.movieTranslationBaseUrlHint,
                  helperText: l10n.movieTranslationBaseUrlHelper,
                  enabled: !busy,
                  validator: _validateBaseUrl,
                  onChanged: (_) => _handleTextChanged(),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppPasswordField(
                      controller: _apiKeyController,
                      label: l10n.movieTranslationApiKeyLabel,
                      hintText: apiKeyHint,
                      helperText: apiKeyHelper,
                      enabled: !busy,
                      onChanged: (value) {
                        setState(() {
                          if (value.trim().isNotEmpty && _clearApiKey) {
                            _clearApiKey = false;
                          }
                        });
                        _syncDirty();
                      },
                    ),
                    if (hasSavedApiKey && !hasTypedKey) ...[
                      SizedBox(height: spacing.xs),
                      AppButton(
                        label: _clearApiKey
                            ? l10n.movieTranslationApiKeyUndoClearAction
                            : l10n.movieTranslationApiKeyClearAction,
                        variant: AppButtonVariant.ghost,
                        size: AppButtonSize.xSmall,
                        onPressed: busy
                            ? null
                            : () {
                                setState(() => _clearApiKey = !_clearApiKey);
                                _syncDirty();
                              },
                      ),
                    ],
                  ],
                ),
                AppTextField(
                  controller: _modelController,
                  label: l10n.movieTranslationModelLabel,
                  hintText: l10n.movieTranslationModelHint,
                  enabled: !busy,
                  validator: _validateModel,
                  onChanged: (_) => _handleTextChanged(),
                ),
                AppSelectField<MovieTranslationApiType>(
                  label: l10n.movieTranslationApiTypeLabel,
                  value: _apiType,
                  onChanged: busy
                      ? null
                      : (next) {
                          if (next == null || next == _apiType) return;
                          setState(() => _apiType = next);
                          _syncDirty();
                        },
                  items: <DropdownMenuItem<MovieTranslationApiType>>[
                    for (final type in MovieTranslationApiType.values)
                      DropdownMenuItem<MovieTranslationApiType>(
                        value: type,
                        child: Text(_apiTypeLabel(type, l10n)),
                      ),
                  ],
                ),
                AppSelectField<MovieTranslationReasoningEffort>(
                  label: l10n.movieTranslationReasoningEffortLabel,
                  value: _reasoningEffort,
                  onChanged: busy
                      ? null
                      : (next) {
                          if (next == null || next == _reasoningEffort) {
                            return;
                          }
                          setState(() => _reasoningEffort = next);
                          _syncDirty();
                        },
                  items: <DropdownMenuItem<MovieTranslationReasoningEffort>>[
                    for (final effort in MovieTranslationReasoningEffort.values)
                      DropdownMenuItem<MovieTranslationReasoningEffort>(
                        value: effort,
                        child: Text(_reasoningEffortLabel(effort, l10n)),
                      ),
                  ],
                ),
                AppTextField(
                  controller: _timeoutController,
                  label: l10n.movieTranslationTimeoutLabel,
                  hintText: '60',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  enabled: !busy,
                  suffix: advancedUnitSuffix(
                    context,
                    l10n.movieTranslationTimeoutUnit,
                  ),
                  tightSuffix: true,
                  validator: _validateTimeout,
                  onChanged: (_) => _handleTextChanged(),
                ),
                AppTextField(
                  controller: _minReleaseYearController,
                  label: l10n.movieTranslationMinReleaseYearLabel,
                  hintText: l10n.movieTranslationMinReleaseYearHint,
                  helperText: l10n.movieTranslationMinReleaseYearHelper,
                  keyboardType: TextInputType.number,
                  enabled: !busy,
                  validator: _validateMinReleaseYear,
                  onChanged: (_) => _handleTextChanged(),
                ),
              ],
            ),
            if (_testResult != null || _testRequestError != null) ...[
              SizedBox(height: spacing.md),
              _buildTestResultBanner(context),
            ],
            SizedBox(height: spacing.lg),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                alignment: WrapAlignment.end,
                children: [
                  AppButton(
                    label: l10n.movieTranslationResetAction,
                    variant: AppButtonVariant.secondary,
                    onPressed: busy || _dirty ? null : _resetTranslations,
                  ),
                  AppButton(
                    label: l10n.movieTranslationTestAction,
                    variant: AppButtonVariant.tonal,
                    isLoading: _testing,
                    onPressed: busy ? null : _testConnection,
                  ),
                  AppButton(
                    label: l10n.movieTranslationSaveAction,
                    variant: AppButtonVariant.primary,
                    isLoading: _saving,
                    onPressed: _dirty && !busy ? _save : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTestResultBanner(BuildContext context) {
    final l10n = _l10n;
    final result = _testResult;
    final ok = result?.ok == true;
    final tone = ok ? AppTextTone.success : AppTextTone.error;
    final textColor = context.appTextPalette.colorFor(tone);
    final headline = result == null
        ? (_testRequestError ?? l10n.movieTranslationTestFailed)
        : ok
        ? l10n.movieTranslationTestSuccess(result.durationMs)
        : l10n.movieTranslationTestFailedWithDetail(
            result.durationMs,
            result.errorMessage ??
                result.errorCode ??
                l10n.movieTranslationTestFailed,
          );
    return SettingsTestResultBanner(
      ok: ok,
      headline: headline,
      details: [
        if (ok &&
            result?.sampleOutput != null &&
            result!.sampleOutput!.isNotEmpty)
          Text(
            l10n.movieTranslationTestSampleOutput(result.sampleOutput!),
            style: context.appText.caption.copyWith(color: textColor),
          ),
        if (!ok && result?.errorCode != null && result!.errorCode!.isNotEmpty)
          Text(
            result.errorCode!,
            style: context.appText.micro.copyWith(color: textColor),
          ),
      ],
    );
  }
}

String _formatTimeout(double value) {
  return value == value.truncateToDouble()
      ? value.toInt().toString()
      : value.toString();
}

String _targetLanguageLabel(
  MovieTranslationTargetLanguage language,
  AppLocalizations l10n,
) {
  return switch (language) {
    MovieTranslationTargetLanguage.zhCN =>
      l10n.settingsLanguageSimplifiedChinese,
    MovieTranslationTargetLanguage.en => l10n.settingsLanguageEnglish,
  };
}

String _apiTypeLabel(MovieTranslationApiType type, AppLocalizations l10n) {
  return switch (type) {
    MovieTranslationApiType.chatCompletions =>
      l10n.movieTranslationApiTypeChatCompletions,
    MovieTranslationApiType.responses => l10n.movieTranslationApiTypeResponses,
  };
}

String _reasoningEffortLabel(
  MovieTranslationReasoningEffort effort,
  AppLocalizations l10n,
) {
  return switch (effort) {
    MovieTranslationReasoningEffort.none =>
      l10n.movieTranslationReasoningEffortNone,
    MovieTranslationReasoningEffort.low =>
      l10n.movieTranslationReasoningEffortLow,
    MovieTranslationReasoningEffort.medium =>
      l10n.movieTranslationReasoningEffortMedium,
    MovieTranslationReasoningEffort.high =>
      l10n.movieTranslationReasoningEffortHigh,
    MovieTranslationReasoningEffort.max =>
      l10n.movieTranslationReasoningEffortMax,
    MovieTranslationReasoningEffort.auto =>
      l10n.movieTranslationReasoningEffortAuto,
  };
}
