import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_bindings_section.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_restart_notice_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';

class MetadataSourcesPage extends ConsumerStatefulWidget {
  const MetadataSourcesPage({
    super.key,
    required this.active,
    this.mobile = false,
    this.onDirtyChanged,
  });

  final bool active;
  final bool mobile;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<MetadataSourcesPage> createState() =>
      _MetadataSourcesPageState();
}

class _MetadataSourcesPageState extends ConsumerState<MetadataSourcesPage> {
  List<MetadataSourceDto>? _draftSources;
  bool _saving = false;
  bool _bindingsDirty = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);
  bool get _orderDirty => _draftSources != null;
  bool get _dirty => _orderDirty || _bindingsDirty;

  @override
  void didUpdateWidget(covariant MetadataSourcesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active && !widget.mobile && _dirty) {
      _draftSources = null;
      _bindingsDirty = false;
    }
  }

  Future<void> _refresh() async {
    if (_saving || ref.read(metadataSourcesProvider).isLoading) return;
    await ref.read(metadataSourcesProvider.notifier).reload();
    if (!mounted) return;
    if (_draftSources != null) {
      setState(() => _draftSources = null);
    }
    widget.onDirtyChanged?.call(_dirty);
  }

  void _move(List<MetadataSourceDto> current, int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= current.length) return;
    final next = List<MetadataSourceDto>.of(current);
    final item = next.removeAt(index);
    next.insert(target, item);
    setState(() => _draftSources = next);
    widget.onDirtyChanged?.call(_dirty);
  }

  Future<void> _save() async {
    final draft = _draftSources;
    if (_saving || draft == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(metadataSourcesProvider.notifier).reorder(draft);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _draftSources = null;
      });
      widget.onDirtyChanged?.call(_dirty);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(
        apiErrorMessage(
          error,
          fallback: _l10n.metadataSourcesSaveFailed,
          l10n: _l10n,
        ),
        tone: AppToastTone.error,
      );
      return;
    }
    if (!mounted) return;
    await showPluginRestartNoticeDialog(
      context,
      action: PluginRestartNoticeAction.metadataOrderSaved,
    );
  }

  void _handleBindingsDirtyChanged(bool dirty) {
    if (_bindingsDirty == dirty) return;
    _bindingsDirty = dirty;
    widget.onDirtyChanged?.call(_dirty);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active && !widget.mobile) return const SizedBox.shrink();
    final asyncSources = ref.watch(metadataSourcesProvider);
    final content = _buildContent(context, asyncSources);
    return AppPageRefreshScope(
      onRefresh: _refresh,
      child: widget.mobile
          ? ColoredBox(
              color: context.appColors.surfaceCard,
              child: MobileConfigRefreshBody(
                onRefresh: _refresh,
                child: content,
              ),
            )
          : content,
    );
  }

  Widget _buildContent(
    BuildContext context,
    AsyncValue<List<MetadataSourceDto>> asyncSources,
  ) {
    final spacing = context.appSpacing;
    if (asyncSources.isLoading && !asyncSources.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    if (asyncSources.hasError && !asyncSources.hasValue) {
      return AppSectionError(
        title: _l10n.metadataSourcesLoadFailed,
        message: apiErrorMessage(
          asyncSources.error!,
          fallback: _l10n.metadataSourcesLoadFailed,
          l10n: _l10n,
        ),
        onRetry: () => ref.read(metadataSourcesProvider.notifier).reload(),
      );
    }

    final sources = _draftSources ?? asyncSources.requireValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppNoticeCard(
          leadingIcon: Icons.swap_vert_rounded,
          title: _l10n.metadataSourcesOrderTitle,
          description: _l10n.metadataSourcesOrderDescription,
        ),
        SizedBox(height: spacing.lg),
        AppContentCard(
          title: _l10n.metadataSourcesOrderTitle,
          child: sources.isEmpty
              ? AppEmptyState(
                  key: const Key('metadata-sources-empty-state'),
                  icon: Icons.extension_off_outlined,
                  message: _l10n.metadataSourcesOrderEmpty,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < sources.length; index++) ...[
                      if (index > 0) SizedBox(height: spacing.sm),
                      _MetadataSourceTile(
                        leading: SizedBox(
                          width: spacing.xl,
                          child: Text(
                            '${index + 1}',
                            textAlign: TextAlign.center,
                            style: context.appText.captionStrong,
                          ),
                        ),
                        displayName: sources[index].displayName,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIconButton(
                              icon: const Icon(Icons.keyboard_arrow_up_rounded),
                              tooltip: _l10n.metadataSourcesMoveUp,
                              onPressed: index > 0 && !_saving
                                  ? () => _move(sources, index, -1)
                                  : null,
                            ),
                            AppIconButton(
                              key: Key(
                                'metadata-source-down-${sources[index].pluginId}',
                              ),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                              tooltip: _l10n.metadataSourcesMoveDown,
                              onPressed: index < sources.length - 1 && !_saving
                                  ? () => _move(sources, index, 1)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                    SizedBox(height: spacing.lg),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: AppButton(
                        key: const Key('metadata-sources-save-button'),
                        label: _l10n.metadataSourcesSaveOrder,
                        isLoading: _saving,
                        onPressed: _orderDirty && !_saving ? _save : null,
                      ),
                    ),
                  ],
                ),
        ),
        _buildActorMovieSourcesCard(context, sources),
        SizedBox(height: spacing.md),
        Text(_l10n.metadataSourcesPluginsHint, style: context.appText.caption),
        SizedBox(height: spacing.lg),
        PluginBindingsSection(onDirtyChanged: _handleBindingsDirtyChanged),
      ],
    );
  }

  Widget _buildActorMovieSourcesCard(
    BuildContext context,
    List<MetadataSourceDto> sources,
  ) {
    final spacing = context.appSpacing;
    if (sources.isNotEmpty &&
        sources.every((source) => source.supportsActorMovies == null)) {
      // 旧版后端没有能力字段，隐藏卡片而不是误报「没有可用来源」。
      return const SizedBox.shrink();
    }
    final actorMovieSources = sources
        .where((source) => source.supportsActorMovies ?? false)
        .toList();
    return Padding(
      padding: EdgeInsets.only(top: spacing.md),
      child: AppContentCard(
        key: const Key('metadata-actor-movie-sources-card'),
        title: _l10n.metadataActorMovieSourcesTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _l10n.metadataActorMovieSourcesDescription,
              style: context.appText.caption,
            ),
            SizedBox(height: spacing.md),
            if (actorMovieSources.isEmpty)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(spacing.md),
                decoration: BoxDecoration(
                  color: context.appColors.warningSurface,
                  borderRadius: context.appRadius.mdBorder,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: context.appComponentTokens.iconSizeMd,
                      color: context.appTextPalette.warning,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Text(
                        _l10n.metadataActorMovieSourcesEmptyWarning,
                        style: context.appText.captionWarning,
                      ),
                    ),
                  ],
                ),
              )
            else
              for (
                var index = 0;
                index < actorMovieSources.length;
                index++
              ) ...[
                if (index > 0) SizedBox(height: spacing.sm),
                _MetadataSourceTile(
                  key: Key(
                    'metadata-actor-movie-source-${actorMovieSources[index].pluginId}',
                  ),
                  leading: Icon(
                    Icons.movie_outlined,
                    size: context.appComponentTokens.iconSizeMd,
                    color: context.appTextPalette.secondary,
                  ),
                  displayName: actorMovieSources[index].displayName,
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _MetadataSourceTile extends StatelessWidget {
  const _MetadataSourceTile({
    super.key,
    required this.leading,
    required this.displayName,
    this.trailing,
  });

  final Widget leading;
  final String displayName;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: context.appRadius.mdBorder,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        children: [
          leading,
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.bodyMid,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
