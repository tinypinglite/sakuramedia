import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_selection_policy_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_policy_widgets.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_preview_section.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_rule_sections.dart';
import 'package:sakuramedia/features/settings/providers/indexer_settings_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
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

/// 移动端「下载选源策略」子页：由 [DownloadSelectionPolicyContent] 统一承接返回拦截与状态同步。
class MobileDownloadSelectionPolicyPage extends StatelessWidget {
  const MobileDownloadSelectionPolicyPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const DownloadSelectionPolicyContent(mobile: true);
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

  AppMobileSubpageBackInterceptorController? _backInterceptor;
  late final AppMobileSubpageBackHandler _backHandler = _handleMobileBack;
  int _initializedVersion = -1;
  int _discardRevision = 0;
  bool _localTextEdits = false;
  bool _showRuleErrors = false;
  bool _lastReportedDirty = false;

  DownloadSelectionPolicy get _notifier =>
      ref.read(downloadSelectionPolicyProvider.notifier);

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
  void dispose() {
    _backInterceptor?.detach(_backHandler);
    _minSizeController.dispose();
    _maxSizeController.dispose();
    _minSeedersController.dispose();
    _maxAgeController.dispose();
    super.dispose();
  }

  Future<bool> _handleMobileBack() async {
    if (!_lastReportedDirty) return true;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.downloadSelectionDiscardTitle,
      message: l10n.downloadSelectionDiscardMessage,
      confirmLabel: l10n.downloadSelectionDiscardConfirm,
      danger: true,
    );
    if (!mounted || !confirmed) return false;
    _discard();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(downloadSelectionPolicyProvider, (_, next) {
      _syncDirty(next.value);
    });
    final policyAsync = ref.watch(downloadSelectionPolicyProvider);
    final policyState = policyAsync.value;
    if (policyState != null) _syncControllers(policyState);
    final dirty =
        policyState != null && (policyState.isDirty || _localTextEdits);

    if (policyAsync.isLoading && policyState == null) {
      return _wrapShell(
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
      return _wrapShell(
        widget.mobile
            ? AppMobileSectionError(
                title: l10n.downloadSelectionLoadFailed,
                message: errorText,
                onRetry: _notifier.reload,
                retryButtonKey: const Key(
                  'mobile-download-selection-retry-button',
                ),
              )
            : AppSectionError(
                title: l10n.downloadSelectionLoadFailed,
                message: errorText,
                onRetry: _notifier.reload,
              ),
      );
    }
    if (policyState == null) return const SizedBox.shrink();

    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      color: widget.mobile ? context.appColors.surfaceCard : Colors.transparent,
      child: Column(
        children: [
          if (!widget.mobile) _buildDesktopHeader(policyState, dirty),
          Expanded(
            child: SingleChildScrollView(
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
                    _buildScopeSection(policyState.draft),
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

  void _syncDirty(DownloadSelectionPolicyState? policyState) {
    final dirty =
        policyState != null && (policyState.isDirty || _localTextEdits);
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    _backInterceptor?.setCanPop(!dirty);
    widget.onDirtyChanged?.call(dirty);
  }

  Widget _buildScopeSection(DownloadSelectionRulesDto rules) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return AppSettingsGroup(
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
                    label: l10n.downloadSelectionAny,
                    isSelected: rules.indexerKinds.isEmpty,
                    tone: rules.indexerKinds.isEmpty
                        ? AppPillTone.primary
                        : AppPillTone.neutral,
                    onTap: () => _notifier.mutateDraft(
                      (r) => r.copyWith(indexerKinds: const <String>[]),
                    ),
                  ),
                  for (final (kind, label) in const <(String, String)>[
                    ('pt', 'PT'),
                    ('bt', 'BT'),
                  ])
                    AppPillButton(
                      label: label,
                      isSelected: rules.indexerKinds.contains(kind),
                      tone: rules.indexerKinds.contains(kind)
                          ? AppPillTone.primary
                          : AppPillTone.neutral,
                      onTap: () => _notifier.mutateDraft((r) {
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
        DownloadSelectionIndexerSection(
          title: l10n.downloadSelectionIndexerNamesLabel,
          pickerDescription: l10n.downloadSelectionIndexerNamesPickerHint,
          selectedNames: rules.indexerNames,
          onChanged: (names) =>
              _notifier.mutateDraft((r) => r.copyWith(indexerNames: names)),
          bodyBuilder: (context, warningNames) => DownloadSelectionStringPills(
            values: rules.indexerNames,
            emptyLabel: l10n.downloadSelectionAllIndexers,
            warningNames: warningNames,
          ),
        ),
        DownloadSelectionSectionPadding(
          child: _buildFieldPair(
            context,
            _buildSizeField(
              controller: _minSizeController,
              label: l10n.downloadSelectionMinSizeLabel,
              validator: _validateMinSize,
            ),
            _buildSizeField(
              controller: _maxSizeController,
              label: l10n.downloadSelectionMaxSizeLabel,
              helperText: l10n.downloadSelectionNoLimitHint,
              validator: _validateMaxSize,
            ),
          ),
        ),
        DownloadSelectionSectionPadding(
          child: _buildFieldPair(
            context,
            AppTextField(
              controller: _minSeedersController,
              label: l10n.downloadSelectionMinSeedersLabel,
              helperText: l10n.downloadSelectionMinSeedersHelper,
              keyboardType: TextInputType.number,
              validator: _validateMinSeeders,
              onChanged: (_) => _handleNumericTextChanged(),
            ),
            AppTextField(
              controller: _maxAgeController,
              label: l10n.downloadSelectionMaxAgeLabel,
              helperText: l10n.downloadSelectionNoLimitHint,
              keyboardType: TextInputType.number,
              validator: _validateMaxAge,
              onChanged: (_) => _handleNumericTextChanged(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSizeField({
    required TextEditingController controller,
    required String label,
    required FormFieldValidator<String> validator,
    String? helperText,
  }) {
    final spacing = context.appSpacing;
    return AppTextField(
      controller: controller,
      label: label,
      helperText: helperText,
      suffix: Padding(
        padding: EdgeInsetsDirectional.only(start: spacing.xs, end: spacing.md),
        child: Text('GiB', style: context.appText.captionMid),
      ),
      tightSuffix: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: validator,
      onChanged: (_) => _handleNumericTextChanged(),
    );
  }

  Widget _buildFieldPair(BuildContext context, Widget first, Widget second) {
    final spacing = context.appSpacing;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < context.appLayoutTokens.breakpointCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              SizedBox(height: spacing.md),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            SizedBox(width: spacing.md),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  Widget _buildSaveFooter(DownloadSelectionPolicyState state, bool dirty) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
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
            if (dirty) _buildUnsavedBadge(),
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
          if (dirty) ...[_buildUnsavedBadge(), SizedBox(width: spacing.md)],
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

  Widget _wrapShell(Widget child) {
    if (widget.mobile) return child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDesktopHeader(null, false),
        Expanded(child: child),
      ],
    );
  }

  Widget _buildUnsavedBadge() => AppBadge(
    key: const Key('download-selection-unsaved-badge'),
    label: AppLocalizations.of(context).configUnsavedBadge,
    tone: AppBadgeTone.warning,
    size: AppBadgeSize.compact,
  );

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
        onPressed: state.isSaving || !dirty ? null : () => _save(state),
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
            onPressed: _reloadAfterConflict,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLoading(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final radius = context.appRadius;
    Widget box(double height, {Color? color, BorderRadius? borderRadius}) =>
        Container(
          height: height,
          decoration: BoxDecoration(
            color: color ?? colors.surfaceMuted,
            borderRadius: borderRadius ?? radius.mdBorder,
          ),
        );
    return AppSkeletonizer(
      enabled: true,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(top: spacing.md, bottom: spacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            box(96),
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
                      box(
                        44,
                        color: colors.surfaceCard,
                        borderRadius: radius.smBorder,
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
    _notifier.discardDraft();
    _syncDirty(ref.read(downloadSelectionPolicyProvider).value);
  }

  Future<void> _save(DownloadSelectionPolicyState state) async {
    if (!_validateFormAndRules(state)) return;
    try {
      final saved = await _notifier.save();
      if (!mounted) return;
      if (saved) {
        setState(() {
          _localTextEdits = false;
          _showRuleErrors = false;
        });
        _syncDirty(ref.read(downloadSelectionPolicyProvider).value);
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
    if (!formValid ||
        (!rules.matchTitle && !rules.matchDescription) ||
        rules.ranking.isEmpty) {
      return false;
    }
    if (rules.ranking.contains(DownloadSelectionRanking.indexerPriority) &&
        rules.indexerPriorityNames.isEmpty) {
      return false;
    }
    final indexers = ref.read(indexerSettingsProvider).value?.saved.indexers;
    if (indexers != null) {
      final availableLower = {
        for (final item in indexers) item.name.toLowerCase(),
      };
      if (findUnavailableIndexerNames([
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
    );
    if (confirmed && mounted) await _notifier.reload();
  }

  void _handleNumericTextChanged() {
    setState(() => _localTextEdits = true);
    _notifier.clearPreview();
    final minSize = _parseGiB(_minSizeController.text);
    final maxSizeText = _maxSizeController.text.trim();
    final maxSize = maxSizeText.isEmpty ? null : _parseGiB(maxSizeText);
    final minSeeders = int.tryParse(_minSeedersController.text.trim());
    final maxAgeText = _maxAgeController.text.trim();
    final maxAge = maxAgeText.isEmpty ? null : int.tryParse(maxAgeText);
    if (minSize != null &&
        (maxSizeText.isEmpty || maxSize != null) &&
        minSeeders != null &&
        (maxAgeText.isEmpty || maxAge != null)) {
      _notifier.mutateDraft(
        (r) => r.copyWith(
          minSizeBytes: minSize,
          maxSizeBytes: maxSize,
          minSeeders: minSeeders,
          maxAgeDays: maxAge,
        ),
      );
    }
    _syncDirty(ref.read(downloadSelectionPolicyProvider).value);
  }

  String? _validateMinSize(String? value) {
    final bytes = _parseGiB(value ?? '');
    return bytes == null || bytes < 0
        ? AppLocalizations.of(context).downloadSelectionSizeInvalid
        : null;
  }

  String? _validateMaxSize(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final l10n = AppLocalizations.of(context);
    final bytes = _parseGiB(text);
    if (bytes == null || bytes <= 0) return l10n.downloadSelectionSizeInvalid;
    final minBytes = _parseGiB(_minSizeController.text) ?? 0;
    return bytes < minBytes ? l10n.downloadSelectionMaxSizeTooSmall : null;
  }

  String? _validateMinSeeders(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    return parsed == null || parsed < 0
        ? AppLocalizations.of(context).downloadSelectionSeedersInvalid
        : null;
  }

  String? _validateMaxAge(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    return parsed == null || parsed < 1 || parsed > 36500
        ? AppLocalizations.of(context).downloadSelectionMaxAgeInvalid
        : null;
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
