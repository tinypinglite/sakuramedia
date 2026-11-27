import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/widgets/tag_browse_surface.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 标签页：标签浏览态 + 所选标签下的影片列表。
///
/// [mobile] 是两端唯一的平台差异入口；桌面和移动入口只负责固定该值。
class TagsPage extends ConsumerStatefulWidget {
  const TagsPage({super.key, required this.mobile, this.initialTagId});

  final bool mobile;

  /// 从影片详情页跳入时携带的预选标签；为空表示一级导航入口。
  final int? initialTagId;

  @override
  ConsumerState<TagsPage> createState() => _TagsPageState();
}

class _TagsPageState extends ConsumerState<TagsPage> {
  late final TagSelectionScope _selectionScope = widget.initialTagId == null
      ? widget.mobile
            ? const TagSelectionScope.mobileRoot()
            : const TagSelectionScope.desktopRoot()
      : widget.mobile
      ? TagSelectionScope.mobileDetail(initialTagId: widget.initialTagId!)
      : TagSelectionScope.desktopDetail(initialTagId: widget.initialTagId!);
  late final MovieSummaryScope _movieScope = MovieSummaryScope.tags(
    instanceKey: _selectionScope.instanceKey,
    initialTagIds: _selectionScope.initialSelectedTagIds,
    initialTagMatch: _selectionScope.initialMatchMode,
  );
  late bool _browseMode;
  List<int>? _snapshotTagIds;
  TagMatchMode? _snapshotMatchMode;

  @override
  void initState() {
    super.initState();
    _browseMode =
        widget.initialTagId == null &&
        !ref.read(tagSelectionProvider(_selectionScope)).hasSelection;
    if (!_browseMode) {
      _scheduleTagFilterApply();
    }
  }

  /// 把标签选择值显式同步到标签影片 provider。
  ///
  /// `MovieSummaryProvider` 初次无标签时不会请求；选中标签切入结果态或在结果态
  /// 修改标签/匹配模式后才应用 tag filter。带预选标签的入口已由
  /// `MovieSummaryScope.tags` 把条件带进首拉，首次同步因值相等而短路。
  void _scheduleTagFilterApply() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _browseMode) {
        return;
      }
      final selection = ref.read(tagSelectionProvider(_selectionScope));
      if (!selection.hasSelection) {
        return;
      }
      unawaited(
        ref
            .read(movieSummaryProvider(_movieScope).notifier)
            .applyTagFilter(
              tagIds: selection.selectedTagIds,
              tagMatch: selection.matchMode,
            ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<TagSelectionState>(tagSelectionProvider(_selectionScope), (
      previous,
      next,
    ) {
      if (_browseMode || !next.hasSelection) {
        return;
      }
      if (previous == null ||
          !listEquals(previous.selectedTagIds, next.selectedTagIds) ||
          previous.matchMode != next.matchMode) {
        _scheduleTagFilterApply();
      }
    });

    final selection = ref.watch(tagSelectionProvider(_selectionScope));
    if (_browseMode || !selection.hasSelection) {
      return TagBrowseSurface(
        key: const Key('tags-page'),
        scope: _selectionScope,
        mobile: widget.mobile,
        onConfirm: _confirmBrowse,
        onCancel: _snapshotTagIds == null ? null : _cancelBrowse,
      );
    }

    return MovieSummaryListContent(
      key: const Key('tags-page'),
      scope: _movieScope,
      mobile: widget.mobile,
      scrollStorageKey: PageStorageKey<String>(
        '${_selectionScope.instanceKey}:movies',
      ),
      emptyMessage: AppLocalizations.of(context).tagEmptyMovieList,
      header: MovieSummaryListHeader(
        builder: widget.mobile ? _buildMobileHeader : _buildDesktopHeader,
        leading: TagSelectionSummary(
          scope: _selectionScope,
          mobile: widget.mobile,
          onEdit: _enterBrowseFromResults,
          onRemoveTag: _removeTag,
          onClear: _clearTags,
        ),
        pinned: widget.mobile,
      ),
      onMovieTap: _openMovieDetail,
    );
  }

  Widget _buildDesktopHeader(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
  ) {
    final l10n = AppLocalizations.of(context);
    final filter = args.filterState;
    return AppGlassListHeader(
      leading: AppGlassFilterPopover(
        scrollable: true,
        isDefault: !filter.hasActiveFilters,
        onReset: () => args.onApply(filter.resetFilters()),
        label: filter.triggerLabel(l10n),
        info: <Widget>[
          AppGlassHeaderText(label: l10n.moviePageMovieCount(args.total)),
        ],
        panelBuilder: (context) => MovieFilterSectionGroup(
          filterState: filter,
          onChanged: args.onApply,
        ),
      ),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          MovieSortMenuButton(
            filterState: filter,
            glassGrouped: true,
            onChanged: args.onApply,
          ),
          if (args.onEnterSelection != null)
            AppGlassHeaderButton(
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: args.onEnterSelection!,
            ),
        ],
      ),
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }

  Widget _buildMobileHeader(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
  ) {
    final l10n = AppLocalizations.of(context);
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: const Key('mobile-tags-page-total'),
        countLabel: l10n.tagMovieCountLabel(args.total),
      ),
      actions: <Widget>[
        AppGlassFilterIconButton(
          key: const Key('mobile-tags-filter-button'),
          summary: args.filterState.triggerLabel(l10n),
          isActive: args.filterState.hasActiveFilters,
          onPressed: () => showMobileMovieFilterDrawer(
            context,
            current: args.filterState,
            onChanged: args.onApply,
          ),
        ),
        MovieSortMenuButton(
          triggerKey: const Key('mobile-tags-sort-trigger'),
          drawerKey: const Key('mobile-tags-sort-drawer'),
          filterState: args.filterState,
          onChanged: args.onApply,
          useDrawer: true,
          iconOnly: true,
        ),
      ],
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }

  void _openMovieDetail(BuildContext context, String movieNumber) {
    context.push(
      AppPaths.movieDetail(movieNumber, mobile: widget.mobile),
      extra: widget.mobile ? null : desktopTagsPath,
    );
  }

  void _confirmBrowse() {
    if (!ref.read(tagSelectionProvider(_selectionScope)).hasSelection) {
      return;
    }
    _setBrowseMode(false);
    _scheduleTagFilterApply();
  }

  void _enterBrowseFromResults() {
    final selection = ref.read(tagSelectionProvider(_selectionScope));
    setState(() {
      _snapshotTagIds = List<int>.of(selection.selectedTagIds);
      _snapshotMatchMode = selection.matchMode;
      _browseMode = true;
    });
  }

  void _cancelBrowse() {
    final tagIds = _snapshotTagIds;
    final matchMode = _snapshotMatchMode;
    if (tagIds != null && matchMode != null) {
      ref
          .read(tagSelectionProvider(_selectionScope).notifier)
          .replaceSelection(tagIds, matchMode: matchMode);
    }
    _setBrowseMode(false);
    _scheduleTagFilterApply();
  }

  void _removeTag(int tagId) {
    final notifier = ref.read(tagSelectionProvider(_selectionScope).notifier);
    notifier.remove(tagId);
    if (!ref.read(tagSelectionProvider(_selectionScope)).hasSelection) {
      _setBrowseMode(true);
    }
  }

  void _clearTags() {
    ref.read(tagSelectionProvider(_selectionScope).notifier).clear();
    _setBrowseMode(true);
  }

  void _setBrowseMode(bool enabled) {
    setState(() {
      _browseMode = enabled;
      _snapshotTagIds = null;
      _snapshotMatchMode = null;
    });
  }
}
