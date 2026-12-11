import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_detail_provider.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/actors/widgets/actor_detail_header.dart';
import 'package:sakuramedia/features/actors/widgets/actor_merge_dialog.dart';
import 'package:sakuramedia/features/actors/widgets/actor_profile_editor.dart';
import 'package:sakuramedia/features/actors/widgets/actor_tag_filter_menu_button.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_filter_section.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/desktop_movie_filter_bar.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';

class ActorDetailContent extends ConsumerStatefulWidget {
  const ActorDetailContent({
    super.key,
    required this.actorId,
    required this.mobile,
    this.onMovieTap,
    this.onRefreshFailure,
  });

  final int actorId;
  final bool mobile;
  final void Function(BuildContext context, String movieNumber)? onMovieTap;
  final void Function(BuildContext context)? onRefreshFailure;

  @override
  ConsumerState<ActorDetailContent> createState() => _ActorDetailContentState();
}

class _ActorDetailContentState extends ConsumerState<ActorDetailContent> {
  List<MovieFilterYearOption> _movieYearOptions =
      const <MovieFilterYearOption>[];
  bool _hasLoadedMovieYears = false;
  bool _isMovieYearsLoading = false;
  String? _movieYearsErrorMessage;

  MovieSummaryScope get _scope =>
      MovieSummaryScope.actor(actorId: widget.actorId);

  void _applyTagSelection(TagSelectionState selection) {
    final notifier = ref.read(movieSummaryProvider(_scope).notifier);
    if (selection.hasSelection) {
      notifier.applyTagFilter(
        tagIds: selection.selectedTagIds,
        tagMatch: selection.matchMode,
      );
    } else {
      notifier.clearTagFilter();
    }
  }

  void _loadMovieYearsIfNeeded() {
    if (!_hasLoadedMovieYears && !_isMovieYearsLoading) {
      _loadMovieYears();
    }
  }

  Future<void> _loadMovieYears({bool force = false}) async {
    if (_isMovieYearsLoading || (_hasLoadedMovieYears && !force)) {
      return;
    }
    setState(() {
      _isMovieYearsLoading = true;
      _movieYearsErrorMessage = null;
    });

    try {
      final years = await ref
          .read(actorsApiProvider)
          .getActorMovieYears(actorId: widget.actorId);
      if (!mounted) return;
      setState(() {
        _movieYearOptions = years
            .map(
              (item) => MovieFilterYearOption(
                year: item.year,
                movieCount: item.movieCount,
              ),
            )
            .toList();
        _hasLoadedMovieYears = true;
        _isMovieYearsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isMovieYearsLoading = false;
        _movieYearsErrorMessage = AppLocalizations.of(
          context,
        ).actorMovieYearsLoadFailed;
      });
    }
  }

  Future<void> _openActorEditor(ActorDetailDto actor) async {
    final result = await showActorProfileEditor(
      context,
      actor: actor,
      api: ref.read(actorsApiProvider),
      moviesApi: ref.read(moviesApiProvider),
      fetchBytes: ref.read(apiClientProvider).getBytes,
    );
    if (!mounted || result == null) return;
    if (result.deleted) {
      ref.read(actorRemovalEventsProvider.notifier).reportRemoved(<int>[
        widget.actorId,
      ]);
      showToast(
        AppLocalizations.of(
          context,
        ).actorDeletedToast(actor.summary.displayName),
        tone: AppToastTone.success,
      );
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.pop();
      } else {
        await Navigator.of(context).maybePop();
      }
      return;
    }
    final updated = result.actor;
    if (updated == null) return;
    ref
        .read(actorDetailProvider(widget.actorId).notifier)
        .replaceActor(updated);
    ref
        .read(actorMutationEventsProvider.notifier)
        .reportUpdated(updated.summary);
  }

  Future<void> _openActorMerger(ActorDetailDto actor) async {
    final result = await showActorMergeDialog(
      context,
      actor: actor,
      api: ref.read(actorsApiProvider),
      recentViewsApi: ref.read(recentViewsApiProvider),
    );
    if (!mounted || result == null) return;
    ref
        .read(actorMutationEventsProvider.notifier)
        .reportUpdated(result.actor.summary);
    ref
        .read(actorRemovalEventsProvider.notifier)
        .reportRemoved(result.sourceActorIds);
    showToast(
      AppLocalizations.of(
        context,
      ).actorMergeCompleted(result.sourceActorIds.length),
      tone: AppToastTone.success,
    );
    if (result.actor.summary.id != widget.actorId) {
      GoRouter.maybeOf(context)?.pushReplacement(
        AppPaths.actorDetail(result.actor.summary.id, mobile: widget.mobile),
        extra: widget.mobile ? null : desktopActorsPath,
      );
      return;
    }
    ref
        .read(actorDetailProvider(widget.actorId).notifier)
        .replaceActor(result.actor);
    // 影片归属发生变化：重拉作品列表与懒加载的年份筛选。
    ref.invalidate(movieSummaryProvider(_scope));
    ref.invalidate(
      tagSelectionProvider(TagSelectionScope.actor(actorId: widget.actorId)),
    );
    setState(() {
      _hasLoadedMovieYears = false;
      _movieYearOptions = const <MovieFilterYearOption>[];
      _movieYearsErrorMessage = null;
    });
  }

  Widget _buildMediaTagSection(
    MovieFilterState filterState,
    ValueChanged<MovieFilterState> onApply,
  ) {
    return MediaTagFilterSection(
      mediaTagIds: filterState.mediaTagIds,
      mediaTagMatch: filterState.mediaTagMatch,
      onChanged: (ids, matchMode) => onApply(
        filterState.copyWith(mediaTagIds: ids, mediaTagMatch: matchMode),
      ),
    );
  }

  Widget _buildFilterHeader(
    BuildContext context,
    MovieSummaryListHeaderArgs args,
  ) {
    final l10n = AppLocalizations.of(context);
    final filterState = args.filterState;
    final totalLabel = l10n.actorMovieCountLabel(args.total);
    final showTotal = ref.read(movieSummaryProvider(_scope)).hasValue;
    if (widget.mobile) {
      return AppMobileListHeader(
        leading: showTotal ? AppMobileHeaderText(countLabel: totalLabel) : null,
        actions: <Widget>[
          AppGlassFilterIconButton(
            summary: filterState.triggerLabel(l10n),
            isActive: filterState.hasActiveFilters,
            onPressed: () => _openFilterDrawer(filterState, args.onApply),
          ),
          ActorTagFilterMenuButton(actorId: widget.actorId),
          MovieSortMenuButton(
            filterState: filterState,
            onChanged: args.onApply,
            useDrawer: true,
          ),
        ],
        filterUpdate: args.filterUpdate,
        hasPreviousFilterItems: args.total > 0,
        onRetryFilter: args.onRetryFilter,
      );
    }
    final tagScope = TagSelectionScope.actor(actorId: widget.actorId);
    void resetAll() {
      args.onApply(filterState.resetFilters());
      ref.read(tagSelectionProvider(tagScope).notifier).clear();
    }

    return AppGlassListHeader(
      leading: DesktopMovieFilterBar(
        filterState: filterState,
        onChanged: args.onApply,
        onResetAll: resetAll,
        tagSelectionScope: tagScope,
        tagSelectorConfig: const TagSelectorConfig(
          showSearch: false,
          showCloudHeader: false,
        ),
        showActorAgeSection: false,
        showMediaTagSection: true,
        yearConfig: (
          options: _movieYearOptions,
          hasLoaded: _hasLoadedMovieYears,
          isLoading: _isMovieYearsLoading,
          errorMessage: _movieYearsErrorMessage,
          onRetry: () => _loadMovieYears(force: true),
          onOpened: _loadMovieYearsIfNeeded,
        ),
      ),
      trailingMeta: showTotal
          ? AppGlassHeaderMetaText(label: totalLabel)
          : null,
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          MovieSortMenuButton(
            filterState: filterState,
            onChanged: args.onApply,
            glassGrouped: true,
          ),
          if (args.onEnterSelection != null)
            AppGlassHeaderButton(
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              onTap: args.onEnterSelection!,
            ),
        ],
      ),
      secondaryBar: DesktopMovieFilterBar.buildSecondaryBar(
        context,
        ref,
        filterState: filterState,
        onChanged: args.onApply,
        onResetAll: resetAll,
        showActorAgeSection: false,
        showMediaTagSection: true,
      ),
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }

  Future<void> _openFilterDrawer(
    MovieFilterState current,
    ValueChanged<MovieFilterState> onApply,
  ) async {
    // 抽屉打开瞬间需要年份快照，首次点击先取回年份。
    if (!_hasLoadedMovieYears) {
      await _loadMovieYears();
    }
    if (!mounted) return;
    await showMobileMovieFilterDrawer(
      context,
      current: current,
      onChanged: onApply,
      showActorAgeSection: false,
      mediaTagSectionBuilder: (_, local, onApply) =>
          _buildMediaTagSection(local, onApply),
      yearOptions: _movieYearOptions,
      yearOptionsErrorMessage: _movieYearsErrorMessage,
      onYearOptionsRetry: () => _loadMovieYears(force: true),
    );
  }

  Future<void> _handleRefresh() async {
    try {
      await Future.wait<void>([
        ref.read(actorDetailProvider(widget.actorId).notifier).refresh(),
        ref.read(movieSummaryProvider(_scope).notifier).refresh(),
        if (_hasLoadedMovieYears) _loadMovieYears(force: true),
      ]);
      ref.read(actorDetailProvider(widget.actorId).notifier).reportView();
    } catch (_) {
      if (!mounted) return;
      final onRefreshFailure = widget.onRefreshFailure;
      if (onRefreshFailure != null) {
        onRefreshFailure(context);
      } else {
        showToast(
          AppLocalizations.of(context).actorRefreshFailed,
          tone: AppToastTone.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final actorAsync = ref.watch(actorDetailProvider(widget.actorId));
    final actorState = actorAsync.value;
    final isSubscriptionUpdating = ref.watch(
      actorSubscriptionToggleProvider.select(
        (ids) => ids.contains(widget.actorId),
      ),
    );
    // 保持作品列表与女优详情并行首拉；loading/error 外壳仍由本页先接管。
    ref.watch(movieSummaryProvider(_scope).select((state) => state.hasValue));
    ref.listen(
      tagSelectionProvider(TagSelectionScope.actor(actorId: widget.actorId)),
      (previous, next) {
        if (previous == null) return;
        if (listEquals(previous.selectedTagIds, next.selectedTagIds) &&
            previous.matchMode == next.matchMode) {
          return;
        }
        _applyTagSelection(next);
      },
    );
    final mobile = widget.mobile;
    final l10n = AppLocalizations.of(context);
    final sectionSpacing = mobile
        ? context.appSpacing.md
        : context.appSpacing.lg;
    final Widget content;
    if (actorAsync.isLoading && actorState?.actor == null) {
      content = ActorDetailLoadingBody(mobile: mobile);
    } else if (actorState?.errorMessage != null || actorState?.actor == null) {
      content = AppErrorState(
        title: l10n.baseActionFailed,
        message: actorState?.errorMessage ?? l10n.actorDetailLoadFailed,
        onRetry: () =>
            ref.read(actorDetailProvider(widget.actorId).notifier).reload(),
      );
    } else {
      final actor = actorState!.actor!;
      final isActorSubscribed = actor.summary.isSubscribed;
      content = MovieSummaryListContent(
        scope: _scope,
        mobile: mobile,
        showActorNames: false,
        surfaceColor: mobile
            ? context.appColors.surfaceCard
            : context.appColors.surfacePage,
        emptyMessage: l10n.actorMoviesEmpty,
        registerPageRefresh: false,
        onRefresh: _handleRefresh,
        header: MovieSummaryListHeader(
          builder: _buildFilterHeader,
          leading: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ActorDetailHeader(
                mobile: mobile,
                actor: actor,
                isSubscribed: isActorSubscribed,
                isSubscriptionUpdating: isSubscriptionUpdating,
                onSubscriptionTap: isSubscriptionUpdating
                    ? null
                    : () => toggleActorSubscriptionWithFeedback(
                        context,
                        ref,
                        actorId: widget.actorId,
                        isSubscribed: isActorSubscribed,
                      ),
                onEditTap: () => _openActorEditor(actor),
                onMergeTap: () => _openActorMerger(actor),
              ),
              SizedBox(height: sectionSpacing),
            ],
          ),
          pinned: true,
          showLeadingInSelection: true,
        ),
        onMovieTap:
            widget.onMovieTap ??
            (context, movieNumber) => context.push(
              AppPaths.movieDetail(movieNumber, mobile: mobile),
              extra: mobile ? null : AppPaths.actorDetail(widget.actorId),
            ),
      );
    }
    return AppPageRefreshScope(onRefresh: _handleRefresh, child: content);
  }
}
