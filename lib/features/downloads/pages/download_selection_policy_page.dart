import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/configuration/data/dto/indexer_settings_dto.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/indexer_settings_provider.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_selection_policy_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_policy_widgets.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_preview_section.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_rule_sections.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

const int _bytesPerGiB = 1024 * 1024 * 1024;

/// 移动端「下载选源策略」子页：接入返回拦截，防止误丢未保存草稿。
class MobileDownloadSelectionPolicyPage extends ConsumerStatefulWidget {
  const MobileDownloadSelectionPolicyPage({super.key});

  @override
  ConsumerState<MobileDownloadSelectionPolicyPage> createState() =>
      _MobileDownloadSelectionPolicyPageState();
}

class _MobileDownloadSelectionPolicyPageState
    extends ConsumerState<MobileDownloadSelectionPolicyPage> {
  AppMobileSubpageBackInterceptorController? _backInterceptor;
  late final AppMobileSubpageBackHandler _backHandler = _handleBack;
  bool _dirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final interceptor = AppMobileSubpageBackInterceptor.maybeOf(context);
    if (identical(interceptor, _backInterceptor)) return;
    _backInterceptor?.detach(_backHandler);
    _backInterceptor = interceptor;
    interceptor?.attach(_backHandler);
    interceptor?.setCanPop(!_dirty);
  }

  @override
  void dispose() {
    _backInterceptor?.detach(_backHandler);
    super.dispose();
  }

  Future<bool> _handleBack() async {
    if (!_dirty) return true;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.downloadSelectionDiscardTitle,
      message: l10n.downloadSelectionDiscardMessage,
      confirmLabel: l10n.downloadSelectionDiscardConfirm,
      danger: true,
      dialogKey: const Key('download-selection-discard-dialog'),
      confirmKey: const Key('download-selection-discard-confirm'),
    );
    if (!mounted || !confirmed) return false;
    setState(() => _dirty = false);
    _backInterceptor?.setCanPop(true);
    ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const Key('mobile-settings-download-selection'),
      child: DownloadSelectionPolicyContent(
        mobile: true,
        onDirtyChanged: (dirty) {
          if (!mounted || _dirty == dirty) return;
          setState(() => _dirty = dirty);
          _backInterceptor?.setCanPop(!dirty);
        },
      ),
    );
  }
}

/// 下载选源策略双端共享主体（桌面端挂在系统设置页签内，移动端由 [MobileDownloadSelectionPolicyPage] 承接）。
class DownloadSelectionPolicyContent extends ConsumerStatefulWidget {
  const DownloadSelectionPolicyContent({
    super.key,
    required this.mobile,
    this.onDirtyChanged,
  });

  final bool mobile;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<DownloadSelectionPolicyContent> createState() =>
      _DownloadSelectionPolicyContentState();
}

class _DownloadSelectionPolicyContentState
    extends ConsumerState<DownloadSelectionPolicyContent> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _minSizeController = TextEditingController();
  final TextEditingController _maxSizeController = TextEditingController();
  final TextEditingController _minSeedersController = TextEditingController();
  final TextEditingController _maxAgeController = TextEditingController();

  int _initializedVersion = -1;
  int _discardRevision = 0;
  bool _localTextEdits = false;
  bool _showRuleErrors = false;
  bool _lastReportedDirty = false;

  @override
  void dispose() {
    _minSizeController.dispose();
    _maxSizeController.dispose();
    _minSeedersController.dispose();
    _maxAgeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final policyAsync = ref.watch(downloadSelectionPolicyProvider);
    final policyState = policyAsync.value;
    if (policyState != null) _syncControllers(policyState);
    final dirty =
        policyState != null && (policyState.isDirty || _localTextEdits);
    _reportDirty(dirty);

    if (policyAsync.isLoading && policyState == null) {
      return _buildBodyShell(
        widget.mobile
            ? _buildMobileLoading(context)
            : const Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (policyAsync.hasError && policyState == null) {
      final l10n = AppLocalizations.of(context);
      final errorText = apiErrorMessage(
        policyAsync.error!,
        fallback: l10n.downloadSelectionLoadFailedFallback,
        l10n: l10n,
      );
      Future<void> retry() =>
          ref.read(downloadSelectionPolicyProvider.notifier).reload();
      return _buildBodyShell(
        widget.mobile
            ? AppMobileSectionError(
                title: l10n.downloadSelectionLoadFailed,
                message: errorText,
                onRetry: retry,
                retryButtonKey: const Key(
                  'mobile-download-selection-retry-button',
                ),
              )
            : AppSectionError(
                title: l10n.downloadSelectionLoadFailed,
                message: errorText,
                onRetry: retry,
              ),
      );
    }
    if (policyState == null) return const SizedBox.shrink();

    final indexerAsync = ref.watch(indexerSettingsProvider);
    final availableNames =
        (indexerAsync.value?.saved.indexers ?? const <IndexerEntryDto>[])
            .map((item) => item.name)
            .toList(growable: false);
    final availableLower =
        indexerAsync.hasValue &&
            !indexerAsync.isLoading &&
            !indexerAsync.hasError
        ? availableNames.map((item) => item.toLowerCase()).toSet()
        : null;

    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      key: const Key('download-selection-policy-content'),
      color: widget.mobile ? context.appColors.surfaceCard : Colors.transparent,
      child: Column(
        children: [
          if (!widget.mobile) _buildDesktopHeader(policyState, dirty),
          Expanded(
            child: SingleChildScrollView(
              key: const Key('download-selection-policy-scroll'),
              padding: EdgeInsets.only(
                top: widget.mobile ? spacing.md : 0,
                right: widget.mobile ? 0 : spacing.lg,
                bottom: spacing.xxl,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppNoticeCard(
                      leadingIcon: Icons.filter_alt_outlined,
                      title: l10n.downloadSelectionOverviewTitle,
                      description: l10n.downloadSelectionOverviewDescription,
                    ),
                    if (policyState.hasVersionConflict) ...[
                      SizedBox(height: spacing.md),
                      _buildVersionConflictBanner(context),
                    ],
                    SizedBox(height: spacing.lg),
                    _buildScopeSection(
                      policyState.draft,
                      availableNames: availableNames,
                      availableLower: availableLower,
                    ),
                    SizedBox(height: spacing.lg),
                    DownloadSelectionRuleSections(
                      mobile: widget.mobile,
                      showRuleErrors: _showRuleErrors,
                    ),
                    SizedBox(height: spacing.lg),
                    DownloadSelectionPreviewSection(
                      onValidateRules: () => _validateFormAndRules(policyState),
                      discardRevision: _discardRevision,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.mobile) _buildSaveFooter(policyState, dirty),
        ],
      ),
    );
  }

  void _syncControllers(DownloadSelectionPolicyState state) {
    if (_initializedVersion == state.saved.version) return;
    _initializedVersion = state.saved.version;
    _localTextEdits = false;
    _minSizeController.text = _formatGiB(state.draft.minSizeBytes);
    _maxSizeController.text = state.draft.maxSizeBytes == null
        ? ''
        : _formatGiB(state.draft.maxSizeBytes!);
    _minSeedersController.text = '${state.draft.minSeeders}';
    _maxAgeController.text = state.draft.maxAgeDays?.toString() ?? '';
  }

  void _reportDirty(bool dirty) {
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDirtyChanged?.call(dirty);
    });
  }

  void _mutateDraft(
    DownloadSelectionRulesDto Function(DownloadSelectionRulesDto rules)
    transform,
  ) {
    final current = ref.read(downloadSelectionPolicyProvider).value;
    if (current == null) return;
    ref
        .read(downloadSelectionPolicyProvider.notifier)
        .updateDraft(transform(current.draft));
  }

  Widget _buildScopeSection(
    DownloadSelectionRulesDto rules, {
    required List<String> availableNames,
    required Set<String>? availableLower,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final unknownNames = findUnavailableIndexerNames(
      rules.indexerNames,
      availableLower,
    );
    return AppSettingsGroup(
      key: const Key('download-selection-scope-section'),
      header: l10n.downloadSelectionScopeSection,
      children: [
        DownloadSelectionSectionPadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.downloadSelectionIndexerKindsLabel,
                style: context.appText.caption,
              ),
              SizedBox(height: spacing.sm),
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                children: [
                  AppPillButton(
                    key: const Key('download-selection-indexer-kind-all'),
                    label: l10n.downloadSelectionAny,
                    isSelected: rules.indexerKinds.isEmpty,
                    tone: rules.indexerKinds.isEmpty
                        ? AppPillTone.primary
                        : AppPillTone.neutral,
                    onTap: () => _mutateDraft(
                      (r) => r.copyWith(indexerKinds: const <String>[]),
                    ),
                  ),
                  for (final (kind, label) in const <(String, String)>[
                    ('pt', 'PT'),
                    ('bt', 'BT'),
                  ])
                    AppPillButton(
                      key: Key('download-selection-indexer-kind-$kind'),
                      label: label,
                      isSelected: rules.indexerKinds.contains(kind),
                      tone: rules.indexerKinds.contains(kind)
                          ? AppPillTone.primary
                          : AppPillTone.neutral,
                      onTap: () => _mutateDraft((r) {
                        final next = List<String>.of(r.indexerKinds);
                        if (!next.remove(kind)) next.add(kind);
                        return r.copyWith(indexerKinds: next);
                      }),
                    ),
                ],
              ),
            ],
          ),
        ),
        DownloadSelectionSectionPadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.downloadSelectionIndexerNamesLabel,
                      style: context.appText.caption,
                    ),
                  ),
                  AppTextButton(
                    key: const Key('download-selection-indexer-names-edit'),
                    label: l10n.commonEdit,
                    size: AppTextButtonSize.xSmall,
                    emphasis: AppTextButtonEmphasis.accent,
                    onPressed: () =>
                        unawaited(_pickIndexerNames(rules, availableNames)),
                  ),
                ],
              ),
              SizedBox(height: spacing.xs),
              DownloadSelectionStringPills(
                values: rules.indexerNames,
                emptyLabel: l10n.downloadSelectionAllIndexers,
                warningNames: unknownNames.toSet(),
              ),
              if (unknownNames.isNotEmpty) ...[
                SizedBox(height: spacing.sm),
                Text(
                  l10n.downloadSelectionIndexerUnavailableWarning(
                    unknownNames.join(', '),
                  ),
                  style: context.appText.captionWarning,
                ),
              ],
            ],
          ),
        ),
        DownloadSelectionSectionPadding(
          child: _AdaptiveFieldRow(
            children: <Widget>[
              AppTextField(
                fieldKey: const Key('download-selection-min-size'),
                controller: _minSizeController,
                label: l10n.downloadSelectionMinSizeLabel,
                suffix: _unitSuffix(
                  context,
                  key: const Key('download-selection-min-size-unit'),
                  unit: 'GiB',
                ),
                tightSuffix: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: _validateMinSize,
                onChanged: (_) => _handleNumericTextChanged(),
              ),
              AppTextField(
                fieldKey: const Key('download-selection-max-size'),
                controller: _maxSizeController,
                label: l10n.downloadSelectionMaxSizeLabel,
                helperText: l10n.downloadSelectionNoLimitHint,
                suffix: _unitSuffix(
                  context,
                  key: const Key('download-selection-max-size-unit'),
                  unit: 'GiB',
                ),
                tightSuffix: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: _validateMaxSize,
                onChanged: (_) => _handleNumericTextChanged(),
              ),
            ],
          ),
        ),
        DownloadSelectionSectionPadding(
          child: _AdaptiveFieldRow(
            children: <Widget>[
              AppTextField(
                fieldKey: const Key('download-selection-min-seeders'),
                controller: _minSeedersController,
                label: l10n.downloadSelectionMinSeedersLabel,
                keyboardType: TextInputType.number,
                validator: _validateMinSeeders,
                onChanged: (_) => _handleNumericTextChanged(),
              ),
              AppTextField(
                fieldKey: const Key('download-selection-max-age'),
                controller: _maxAgeController,
                label: l10n.downloadSelectionMaxAgeLabel,
                helperText: l10n.downloadSelectionNoLimitHint,
                keyboardType: TextInputType.number,
                validator: _validateMaxAge,
                onChanged: (_) => _handleNumericTextChanged(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSaveFooter(DownloadSelectionPolicyState state, bool dirty) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final badge = _buildUnsavedBadge(dirty);
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: spacing.sm),
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          border: Border(top: BorderSide(color: colors.divider)),
        ),
        child: Row(
          children: [
            ?badge,
            const Spacer(),
            ..._buildPolicyButtons(
              state,
              dirty,
              buttonSize: AppButtonSize.medium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopHeader(DownloadSelectionPolicyState? state, bool dirty) {
    final spacing = context.appSpacing;
    final badge = _buildUnsavedBadge(dirty);
    return Padding(
      key: const Key('download-selection-desktop-header'),
      padding: EdgeInsets.only(right: spacing.lg, bottom: spacing.lg),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context).configTabDownloadSelection,
              style: context.appText.title,
            ),
          ),
          if (badge != null) ...[badge, SizedBox(width: spacing.md)],
          if (state != null)
            ..._buildPolicyButtons(
              state,
              dirty,
              buttonSize: AppButtonSize.small,
            ),
        ],
      ),
    );
  }

  Widget _buildBodyShell(Widget child) {
    if (widget.mobile) return child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDesktopHeader(null, false),
        Expanded(child: child),
      ],
    );
  }

  Widget? _buildUnsavedBadge(bool dirty) {
    if (!dirty) return null;
    return AppBadge(
      key: const Key('download-selection-unsaved-badge'),
      label: AppLocalizations.of(context).configUnsavedBadge,
      tone: AppBadgeTone.warning,
      size: AppBadgeSize.compact,
    );
  }

  List<Widget> _buildPolicyButtons(
    DownloadSelectionPolicyState state,
    bool dirty, {
    required AppButtonSize buttonSize,
  }) {
    final l10n = AppLocalizations.of(context);
    return <Widget>[
      if (dirty) ...[
        AppButton(
          key: const Key('download-selection-discard-button'),
          label: l10n.downloadSelectionDiscard,
          variant: AppButtonVariant.ghost,
          size: buttonSize,
          onPressed: state.isSaving ? null : _discard,
        ),
        SizedBox(width: context.appSpacing.sm),
      ],
      AppButton(
        key: const Key('download-selection-save-button'),
        label: l10n.downloadSelectionSave,
        variant: AppButtonVariant.primary,
        size: buttonSize,
        isLoading: state.isSaving,
        onPressed: state.isSaving || !dirty
            ? null
            : () => unawaited(_save(state)),
      ),
    ];
  }

  Widget _buildVersionConflictBanner(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const Key('download-selection-version-conflict'),
      padding: EdgeInsets.all(context.appSpacing.md),
      decoration: BoxDecoration(
        color: context.appColors.warningSurface,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.downloadSelectionVersionConflict,
              style: context.appText.captionWarning,
            ),
          ),
          SizedBox(width: context.appSpacing.sm),
          AppButton(
            key: const Key('download-selection-reload-button'),
            label: l10n.downloadSelectionReloadLatest,
            size: AppButtonSize.xSmall,
            onPressed: () => unawaited(_reloadAfterConflict()),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLoading(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final radius = context.appRadius;
    return AppSkeletonizer(
      enabled: true,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(top: spacing.md, bottom: spacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 96,
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: radius.mdBorder,
              ),
            ),
            for (var section = 0; section < 3; section++) ...[
              SizedBox(height: spacing.lg),
              Container(
                padding: EdgeInsets.all(spacing.lg),
                decoration: BoxDecoration(
                  color: colors.surfaceMuted,
                  borderRadius: radius.mdBorder,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var row = 0; row < 3; row++) ...[
                      if (row > 0) SizedBox(height: spacing.md),
                      Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: colors.surfaceCard,
                          borderRadius: radius.smBorder,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _discard() {
    _initializedVersion = -1;
    setState(() {
      _localTextEdits = false;
      _showRuleErrors = false;
      _discardRevision++;
    });
    ref.read(downloadSelectionPolicyProvider.notifier).discardDraft();
  }

  Future<void> _save(DownloadSelectionPolicyState state) async {
    if (!_validateFormAndRules(state)) return;
    try {
      final saved = await ref
          .read(downloadSelectionPolicyProvider.notifier)
          .save();
      if (!mounted) return;
      if (saved) {
        setState(() {
          _localTextEdits = false;
          _showRuleErrors = false;
        });
        showToast(
          AppLocalizations.of(context).downloadSelectionSaved,
          tone: AppToastTone.success,
        );
      }
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.downloadSelectionSaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  bool _validateFormAndRules(DownloadSelectionPolicyState state) {
    setState(() => _showRuleErrors = true);
    final formValid = _formKey.currentState?.validate() ?? false;
    final rules = state.draft;
    if (!formValid || (!rules.matchTitle && !rules.matchDescription)) {
      return false;
    }
    if (rules.ranking.isEmpty) return false;
    if (rules.ranking.contains(DownloadSelectionRanking.indexerPriority) &&
        rules.indexerPriorityNames.isEmpty) {
      return false;
    }
    final indexers = ref.read(indexerSettingsProvider).value?.saved.indexers;
    if (indexers != null) {
      final availableLower = indexers
          .map((item) => item.name.toLowerCase())
          .toSet();
      if (findUnavailableIndexerNames(<String>[
        ...rules.indexerNames,
        ...rules.indexerPriorityNames,
      ], availableLower).isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  Future<void> _reloadAfterConflict() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.downloadSelectionReloadTitle,
      message: l10n.downloadSelectionReloadMessage,
      confirmLabel: l10n.downloadSelectionReloadConfirm,
      confirmKey: const Key('download-selection-reload-confirm'),
    );
    if (!confirmed || !mounted) return;
    await ref.read(downloadSelectionPolicyProvider.notifier).reload();
  }

  void _handleNumericTextChanged() {
    setState(() => _localTextEdits = true);
    ref.read(downloadSelectionPolicyProvider.notifier).clearPreview();
    final minSize = _parseGiB(_minSizeController.text);
    final maxSizeText = _maxSizeController.text.trim();
    final maxSize = maxSizeText.isEmpty ? null : _parseGiB(maxSizeText);
    final minSeeders = int.tryParse(_minSeedersController.text.trim());
    final maxAgeText = _maxAgeController.text.trim();
    final maxAge = maxAgeText.isEmpty ? null : int.tryParse(maxAgeText);
    if (minSize == null ||
        (maxSizeText.isNotEmpty && maxSize == null) ||
        minSeeders == null ||
        (maxAgeText.isNotEmpty && maxAge == null)) {
      return;
    }
    _mutateDraft(
      (r) => r.copyWith(
        minSizeBytes: minSize,
        maxSizeBytes: maxSize,
        minSeeders: minSeeders,
        maxAgeDays: maxAge,
      ),
    );
  }

  Future<void> _pickIndexerNames(
    DownloadSelectionRulesDto rules,
    List<String> availableNames,
  ) async {
    final l10n = AppLocalizations.of(context);
    final result = await showDownloadSelectionIndexerPicker(
      context,
      title: l10n.downloadSelectionIndexerNamesLabel,
      description: l10n.downloadSelectionIndexerNamesPickerHint,
      availableNames: availableNames,
      selectedNames: rules.indexerNames,
    );
    if (result != null) {
      _mutateDraft((r) => r.copyWith(indexerNames: result));
    }
  }

  String? _validateMinSize(String? value) {
    final bytes = _parseGiB(value ?? '');
    if (bytes == null || bytes < 0) {
      return AppLocalizations.of(context).downloadSelectionSizeInvalid;
    }
    return null;
  }

  String? _validateMaxSize(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final l10n = AppLocalizations.of(context);
    final bytes = _parseGiB(text);
    if (bytes == null || bytes <= 0) return l10n.downloadSelectionSizeInvalid;
    final minBytes = _parseGiB(_minSizeController.text) ?? 0;
    if (bytes < minBytes) return l10n.downloadSelectionMaxSizeTooSmall;
    return null;
  }

  String? _validateMinSeeders(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 0) {
      return AppLocalizations.of(context).downloadSelectionSeedersInvalid;
    }
    return null;
  }

  String? _validateMaxAge(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < 1 || parsed > 36500) {
      return AppLocalizations.of(context).downloadSelectionMaxAgeInvalid;
    }
    return null;
  }

  Widget _unitSuffix(
    BuildContext context, {
    required Key key,
    required String unit,
  }) {
    final spacing = context.appSpacing;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: spacing.xs, end: spacing.md),
      child: Text(unit, key: key, style: context.appText.captionMid),
    );
  }

  static int? _parseGiB(String value) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
    return (parsed * _bytesPerGiB).round();
  }

  static String _formatGiB(int bytes) {
    final value = bytes / _bytesPerGiB;
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
}

class _AdaptiveFieldRow extends StatelessWidget {
  const _AdaptiveFieldRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < context.appLayoutTokens.breakpointCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < children.length; index++) ...[
                if (index > 0) SizedBox(height: spacing.md),
                children[index],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var index = 0; index < children.length; index++) ...[
              if (index > 0) SizedBox(width: spacing.md),
              Expanded(child: children[index]),
            ],
          ],
        );
      },
    );
  }
}
