import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_restart_notice_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';

class PluginBindingsSection extends ConsumerWidget {
  const PluginBindingsSection({
    super.key,
    this.onDirtyChanged,
    this.onSavingChanged,
  });

  final ValueChanged<bool>? onDirtyChanged;
  final ValueChanged<bool>? onSavingChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bindings = ref.watch(pluginBindingsProvider);
    final l10n = AppLocalizations.of(context);
    final isMobile = AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
    return bindings.when(
      loading: () => const AppSkeletonizer(
        child: _PluginBindingsForm(data: PluginBindingsDto(), loading: true),
      ),
      error: (error, _) {
        final message = apiErrorMessage(
          error,
          fallback: l10n.pluginBindingsLoadFailed,
          l10n: l10n,
        );
        Future<void> retry() async => ref.invalidate(pluginBindingsProvider);
        return isMobile
            ? AppMobileSectionError(
                title: l10n.pluginBindingsTitle,
                message: message,
                onRetry: retry,
              )
            : AppSectionError(
                title: l10n.pluginBindingsTitle,
                message: message,
                onRetry: retry,
              );
      },
      data: (data) => _PluginBindingsForm(
        key: ValueKey(
          '${data.statsSource}-${data.reviewSource}-'
          '${data.availableStatsSources.length}-'
          '${data.availableReviewSources.length}',
        ),
        data: data,
        onDirtyChanged: onDirtyChanged,
        onSavingChanged: onSavingChanged,
      ),
    );
  }
}

class _PluginBindingsForm extends ConsumerStatefulWidget {
  const _PluginBindingsForm({
    super.key,
    required this.data,
    this.onDirtyChanged,
    this.onSavingChanged,
    this.loading = false,
  });

  final PluginBindingsDto data;
  final ValueChanged<bool>? onDirtyChanged;
  final ValueChanged<bool>? onSavingChanged;
  final bool loading;

  @override
  ConsumerState<_PluginBindingsForm> createState() =>
      _PluginBindingsFormState();
}

class _PluginBindingsFormState extends ConsumerState<_PluginBindingsForm> {
  late String? _statsSource;
  late String? _reviewSource;
  bool _saving = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _statsSource = widget.data.statsSource;
    _reviewSource = widget.data.reviewSource;
  }

  bool get _dirty =>
      _statsSource != widget.data.statsSource ||
      _reviewSource != widget.data.reviewSource;

  Future<void> _save() async {
    if (_saving || !_dirty) return;
    setState(() => _saving = true);
    widget.onSavingChanged?.call(true);
    try {
      await ref
          .read(pluginsApiProvider)
          .updateBindings(
            statsSource: _availableSourceId(
              _statsSource,
              widget.data.availableStatsSources,
            ),
            reviewSource: _availableSourceId(
              _reviewSource,
              widget.data.availableReviewSources,
            ),
          );
      if (!mounted) return;
      setState(() => _saving = false);
      widget.onSavingChanged?.call(false);
      widget.onDirtyChanged?.call(false);
      ref.invalidate(pluginBindingsProvider);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      widget.onSavingChanged?.call(false);
      showToast(
        apiErrorMessage(
          error,
          fallback: _l10n.pluginBindingsSaveFailed,
          l10n: _l10n,
        ),
        tone: AppToastTone.error,
      );
      return;
    }
    if (!mounted) return;
    await showPluginRestartNoticeDialog(
      context,
      action: PluginRestartNoticeAction.bindingsSaved,
    );
  }

  Widget _buildSourcePicker(
    BuildContext context, {
    required String label,
    required String emptyMessage,
    required String? value,
    required List<PluginBindingSourceDto> sources,
    required ValueChanged<String?> onChanged,
  }) {
    if (sources.isEmpty) {
      return Text(emptyMessage, style: context.appText.caption);
    }
    return AppSelectField<String?>(
      label: label,
      value: value,
      onChanged: widget.loading
          ? null
          : (next) {
              setState(() => onChanged(next));
              widget.onDirtyChanged?.call(_dirty);
            },
      items: <DropdownMenuItem<String?>>[
        DropdownMenuItem<String?>(
          value: null,
          child: Text(_l10n.pluginBindingsUnbound),
        ),
        for (final source in sources)
          DropdownMenuItem<String?>(
            value: source.pluginId,
            child: Text(source.displayName),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final statsSources = widget.data.availableStatsSources;
    final reviewSources = widget.data.availableReviewSources;
    final unavailableBindings = <String>[
      if (widget.data.statsSource != null && !widget.data.statsSourceAvailable)
        _l10n.pluginBindingsSourceUnavailable(
          widget.data.statsSourceDisplayName ?? widget.data.statsSource!,
        ),
      if (widget.data.reviewSource != null &&
          !widget.data.reviewSourceAvailable)
        _l10n.pluginBindingsSourceUnavailable(
          widget.data.reviewSourceDisplayName ?? widget.data.reviewSource!,
        ),
    ];

    return AppContentCard(
      key: const Key('plugin-bindings-card'),
      title: _l10n.pluginBindingsTitle,
      headerTrailing: _dirty
          ? AppPill(label: _l10n.configUnsavedBadge, tone: AppPillTone.warning)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppNoticeCard(
            leadingIcon: Icons.hub_outlined,
            description: _l10n.pluginBindingsDescription,
          ),
          SizedBox(height: spacing.lg),
          for (final message in unavailableBindings) ...[
            Text(message, style: context.appText.captionError),
            SizedBox(height: spacing.md),
          ],
          if (statsSources.isEmpty && reviewSources.isEmpty)
            AppEmptyState(
              key: const Key('plugin-bindings-empty-state'),
              icon: Icons.extension_off_outlined,
              message: _l10n.pluginBindingsEmpty,
            )
          else ...[
            _buildSourcePicker(
              context,
              label: _l10n.pluginBindingsStatsLabel,
              emptyMessage: _l10n.pluginBindingsNoStatsSource,
              value: _statsSource,
              sources: statsSources,
              onChanged: (next) => _statsSource = next,
            ),
            SizedBox(height: spacing.md),
            _buildSourcePicker(
              context,
              label: _l10n.pluginBindingsReviewLabel,
              emptyMessage: _l10n.pluginBindingsNoReviewSource,
              value: _reviewSource,
              sources: reviewSources,
              onChanged: (next) => _reviewSource = next,
            ),
            SizedBox(height: spacing.lg),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(
                key: const Key('plugin-bindings-save-button'),
                label: _l10n.pluginBindingsSave,
                isLoading: _saving,
                onPressed: _dirty && !widget.loading && !_saving ? _save : null,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _availableSourceId(
    String? value,
    List<PluginBindingSourceDto> sources,
  ) {
    if (value == null) return null;
    return sources.any((source) => source.pluginId == value) ? value : null;
  }
}
