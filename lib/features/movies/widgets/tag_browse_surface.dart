import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/discovery/presentation/providers/taste_profile_provider.dart';
import 'package:sakuramedia/features/movies/data/tags_api.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/listing/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/forms/app_glass_search_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

export 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart'
    show tagListItemPlaceholders;

/// 标签页的浏览态：页面中心是一块可搜索、可多选的标签墙。
///
/// 选择先写进 [TagSelectionState] 作为草稿，点「查看影片」才由页面切入结果态；
/// 这样第一次点标签不会立刻离开当前上下文，多选和匹配模式也能在同一屏完成。
class TagBrowseSurface extends ConsumerStatefulWidget {
  const TagBrowseSurface({
    super.key,
    required this.scope,
    required this.mobile,
    required this.onConfirm,
    this.onCancel,
  });

  final TagSelectionScope scope;
  final bool mobile;
  final VoidCallback onConfirm;

  /// 从结果页进入浏览态时提供「取消」，用于恢复进入前的选择。
  final VoidCallback? onCancel;

  @override
  ConsumerState<TagBrowseSurface> createState() => _TagBrowseSurfaceState();
}

class _TagBrowseSurfaceState extends ConsumerState<TagBrowseSurface> {
  static const int _desktopPopularCount = 54;
  static const int _mobilePopularCount = 36;
  static const int _searchResultLimit = 120;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  bool get _isSearching => _query.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final selection = ref.watch(tagSelectionProvider(widget.scope));
    final notifier = ref.read(tagSelectionProvider(widget.scope).notifier);
    final spacing = context.appSpacing;

    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            key: const Key('tags-browse-scroll'),
            padding: EdgeInsets.only(
              top: widget.mobile ? spacing.lg : spacing.xxl,
              bottom: spacing.xxl,
              left: widget.mobile ? 0 : spacing.xl,
              right: widget.mobile ? 0 : spacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildHero(context, selection),
                    if (selection.hasSelection) ...<Widget>[
                      SizedBox(height: spacing.lg),
                      _buildSelectedStrip(context, selection, notifier),
                    ],
                    SizedBox(height: spacing.xl),
                    _buildBody(context, selection, notifier),
                  ],
                ),
              ),
            ),
          ),
        ),
        _buildActionBar(context, selection, notifier),
      ],
    );
  }

  Widget _buildHero(BuildContext context, TagSelectionState selection) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Column(
      children: <Widget>[
        Text(
          l10n.tagBrowseTitle,
          textAlign: TextAlign.center,
          style: context.appText.headline,
        ),
        SizedBox(height: spacing.sm),
        Text(
          l10n.tagBrowseSubtitle,
          textAlign: TextAlign.center,
          style: context.appText.caption,
        ),
        SizedBox(height: spacing.xl),
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.mobile ? double.infinity : 360,
            ),
            child: widget.mobile
                ? AppGlassSearchField(
                    fieldKey: const Key('tags-browse-search'),
                    controller: _searchController,
                    hintText: l10n.tagSearchHint,
                    clearKey: const Key('tags-browse-search-clear'),
                    onChanged: (value) => setState(() => _query = value),
                  )
                : AppTextField(
                    fieldKey: const Key('tags-browse-search'),
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    enabled: selection.hasLoadedOnce,
                    hintText: l10n.tagSearchHint,
                    prefix: Icon(
                      Icons.search_rounded,
                      size: context.appComponentTokens.iconSizeSm,
                      color: context.appTextPalette.secondary,
                    ),
                    suffix: _query.isEmpty
                        ? null
                        : AppIconButton(
                            key: const Key('tags-browse-search-clear'),
                            icon: Icon(
                              Icons.close_rounded,
                              size: context.appComponentTokens.iconSizeSm,
                            ),
                            tooltip: l10n.baseClearSearch,
                            size: AppIconButtonSize.mini,
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                              _searchFocusNode.requestFocus();
                            },
                          ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: spacing.lg,
                      vertical: spacing.md,
                    ),
                    borderRadius: context.appRadius.mdBorder,
                    onChanged: (value) => setState(() => _query = value),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    TagSelectionState selection,
    TagSelection notifier,
  ) {
    final l10n = AppLocalizations.of(context);
    if (selection.isLoading && !selection.hasLoadedOnce) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildSectionHeader(context, label: l10n.tagPopular),
          SizedBox(height: context.appSpacing.md),
          AppSkeletonizer(
            key: const Key('tags-browse-skeleton'),
            enabled: true,
            child: _buildCloudWrap(
              context,
              tags: tagListItemPlaceholders(count: 24),
              personalized: false,
              selection: null,
              onToggle: (_) {},
            ),
          ),
        ],
      );
    }
    if (selection.errorMessage != null && !selection.hasLoadedOnce) {
      return AppErrorState(
        title: l10n.tagRefreshFailed,
        message: selection.errorMessage!,
        variant: AppStatePanelVariant.section,
        retryKey: const Key('tags-browse-error-retry'),
        onRetry: () => unawaited(notifier.retry()),
      );
    }
    if (selection.allTags.isEmpty) {
      return AppEmptyState(message: l10n.tagEmpty);
    }
    if (_isSearching) {
      return _buildSearchResults(context, selection, notifier);
    }

    final tasteTags = _tasteTags();
    final popularTags = _popularTags(selection.allTags, tasteTags);
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (tasteTags.isNotEmpty) ...<Widget>[
          _buildSectionHeader(
            context,
            icon: Icons.auto_awesome_rounded,
            label: l10n.tagForYou,
            trailing: l10n.tagForYouSubtitle,
          ),
          SizedBox(height: spacing.md),
          _buildCloudWrap(
            context,
            tags: tasteTags,
            personalized: true,
            selection: selection,
            onToggle: notifier.toggle,
          ),
          SizedBox(height: spacing.xxl),
        ],
        _buildSectionHeader(
          context,
          label: l10n.tagPopular,
          trailing: l10n.tagCountLabel(popularTags.length),
        ),
        SizedBox(height: spacing.md),
        _buildCloudWrap(
          context,
          tags: popularTags,
          personalized: false,
          selection: selection,
          onToggle: notifier.toggle,
        ),
        if (popularTags.length + tasteTags.length <
            selection.allTags.length) ...<Widget>[
          SizedBox(height: spacing.xl),
          Text(
            l10n.tagSearchFindsAll(selection.allTags.length),
            textAlign: TextAlign.center,
            style: context.appText.micro,
          ),
        ],
      ],
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    TagSelectionState selection,
    TagSelection notifier,
  ) {
    final keyword = _query.trim().toLowerCase();
    final results = selection.allTags
        .where((tag) => tag.name.toLowerCase().contains(keyword))
        .toList(growable: false);
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildSectionHeader(
          context,
          label: l10n.tagSearchResults,
          trailing: l10n.tagCountLabel(results.length),
        ),
        SizedBox(height: spacing.md),
        if (results.isEmpty)
          AppEmptyState(message: l10n.tagNoMatch)
        else
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: <Widget>[
              for (final tag in results.take(_searchResultLimit))
                AppTextButton(
                  key: Key('tags-search-option-${tag.tagId}'),
                  label: '${tag.name} · ${formatAppCount(tag.movieCount)}',
                  size: AppTextButtonSize.xSmall,
                  isSelected: selection.isSelected(tag.tagId),
                  onPressed: () => notifier.toggle(tag.tagId),
                ),
            ],
          ),
        if (results.length > _searchResultLimit) ...<Widget>[
          SizedBox(height: spacing.md),
          Text(
            l10n.tagResultLimitHint(_searchResultLimit),
            textAlign: TextAlign.center,
            style: context.appText.micro,
          ),
        ],
      ],
    );
  }

  Widget _buildSelectedStrip(
    BuildContext context,
    TagSelectionState selection,
    TagSelection notifier,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(l10n.tagSelected, style: context.appText.caption),
        for (final tag in selection.selectedTags)
          AppTextButton(
            key: Key('tags-browse-selected-${tag.tagId}'),
            label: tag.name,
            size: AppTextButtonSize.xSmall,
            isSelected: true,
            trailingIcon: const Icon(Icons.close_rounded),
            onPressed: () => notifier.remove(tag.tagId),
          ),
        AppIconButton(
          key: const Key('tags-browse-clear'),
          tooltip: l10n.tagClear,
          semanticLabel: l10n.tagClear,
          size: AppIconButtonSize.compact,
          icon: const Icon(Icons.filter_alt_off_rounded),
          onPressed: notifier.clear,
        ),
      ],
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String label,
    String? trailing,
    IconData? icon,
  }) {
    return Row(
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(
            icon,
            size: context.appComponentTokens.iconSize2xs,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: context.appSpacing.xs),
        ],
        Text(label, style: context.appText.captionMid),
        const Spacer(),
        if (trailing != null) Text(trailing, style: context.appText.micro),
      ],
    );
  }

  Widget _buildCloudWrap(
    BuildContext context, {
    required List<TagListItemDto> tags,
    required bool personalized,
    required TagSelectionState? selection,
    required ValueChanged<int> onToggle,
  }) {
    final spacing = context.appSpacing;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: widget.mobile ? spacing.lg : spacing.xl,
      runSpacing: widget.mobile ? spacing.sm : spacing.md,
      children: <Widget>[
        for (var index = 0; index < tags.length; index++)
          _TagCloudItem(
            key: Key(
              personalized
                  ? 'taste-cloud-tag-${tags[index].tagId}'
                  : 'tags-cloud-tag-${tags[index].tagId}',
            ),
            tag: tags[index],
            tier: _tierFor(index, tags[index], personalized: personalized),
            personalized: personalized,
            selected: selection?.isSelected(tags[index].tagId) ?? false,
            mobile: widget.mobile,
            onTap: () => onToggle(tags[index].tagId),
          ),
      ],
    );
  }

  Widget _buildActionBar(
    BuildContext context,
    TagSelectionState selection,
    TagSelection notifier,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final countText = Text(
      l10n.tagSelectedCount(selection.selectedCount),
      style: context.appText.caption,
    );
    final matchToggle = selection.selectedCount > 1
        ? _MatchModeToggle(
            selection: selection,
            notifier: notifier,
            mobile: widget.mobile,
          )
        : null;

    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      alignment: Alignment.bottomCenter,
      child: !selection.hasSelection
          ? const SizedBox(width: double.infinity)
          : widget.mobile
          ? AppSurface(
              key: const Key('tags-browse-action-bar'),
              borderRadius: context.appRadius.lgBorder,
              role: AppSurfaceRole.bar,
              padding: EdgeInsets.fromLTRB(
                spacing.lg,
                spacing.sm,
                spacing.lg,
                spacing.md,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        countText,
                        const Spacer(),
                        ?matchToggle,
                        if (widget.onCancel != null) ...<Widget>[
                          SizedBox(width: spacing.sm),
                          AppGlassIconButton(
                            key: const Key('tags-browse-cancel'),
                            tooltip: l10n.commonCancel,
                            icon: Icons.close_rounded,
                            onPressed: widget.onCancel,
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: spacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        key: const Key('tags-browse-confirm'),
                        label: l10n.tagViewMovies,
                        variant: AppButtonVariant.primary,
                        size: AppButtonSize.large,
                        borderRadius: context.appRadius.pillBorder,
                        onPressed: widget.onConfirm,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : DecoratedBox(
              key: const Key('tags-browse-action-bar'),
              decoration: BoxDecoration(
                color: context.appColors.surfaceElevated,
                border: Border(
                  top: BorderSide(color: context.appColors.divider),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.xl,
                  vertical: spacing.md,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        countText,
                        if (matchToggle != null) ...<Widget>[
                          SizedBox(width: spacing.md),
                          matchToggle,
                        ],
                        SizedBox(width: spacing.lg),
                        AppButton(
                          key: const Key('tags-browse-confirm'),
                          label: l10n.tagViewMovies,
                          variant: AppButtonVariant.primary,
                          borderRadius: context.appRadius.pillBorder,
                          trailingIcon: const Icon(Icons.arrow_forward_rounded),
                          onPressed: widget.onConfirm,
                        ),
                        if (widget.onCancel != null) ...<Widget>[
                          SizedBox(width: spacing.sm),
                          AppTextButton(
                            key: const Key('tags-browse-cancel'),
                            label: l10n.commonCancel,
                            size: AppTextButtonSize.xSmall,
                            onPressed: widget.onCancel,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  List<TagListItemDto> _tasteTags() {
    final profile = ref.watch(tasteProfileProvider).value;
    if (profile == null ||
        profile.sampleMovieCount < 2 ||
        profile.tags.isEmpty) {
      return const <TagListItemDto>[];
    }
    return profile.tags
        .take(6)
        .map(
          (tag) => TagListItemDto(
            tagId: tag.tagId,
            name: tag.name,
            movieCount: tag.matchedMovieCount,
          ),
        )
        .toList(growable: false);
  }

  List<TagListItemDto> _popularTags(
    List<TagListItemDto> allTags,
    List<TagListItemDto> tasteTags,
  ) {
    final tasteIds = tasteTags.map((tag) => tag.tagId).toSet();
    final sorted = List<TagListItemDto>.of(allTags)
      ..sort((a, b) => b.movieCount.compareTo(a.movieCount));
    return sorted
        .where((tag) => !tasteIds.contains(tag.tagId))
        .take(widget.mobile ? _mobilePopularCount : _desktopPopularCount)
        .toList(growable: false);
  }

  int _tierFor(int index, TagListItemDto tag, {required bool personalized}) {
    if (personalized) return tag.name.length > 8 ? 2 : 1;
    if (index < 6 && tag.name.length <= 8) return 0;
    if (widget.mobile) return index < 18 ? 1 : 2;
    if (index < 16) return 1;
    return index < 32 ? 2 : 3;
  }
}

/// 标签页结果态的选择摘要：已选标签、匹配模式和「修改标签」入口。
///
/// 选择本身在浏览态完成；这里只展示已应用的选择，并把修改动作交回页面。
class TagSelectionSummary extends ConsumerWidget {
  const TagSelectionSummary({
    super.key,
    required this.scope,
    required this.mobile,
    required this.onEdit,
    required this.onRemoveTag,
    required this.onClear,
  });

  final TagSelectionScope scope;
  final bool mobile;
  final VoidCallback onEdit;
  final ValueChanged<int> onRemoveTag;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = ref.watch(tagSelectionProvider(scope));
    final notifier = ref.read(tagSelectionProvider(scope).notifier);
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final editButton = AppTextButton(
      key: const Key('tags-edit-selection'),
      label: selection.hasSelection
          ? l10n.tagSummarySelected(selection.selectedCount)
          : l10n.tagSummarySelect,
      trailingIcon: const Icon(Icons.tune_rounded),
      size: AppTextButtonSize.small,
      isSelected: selection.hasSelection,
      onPressed: onEdit,
    );
    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (final tag in selection.selectedTags)
            AppTextButton(
              key: Key('tags-summary-${tag.tagId}'),
              label: tag.name,
              trailingIcon: const Icon(Icons.close),
              size: AppTextButtonSize.xSmall,
              onPressed: () => onRemoveTag(tag.tagId),
            ),
          AppTextButton(
            key: const Key('tags-summary-clear'),
            label: l10n.tagClear,
            size: AppTextButtonSize.xSmall,
            onPressed: onClear,
          ),
        ],
      ),
    );
    final matchToggle = AppTextButton(
      key: const Key('tags-summary-match'),
      label: l10n.tagSummaryMatchMode(selection.matchMode.labelWith(l10n)),
      size: AppTextButtonSize.xSmall,
      onPressed: () => notifier.setMatchMode(
        selection.matchMode == TagMatchMode.or
            ? TagMatchMode.and
            : TagMatchMode.or,
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm),
      child: mobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[editButton, const Spacer(), matchToggle],
                ),
                if (selection.hasSelection) ...<Widget>[
                  SizedBox(height: spacing.sm),
                  chips,
                ],
              ],
            )
          : Row(
              children: <Widget>[
                editButton,
                if (selection.hasSelection) ...<Widget>[
                  SizedBox(width: spacing.sm),
                  Expanded(child: chips),
                  matchToggle,
                ],
              ],
            ),
    );
  }
}

class _TagCloudItem extends StatelessWidget {
  const _TagCloudItem({
    super.key,
    required this.tag,
    required this.tier,
    required this.personalized,
    required this.selected,
    required this.mobile,
    required this.onTap,
  });

  final TagListItemDto tag;
  final int tier;
  final bool personalized;
  final bool selected;
  final bool mobile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tone = selected || personalized
        ? AppTextTone.accent
        : tier <= 1
        ? AppTextTone.primary
        : AppTextTone.secondary;
    return AppInteractiveSurface(
      onTap: onTap,
      semanticLabel: AppLocalizations.of(context).tagSemanticLabel(tag.name),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: mobile ? spacing.sm : spacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: context.appRadius.pillBorder,
        ),
        child: Text(
          tag.name,
          textAlign: TextAlign.center,
          style: _styleFor(context.appText).copyWith(
            color: context.appTextPalette.colorFor(tone),
            height: 1.15,
          ),
        ),
      ),
    );
  }

  TextStyle _styleFor(AppText text) => switch ((mobile, tier)) {
    (true, 0) => text.title,
    (true, 1) => text.subtitleMid,
    (true, _) => text.body,
    (false, 0) => text.headline,
    (false, 1) => text.title,
    (false, 2) => text.subtitle,
    (false, _) => text.body,
  };
}

class _MatchModeToggle extends StatelessWidget {
  const _MatchModeToggle({
    required this.selection,
    required this.notifier,
    required this.mobile,
  });

  final TagSelectionState selection;
  final TagSelection notifier;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!mobile) ...<Widget>[
          Text(l10n.tagMatch, style: context.appText.micro),
          SizedBox(width: spacing.xs),
        ],
        for (var i = 0; i < TagMatchMode.values.length; i++) ...<Widget>[
          if (i > 0) SizedBox(width: spacing.xs),
          AppTextButton(
            key: Key('tags-browse-match-${TagMatchMode.values[i].name}'),
            label: TagMatchMode.values[i].labelWith(l10n),
            size: AppTextButtonSize.xSmall,
            isSelected: selection.matchMode == TagMatchMode.values[i],
            onPressed: () => notifier.setMatchMode(TagMatchMode.values[i]),
          ),
        ],
      ],
    );
  }
}
