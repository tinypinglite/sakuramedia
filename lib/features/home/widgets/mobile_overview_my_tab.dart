import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/movies/widgets/recent_views_widgets.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_mutation_events_provider.dart';
import 'package:sakuramedia/features/playlists/providers/playlists_overview_provider.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_banner_card.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_dialogs.dart';
import 'package:sakuramedia/features/playlists/widgets/smart_playlist_editor.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/catalog_search_field.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:skeletonizer/skeletonizer.dart';

class MobileOverviewMyTab extends ConsumerStatefulWidget {
  const MobileOverviewMyTab({super.key});

  @override
  ConsumerState<MobileOverviewMyTab> createState() =>
      _MobileOverviewMyTabState();
}

class _MobileOverviewMyTabState extends ConsumerState<MobileOverviewMyTab> {
  static const MovieSummaryScope _latestScope = MovieSummaryScope.latest(
    pageSize: 12,
  );
  static const int _previewCount = 12;
  static const MovieSummaryScope _recentlySubscribedScope =
      MovieSummaryScope.recentlySubscribed();
  static const _continueWatchingFilter = MovieFilterState(
    watchStatus: MovieWatchStatusFilter.watching,
  );

  late final TextEditingController _searchController;
  late final PlaylistsOverviewScope _playlistsScope;
  bool _refreshFailed = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _playlistsScope = PlaylistsOverviewScope(
      orderScopeKey: ref.read(sessionStoreProvider).baseUrl,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  MovieSummaryScope? _resolveContinueScope(List<PlaylistDto>? playlists) {
    final continuePlaylist = playlists
        ?.where((playlist) => playlist.kind == PlaylistKind.recentlyPlayed)
        .firstOrNull;
    return continuePlaylist == null
        ? null
        : MovieSummaryScope.playlist(
            playlistId: continuePlaylist.id,
            pageSize: _previewCount,
            initialMovieFilter: _continueWatchingFilter,
          );
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final latestAsync = ref.watch(movieSummaryProvider(_latestScope));
    final recentlySubscribedAsync = ref.watch(
      movieSummaryProvider(_recentlySubscribedScope),
    );
    final playlists = ref
        .watch(playlistsOverviewProvider(_playlistsScope))
        .value
        ?.playlists;
    final continueScope = _resolveContinueScope(playlists);
    final continueAsync = continueScope == null
        ? null
        : ref.watch(movieSummaryProvider(continueScope));
    final imageSearchEnabled = ref.watch(imageSearchEnabledProvider);

    return AppAdaptiveRefreshScrollView(
      onRefresh: _handleRefresh,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: spacing.sm),
              CatalogSearchField(
                controller: _searchController,
                hintText: l10n.overviewSearchHint,
                onSearchTap: _submitSearch,
                onSubmitted: (_) => _submitSearch(),
                extraActions: imageSearchEnabled
                    ? <Widget>[
                        AppIconButton(
                          tooltip: l10n.widgetSearchTextImageTooltip,
                          semanticLabel: l10n.widgetSearchTextImageTooltip,
                          iconColor: context.appTextPalette.primary,
                          icon: const Icon(Icons.text_fields_rounded),
                          onPressed: _openTextImageSearch,
                        ),
                        AppIconButton(
                          tooltip: l10n.widgetSearchImageSearchTooltip,
                          semanticLabel: l10n.widgetSearchImageSearchTooltip,
                          iconColor: context.appTextPalette.primary,
                          icon: const Icon(Icons.image_search_outlined),
                          onPressed: _openImageSearch,
                        ),
                      ]
                    : const <Widget>[],
              ),
              SizedBox(height: spacing.sm),
              if (_refreshFailed) ...<Widget>[
                AppInlineErrorBanner(
                  key: const Key('mobile-overview-refresh-error'),
                  message: l10n.overviewRefreshFailed,
                  retryKey: const Key('mobile-overview-refresh-retry'),
                  onRetry: _handleRefresh,
                ),
                SizedBox(height: spacing.sm),
              ],
              _buildMovieRailSection(
                context,
                title: l10n.overviewRecentlyAdded,
                actionKey: const Key('mobile-overview-latest-more'),
                onMore: () => context.push(AppPaths.latestMovies(mobile: true)),
                async: latestAsync,
                errorText: l10n.overviewLatestMoviesLoadFailed,
                onErrorRetry: () => ref
                    .read(movieSummaryProvider(_latestScope).notifier)
                    .reload(),
                emptyMessage: l10n.overviewNoLatestMovies,
              ),
              if (continueScope != null && continueAsync != null) ...[
                SizedBox(height: spacing.sm),
                _buildMovieRailSection(
                  context,
                  title: l10n.overviewContinueWatching,
                  actionKey: const Key(
                    'mobile-overview-continue-watching-more',
                  ),
                  onMore: () => context.push(mobileRecentlyPlayedPath),
                  async: continueAsync,
                  errorText: continueScope.errorText(l10n),
                  emptyMessage: l10n.overviewContinueWatchingEmpty,
                ),
              ],
              SizedBox(height: spacing.sm),
              _buildMovieRailSection(
                context,
                title: l10n.overviewRecentlySubscribed,
                actionKey: const Key(
                  'mobile-overview-recently-subscribed-more',
                ),
                onMore: () => context.push(
                  AppPaths.recentlySubscribedMovies(mobile: true),
                ),
                async: recentlySubscribedAsync,
                errorText: _recentlySubscribedScope.errorText(l10n),
                emptyMessage: l10n.overviewNoSubscribedMovies,
              ),
              RecentViewsSection(
                spacingBefore: spacing.sm,
                actionSize: AppTextButtonSize.xSmall,
                actionKey: const Key('mobile-overview-recent-views-more'),
                onMoreTap: () =>
                    context.push(AppPaths.recentViews(mobile: true)),
                onMovieTap: (movieNumber) => context.push(
                  AppPaths.movieDetail(movieNumber, mobile: true),
                ),
                onActorTap: (actorId) =>
                    context.push(AppPaths.actorDetail(actorId, mobile: true)),
              ),
              SizedBox(height: spacing.sm),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: AppSectionHeader(
            title: l10n.overviewPlaylists,
            actionLabel: l10n.playlistCreateAction,
            actionSize: AppTextButtonSize.xSmall,
            actionKey: const Key('mobile-overview-playlists-create'),
            onActionTap: _openCreatePlaylist,
          ),
        ),
        MobileOverviewPlaylistsSliver(scope: _playlistsScope),
        SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
      ],
    );
  }

  Widget _buildMovieRailSection(
    BuildContext context, {
    required String title,
    required Key actionKey,
    required VoidCallback onMore,
    required AsyncValue<MovieSummaryState> async,
    required String errorText,
    VoidCallback? onErrorRetry,
    required String emptyMessage,
  }) {
    final l10n = AppLocalizations.of(context);
    final summary = async.value;
    final isLoading = async.isLoading && summary == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: title,
          actionLabel: l10n.overviewMore,
          actionSize: AppTextButtonSize.xSmall,
          actionKey: actionKey,
          onActionTap: onMore,
        ),
        SizedBox(height: context.appSpacing.xs),
        AppSkeletonizer(
          enabled: isLoading,
          child: MovieSummaryRail(
            items: isLoading
                ? movieListItemPlaceholders(count: _previewCount)
                : summary?.paged.items.take(_previewCount).toList() ??
                      const <MovieListItemDto>[],
            errorMessage: async.hasError && summary == null ? errorText : null,
            onErrorRetry: onErrorRetry,
            emptyMessage: emptyMessage,
            actions: MovieSummaryActions(
              onTap: (movie) => context.push(
                AppPaths.movieDetail(movie.movieNumber, mobile: true),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openCreatePlaylist() async {
    final kind = await showPlaylistTypeChooser(context);
    if (!mounted || kind == null) return;
    final playlist = kind == PlaylistKind.smart
        ? await showSmartPlaylistEditor(context)
        : await showPlaylistEditor(context);
    if (!mounted || playlist == null) return;
    ref.read(playlistMutationEventsProvider.notifier).reportCreated(playlist);
    final l10n = AppLocalizations.of(context);
    showToast(
      kind == PlaylistKind.smart
          ? l10n.smartPlaylistCreatedToast
          : l10n.playlistCreatedToast,
      tone: AppToastTone.success,
    );
  }

  Future<void> _handleRefresh() async {
    ref.invalidate(recentViewsProvider);
    final playlists = ref
        .read(playlistsOverviewProvider(_playlistsScope))
        .value
        ?.playlists;
    final continueScope = _resolveContinueScope(playlists);
    try {
      final results = await Future.wait<Object?>([
        ref.read(movieSummaryProvider(_latestScope).notifier).refresh(),
        ref
            .read(movieSummaryProvider(_recentlySubscribedScope).notifier)
            .refresh(),
        if (continueScope != null)
          ref.read(movieSummaryProvider(continueScope).notifier).refresh(),
        ref
            .read(playlistsOverviewProvider(_playlistsScope).notifier)
            .refresh()
            .then<Object?>((_) => null),
        ref.read(recentViewsProvider.future).then<Object?>((_) => null),
      ]);
      if (!mounted) return;
      setState(() {
        _refreshFailed = results.any((result) => result is String);
      });
    } catch (_) {
      if (mounted) setState(() => _refreshFailed = true);
    }
  }

  void _submitSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    context.push(AppPaths.search(query: query, mobile: true));
  }

  void _openTextImageSearch() {
    context.push(
      AppPaths.imageSearch(mode: ImageSearchInputKind.text.name, mobile: true),
    );
  }

  Future<void> _openImageSearch() async {
    try {
      final pickedFile = await pickMobileImageSearchFile(
        l10n: AppLocalizations.of(context),
      );
      if (pickedFile == null || !mounted) return;
      final draftId = saveImageSearchDraft(
        context,
        fileName: pickedFile.fileName,
        bytes: pickedFile.bytes,
        mimeType: pickedFile.mimeType,
      );
      context.push(AppPaths.imageSearch(draftId: draftId, mobile: true));
    } on ImageSearchFilePickerException catch (error) {
      if (mounted) showToast(error.message, tone: AppToastTone.error);
    } catch (_) {
      if (mounted) {
        showToast(
          ref.read(appLocalizationsProvider).overviewImagePickFailed,
          tone: AppToastTone.error,
        );
      }
    }
  }
}

class MobileOverviewPlaylistsSliver extends ConsumerWidget {
  const MobileOverviewPlaylistsSliver({super.key, required this.scope});

  final PlaylistsOverviewScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(
      playlistsOverviewProvider(scope).select(selectPlaylistsOverview),
    );
    if (overview.isLoading) {
      return SliverToBoxAdapter(child: _buildSkeleton(context));
    }
    if (overview.error case final error?) {
      final l10n = AppLocalizations.of(context);
      return SliverToBoxAdapter(
        child: AppErrorState(
          key: const Key('mobile-overview-playlists-error'),
          title: l10n.baseActionFailed,
          message: apiErrorMessage(
            error,
            fallback: l10n.overviewPlaylistsLoadFailed,
            l10n: l10n,
          ),
          onRetry: () => ref.invalidate(playlistsOverviewProvider(scope)),
          retryKey: const Key('mobile-overview-playlists-retry'),
        ),
      );
    }
    final playlists = overview.playlists;
    if (playlists.isEmpty) {
      return SliverToBoxAdapter(
        child: AppEmptyState(
          message: AppLocalizations.of(context).overviewNoPlaylists,
        ),
      );
    }

    return SliverReorderableList(
      key: const Key('mobile-overview-playlists-list'),
      itemCount: playlists.length,
      findChildIndexCallback: (key) {
        if (key is! ValueKey<int>) return null;
        final index = playlists.indexWhere(
          (playlist) => playlist.id == key.value,
        );
        return index < 0 ? null : index;
      },
      onReorderItem: ref
          .read(playlistsOverviewProvider(scope).notifier)
          .reorderPlaylists,
      onReorderStart: (_) =>
          HapticFeedback.mediumImpact().catchError((Object _) {}),
      itemBuilder: (context, index) {
        final playlist = playlists[index];
        return ReorderableDelayedDragStartListener(
          key: ValueKey<int>(playlist.id),
          index: index,
          child: Padding(
            padding: EdgeInsets.only(bottom: context.appSpacing.sm),
            child: _OverviewPlaylistBanner(scope: scope, playlist: playlist),
          ),
        );
      },
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final spacing = context.appSpacing;
    return AppSkeletonizer(
      enabled: true,
      child: Column(
        children: [
          for (var index = 0; index < 6; index++) ...[
            if (index > 0) SizedBox(height: spacing.sm),
            PlaylistBannerCard(title: BoneMock.words(2), coverImageUrl: null),
          ],
        ],
      ),
    );
  }
}

class _OverviewPlaylistBanner extends ConsumerWidget {
  const _OverviewPlaylistBanner({required this.scope, required this.playlist});

  final PlaylistsOverviewScope scope;
  final PlaylistDto playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coverImageUrl = ref.watch(
      playlistsOverviewProvider(
        scope,
      ).select((async) => async.value?.coverUrlFor(playlist.id)),
    );
    return PlaylistBannerCard(
      key: Key('mobile-overview-playlist-${playlist.id}'),
      title: playlist.name,
      coverImageUrl: coverImageUrl,
      badgeLabel: playlist.isSmart
          ? AppLocalizations.of(context).playlistSmartBadge
          : null,
      onTap: () =>
          context.push(AppPaths.playlistDetail(playlist.id, mobile: true)),
    );
  }
}
