import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/metadata_field_priorities_section.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/movie_collection_rules_section.dart';
import 'package:sakuramedia/features/settings/widgets/movie_translation_settings_section.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_bindings_section.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_restart_notice_dialog.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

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
  AppMobileSubpageBackInterceptorController? _backInterceptor;
  late final AppMobileSubpageBackHandler _backHandler = _handleMobileBack;

  List<MetadataSourceDto>? _draftSources;
  bool _saving = false;
  bool _fieldPrioritiesDirty = false;
  bool _translationDirty = false;
  bool _collectionRulesDirty = false;
  bool _bindingsDirty = false;
  bool _fieldPrioritiesSaving = false;
  bool _translationSaving = false;
  bool _bindingsSaving = false;
  int _refreshRevision = 0;

  AppLocalizations get _l10n => AppLocalizations.of(context);
  bool get _orderDirty => _draftSources != null;
  bool get _dirty =>
      _orderDirty ||
      _fieldPrioritiesDirty ||
      _translationDirty ||
      _collectionRulesDirty ||
      _bindingsDirty;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.mobile) return;
    final interceptor = AppMobileSubpageBackInterceptor.maybeOf(context);
    if (identical(interceptor, _backInterceptor)) return;
    _backInterceptor?.detach(_backHandler);
    _backInterceptor = interceptor;
    interceptor?.attach(_backHandler);
    interceptor?.setCanPop(!_dirty);
  }

  @override
  void didUpdateWidget(covariant MetadataSourcesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active && !widget.mobile && _dirty) {
      _draftSources = null;
      _fieldPrioritiesDirty = false;
      _translationDirty = false;
      _collectionRulesDirty = false;
      _bindingsDirty = false;
      // 避免在 build/didUpdateWidget 期间同步触发父级 setState。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_dirty) {
          _notifyDirtyChanged();
        }
      });
    }
  }

  @override
  void dispose() {
    _backInterceptor?.detach(_backHandler);
    super.dispose();
  }

  Future<bool> _handleMobileBack() async {
    if (!_dirty) return true;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.configUnsavedChangesTitle,
      message: l10n.configLeaveUnsavedMessage,
      confirmLabel: l10n.configLeaveConfirm,
    );
    if (!mounted || !confirmed) return false;
    setState(() {
      _draftSources = null;
      _fieldPrioritiesDirty = false;
      _translationDirty = false;
      _collectionRulesDirty = false;
      _bindingsDirty = false;
    });
    _notifyDirtyChanged();
    return true;
  }

  void _notifyDirtyChanged() {
    final dirty = _dirty;
    _backInterceptor?.setCanPop(!dirty);
    widget.onDirtyChanged?.call(dirty);
  }

  Future<void> _refresh() async {
    if (_saving ||
        _fieldPrioritiesSaving ||
        _translationSaving ||
        _bindingsSaving ||
        ref.read(metadataSourcesProvider).isLoading ||
        ref.read(metadataFieldPrioritiesProvider).isLoading ||
        ref.read(movieTranslationSettingsProvider).isLoading ||
        ref.read(movieCollectionRulesProvider).isLoading ||
        ref.read(pluginBindingsProvider).isLoading) {
      return;
    }
    if (_dirty) {
      final confirmed = await showAppConfirmDialog(
        context,
        title: _l10n.configUnsavedChangesTitle,
        message: _l10n.configLeaveUnsavedMessage,
        confirmLabel: _l10n.configLeaveConfirm,
      );
      if (!mounted || !confirmed) return;
    }
    ref.invalidate(pluginBindingsProvider);
    await Future.wait(<Future<void>>[
      ref.read(metadataSourcesProvider.notifier).reload(),
      ref.read(metadataFieldPrioritiesProvider.notifier).reload(),
      ref.read(movieTranslationSettingsProvider.notifier).reload(),
      ref.read(movieCollectionRulesProvider.notifier).reload(),
      ref
          .read(pluginBindingsProvider.future)
          .then<void>((_) {}, onError: (_) {}),
    ]);
    if (!mounted) return;
    setState(() {
      _draftSources = null;
      _fieldPrioritiesDirty = false;
      _translationDirty = false;
      _collectionRulesDirty = false;
      _bindingsDirty = false;
      _refreshRevision++;
    });
    _notifyDirtyChanged();
  }

  void _move(List<MetadataSourceDto> current, int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= current.length) return;
    final next = List<MetadataSourceDto>.of(current);
    final item = next.removeAt(index);
    next.insert(target, item);
    setState(() => _draftSources = next);
    _notifyDirtyChanged();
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
      _notifyDirtyChanged();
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

  void _handleFieldPrioritiesDirtyChanged(bool dirty) {
    if (_fieldPrioritiesDirty == dirty) return;
    _fieldPrioritiesDirty = dirty;
    _notifyDirtyChanged();
  }

  void _handleTranslationDirtyChanged(bool dirty) {
    if (_translationDirty == dirty) return;
    _translationDirty = dirty;
    _notifyDirtyChanged();
  }

  void _handleCollectionRulesDirtyChanged(bool dirty) {
    if (_collectionRulesDirty == dirty) return;
    _collectionRulesDirty = dirty;
    _notifyDirtyChanged();
  }

  void _handleBindingsDirtyChanged(bool dirty) {
    if (_bindingsDirty == dirty) return;
    _bindingsDirty = dirty;
    _notifyDirtyChanged();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active && !widget.mobile) return const SizedBox.shrink();
    final asyncSources = ref.watch(metadataSourcesProvider);
    final content = _buildContent(context, asyncSources);
    return AppPageRefreshScope(
      onRefresh: _refresh,
      child: widget.mobile
          ? MobileConfigRefreshBody(onRefresh: _refresh, child: content)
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
      final message = apiErrorMessage(
        asyncSources.error!,
        fallback: _l10n.metadataSourcesLoadFailed,
        l10n: _l10n,
      );
      Future<void> retry() =>
          ref.read(metadataSourcesProvider.notifier).reload();
      return widget.mobile
          ? AppMobileSectionError(
              title: _l10n.metadataSourcesLoadFailed,
              message: message,
              onRetry: retry,
            )
          : AppSectionError(
              title: _l10n.metadataSourcesLoadFailed,
              message: message,
              onRetry: retry,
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
        SizedBox(height: widget.mobile ? spacing.md : spacing.lg),
        AppContentCard(
          title: _l10n.metadataSourcesOrderTitle,
          headerTrailing: _orderDirty
              ? AppPill(
                  label: _l10n.configUnsavedBadge,
                  tone: AppPillTone.warning,
                )
              : null,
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
                        subtitle: _MetadataSourceCapabilitiesRow(
                          source: sources[index],
                        ),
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
        SizedBox(height: spacing.lg),
        MetadataFieldPrioritiesSection(
          key: ValueKey<String>('field-priorities-$_refreshRevision'),
          sources: sources,
          mobile: widget.mobile,
          onDirtyChanged: _handleFieldPrioritiesDirtyChanged,
          onSavingChanged: (saving) => _fieldPrioritiesSaving = saving,
        ),
        _buildActorMovieSourcesCard(context, sources),
        SizedBox(height: spacing.lg),
        MovieTranslationSettingsSection(
          key: ValueKey<String>('movie-translation-$_refreshRevision'),
          mobile: widget.mobile,
          onDirtyChanged: _handleTranslationDirtyChanged,
          onSavingChanged: (saving) => _translationSaving = saving,
        ),
        SizedBox(height: spacing.lg),
        MovieCollectionRulesSection(
          key: ValueKey<String>('collection-rules-$_refreshRevision'),
          mobile: widget.mobile,
          onDirtyChanged: _handleCollectionRulesDirtyChanged,
        ),
        SizedBox(height: spacing.md),
        Text(_l10n.metadataSourcesPluginsHint, style: context.appText.caption),
        SizedBox(height: spacing.lg),
        PluginBindingsSection(
          key: ValueKey<String>('plugin-bindings-$_refreshRevision'),
          onDirtyChanged: _handleBindingsDirtyChanged,
          onSavingChanged: (saving) => _bindingsSaving = saving,
        ),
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
    this.subtitle,
    this.trailing,
  });

  final Widget leading;
  final String displayName;
  final Widget? subtitle;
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.bodyMid,
                ),
                if (subtitle != null) ...[
                  SizedBox(height: spacing.xs),
                  subtitle!,
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _MetadataSourceCapabilitiesRow extends StatelessWidget {
  const _MetadataSourceCapabilitiesRow({required this.source});

  final MetadataSourceDto source;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final scopeSummary = _formatNumberScope(source, l10n);
    final highlights = _highlightCapabilities(source, l10n);

    return Wrap(
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(scopeSummary, style: context.appText.captionMuted),
        for (final label in highlights)
          AppBadge(
            label: label,
            tone: AppBadgeTone.neutral,
            size: AppBadgeSize.compact,
          ),
      ],
    );
  }
}

String _formatNumberScope(MetadataSourceDto source, AppLocalizations l10n) {
  final parts = <String>[];
  final kinds = source.supportedNumberKinds;
  final prefixes = source.supportedPrefixes;
  final excluded = source.excludedPrefixes;

  if (prefixes.isNotEmpty) {
    parts.add(l10n.metadataSourceScopePrefixes(prefixes.join(' / ')));
  } else if (kinds != null && kinds.isNotEmpty) {
    final uniqueKinds = kinds.toSet();
    if (uniqueKinds.length >= 4 &&
        uniqueKinds.containsAll(const <String>[
          'standard',
          'fc2',
          'uncensored_numeric',
          'other',
        ])) {
      parts.add(l10n.metadataSourceScopeAll);
    } else {
      final labels = <String>[
        for (final kind in kinds) _numberKindLabel(kind, l10n),
      ];
      parts.add(l10n.metadataSourceScopeOnly(labels.join(' / ')));
    }
  } else {
    parts.add(l10n.metadataSourceScopeAll);
  }

  if (excluded.isNotEmpty) {
    parts.add(l10n.metadataSourceScopeExcluded(excluded.join(' / ')));
  }
  return parts.join(' · ');
}

String _numberKindLabel(String kind, AppLocalizations l10n) {
  return switch (kind) {
    'standard' => l10n.metadataSourceNumberKindStandard,
    'fc2' => l10n.metadataSourceNumberKindFc2,
    'uncensored_numeric' => l10n.metadataSourceNumberKindUncensoredNumeric,
    'other' => l10n.metadataSourceNumberKindOther,
    _ => kind,
  };
}

List<String> _highlightCapabilities(
  MetadataSourceDto source,
  AppLocalizations l10n,
) {
  final fields = source.providedFields.toSet();
  final highlights = <String>[
    if (fields.contains('summary')) l10n.metadataSourceFieldSummary,
    if (fields.contains('plot_images')) l10n.metadataSourceFieldPlotImages,
    if (fields.contains('actors')) l10n.metadataSourceFieldActors,
  ];
  if (highlights.isNotEmpty) {
    return highlights;
  }
  // 专职局部源（不含简介/剧照/演员）时补充其主要字段能力。
  return <String>[
    if (fields.contains('tags')) l10n.metadataSourceFieldTags,
    if (fields.contains('title')) l10n.metadataSourceFieldTitle,
    if (fields.contains('cover_image')) l10n.metadataSourceFieldCoverImage,
  ];
}
