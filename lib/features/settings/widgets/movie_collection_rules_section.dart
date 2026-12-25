import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/activity/widgets/activity_job_trigger.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

final RegExp _ruleTokenSplitPattern = RegExp(r'[,，;；\r\n]+');
final RegExp _trailingHyphensPattern = RegExp(r'-+$');

String _normalizePrefixToken(String raw) => raw
    .trim()
    .toUpperCase()
    .replaceAll(' ', '')
    .replaceAll('_', '-')
    .replaceFirst(_trailingHyphensPattern, '');

String _normalizeSuffixToken(String raw) =>
    raw.trim().toUpperCase().replaceAll(' ', '');

List<String> _parseRuleTokens(
  String raw,
  String Function(String) normalizer, {
  bool caseInsensitive = false,
}) {
  final deduped = <String, String>{};
  for (final segment in raw.split(_ruleTokenSplitPattern)) {
    final token = normalizer(segment);
    if (token.isEmpty) continue;
    deduped.putIfAbsent(caseInsensitive ? token.toLowerCase() : token, () => token);
  }
  return deduped.values.toList()..sort(
    caseInsensitive
        ? (left, right) => left.toLowerCase().compareTo(right.toLowerCase())
        : null,
  );
}

/// 内置合集影片判定规则设置卡片（挂载在元数据来源页）。
class MovieCollectionRulesSection extends ConsumerStatefulWidget {
  const MovieCollectionRulesSection({
    super.key,
    this.mobile,
    this.onDirtyChanged,
  });

  final bool? mobile;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<MovieCollectionRulesSection> createState() =>
      _MovieCollectionRulesSectionState();
}

class _MovieCollectionRulesSectionState
    extends ConsumerState<MovieCollectionRulesSection> {
  final _formKey = GlobalKey<FormState>();
  final _durationController = TextEditingController();
  final _prefixesController = TextEditingController();
  final _suffixesController = TextEditingController();
  final _tagsController = TextEditingController();

  MovieCollectionRulesDto? _saved;
  bool _saving = false;
  bool _recalculating = false;
  bool _reportedDirty = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void dispose() {
    _durationController.dispose();
    _prefixesController.dispose();
    _suffixesController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  bool get _dirty {
    final saved = _saved;
    if (saved == null) return false;
    return _durationController.text.trim() !=
            (saved.durationThresholdMinutes?.toString() ?? '') ||
        !listEquals(
          _parseRuleTokens(_prefixesController.text, _normalizePrefixToken),
          saved.numberPrefixes,
        ) ||
        !listEquals(
          _parseRuleTokens(_suffixesController.text, _normalizeSuffixToken),
          saved.numberSuffixes,
        ) ||
        !listEquals(
          _parseRuleTokens(
            _tagsController.text,
            (value) => value.trim(),
            caseInsensitive: true,
          ),
          saved.tagNames,
        );
  }

  void _syncDirty() {
    final nextDirty = _dirty;
    if (_reportedDirty == nextDirty) return;
    _reportedDirty = nextDirty;
    widget.onDirtyChanged?.call(nextDirty);
  }

  void _handleFieldChanged() {
    setState(() {});
    _syncDirty();
  }

  void _hydrate(MovieCollectionRulesDto rules) {
    _saved = rules;
    _durationController.text = rules.durationThresholdMinutes?.toString() ?? '';
    _prefixesController.text = rules.numberPrefixes.join('\n');
    _suffixesController.text = rules.numberSuffixes.join('\n');
    _tagsController.text = rules.tagNames.join('\n');
  }

  Future<void> _save() async {
    if (_saving || !_dirty || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final l10n = _l10n;
    final durationText = _durationController.text.trim();
    setState(() => _saving = true);
    try {
      final updated = await ref
          .read(movieCollectionRulesProvider.notifier)
          .save(<String, dynamic>{
            'duration_threshold_minutes': durationText.isEmpty
                ? null
                : int.parse(durationText),
            'number_prefixes': _parseRuleTokens(
              _prefixesController.text,
              _normalizePrefixToken,
            ),
            'number_suffixes': _parseRuleTokens(
              _suffixesController.text,
              _normalizeSuffixToken,
            ),
            'tag_names': _parseRuleTokens(
              _tagsController.text,
              (value) => value.trim(),
              caseInsensitive: true,
            ),
          });
      if (!mounted) return;
      setState(() {
        _saving = false;
        _hydrate(updated);
      });
      _syncDirty();
      showToast(
        updated.recalculationQueued
            ? l10n.collectionRulesSavedRecalc
            : l10n.commonSaved,
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(
        apiErrorMessage(error, fallback: l10n.baseActionFailed, l10n: l10n),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _recalculate() async {
    if (_recalculating || _dirty) return;
    final l10n = _l10n;
    setState(() => _recalculating = true);
    try {
      await triggerActivityJobWithToast(
        context,
        trigger: () => ref
            .read(activityApiProvider)
            .triggerJob(taskKey: 'movie_collection_recalculate'),
        successMessage: l10n.collectionRulesRecalcSubmitted,
        conflictMessage: l10n.activityJobAlreadyRunning,
        failureFallback: l10n.activityJobSubmitFailed,
      );
    } finally {
      if (mounted) setState(() => _recalculating = false);
    }
  }

  Widget _buildListField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
    required bool busy,
    String? helper,
    int minLines = 2,
  }) {
    return AppTextField(
      key: fieldKey,
      controller: controller,
      label: label,
      helperText: helper,
      minLines: minLines,
      maxLines: minLines + 2,
      enabled: !busy,
      onChanged: (_) => _handleFieldChanged(),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<MovieCollectionRulesDto>>(
      movieCollectionRulesProvider,
      (prev, next) {
        if (next is AsyncLoading && !next.hasValue) {
          if (_saved != null) {
            setState(() => _saved = null);
            _syncDirty();
          }
          return;
        }
        // 非脏态时同步外部变更（例如在列表/详情菜单快捷加入前缀后失效重拉），避免切回保存时覆盖新前缀。
        if (next is AsyncData<MovieCollectionRulesDto> &&
            (_saved == null || (!_dirty && !_saving))) {
          setState(() => _hydrate(next.value));
          _syncDirty();
        }
      },
    );

    final asyncRules = ref.watch(movieCollectionRulesProvider);
    if (_saved == null && asyncRules is AsyncData<MovieCollectionRulesDto>) {
      _hydrate(asyncRules.value);
    }

    final l10n = _l10n;
    if (asyncRules.hasError && !asyncRules.hasValue) {
      final isMobile =
          widget.mobile ??
          AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
      final message = apiErrorMessage(
        asyncRules.error!,
        fallback: l10n.baseActionFailed,
        l10n: l10n,
      );
      Future<void> retry() =>
          ref.read(movieCollectionRulesProvider.notifier).reload();
      return isMobile
          ? AppMobileSectionError(
              title: l10n.collectionRulesTitle,
              message: message,
              onRetry: retry,
            )
          : AppSectionError(
              title: l10n.collectionRulesTitle,
              message: message,
              onRetry: retry,
            );
    }

    final loading = asyncRules.isLoading && !asyncRules.hasValue;
    return AppSkeletonizer(
      enabled: loading,
      child: _buildCard(context, loading: loading),
    );
  }

  Widget _buildCard(BuildContext context, {required bool loading}) {
    final l10n = _l10n;
    final spacing = context.appSpacing;
    final busy = loading || _saving;
    return AppContentCard(
      key: const Key('collection-rules-card'),
      title: l10n.collectionRulesTitle,
      headerTrailing: _dirty
          ? AppBadge(label: l10n.configUnsavedBadge, tone: AppBadgeTone.warning)
          : null,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.collectionRulesDesc, style: context.appText.caption),
            SizedBox(height: spacing.md),
            AppTextField(
              key: const Key('collection-rules-duration'),
              controller: _durationController,
              label: l10n.collectionRulesDuration,
              keyboardType: TextInputType.number,
              enabled: !busy,
              validator: (raw) {
                final trimmed = raw?.trim() ?? '';
                if (trimmed.isEmpty) return null;
                final parsed = int.tryParse(trimmed);
                if (parsed == null || parsed < 1 || parsed > 100000) {
                  return l10n.collectionRulesDurationError;
                }
                return null;
              },
              onChanged: (_) => _handleFieldChanged(),
            ),
            SizedBox(height: spacing.md),
            _buildListField(
              fieldKey: const Key('collection-rules-prefixes'),
              controller: _prefixesController,
              label: l10n.collectionRulesPrefixes,
              busy: busy,
              helper: l10n.collectionRulesListHint,
              minLines: 3,
            ),
            SizedBox(height: spacing.md),
            _buildListField(
              fieldKey: const Key('collection-rules-suffixes'),
              controller: _suffixesController,
              label: l10n.collectionRulesSuffixes,
              busy: busy,
            ),
            SizedBox(height: spacing.md),
            _buildListField(
              fieldKey: const Key('collection-rules-tags'),
              controller: _tagsController,
              label: l10n.collectionRulesTags,
              busy: busy,
            ),
            SizedBox(height: spacing.lg),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: [
                  AppButton(
                    key: const Key('collection-rules-recalc'),
                    label: l10n.collectionRulesRecalc,
                    variant: AppButtonVariant.secondary,
                    isLoading: _recalculating,
                    onPressed: busy || _recalculating || _dirty
                        ? null
                        : _recalculate,
                  ),
                  AppButton(
                    key: const Key('collection-rules-save'),
                    label: l10n.commonSave,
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
}
