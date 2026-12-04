import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/home/widgets/onboarding_quickstart_card.dart';
import 'package:sakuramedia/features/home/widgets/overview_movie_rails.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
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
import 'package:sakuramedia/l10n/app_localizations.dart';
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
import 'package:skeletonizer/skeletonizer.dart';

/// 移动端「我的 → 主页」Tab：搜索栏 + 个人影片横向轨 + 最近浏览。
class MobileOverviewMyTab extends ConsumerStatefulWidget {
  const MobileOverviewMyTab({super.key});

  @override
  ConsumerState<MobileOverviewMyTab> createState() =>
      _MobileOverviewMyTabState();
}

class _MobileOverviewMyTabState extends ConsumerState<MobileOverviewMyTab> {
  late final TextEditingController _searchController;
  bool _refreshFailed = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final continuePlaylistId = ref
        .watch(overviewRecentlyPlayedPlaylistProvider)
        .value
        ?.id;
    final imageSearchEnabled = ref.watch(imageSearchEnabledProvider);
    final isQuickstartDismissed = ref.watch(
      onboardingQuickstartDismissedProvider,
    );
    final isLatestEmpty = ref.watch(
      movieSummaryProvider(overviewLatestScope(true)).select(
        (async) => async.hasValue && async.value!.paged.total == 0,
      ),
    );
    final isSubscribedEmpty = ref.watch(
      movieSummaryProvider(overviewRecentlySubscribedScope).select(
        (async) => async.hasValue && async.value!.paged.total == 0,
      ),
    );
    final showQuickstart =
        !isQuickstartDismissed && isLatestEmpty && isSubscribedEmpty;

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
                  message: l10n.overviewRefreshFailed,
                  onRetry: _handleRefresh,
                ),
                SizedBox(height: spacing.sm),
              ],
              if (showQuickstart) ...<Widget>[
                const OnboardingQuickstartCard(mobile: true),
                SizedBox(height: spacing.sm),
              ],
              OverviewPersonalMovieRails(
                mobile: true,
                continuePlaylistId: continuePlaylistId,
              ),
              RecentViewsSection(
                spacingBefore: spacing.sm,
                actionSize: AppTextButtonSize.xSmall,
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
      ],
    );
  }

  Future<void> _handleRefresh() async {
    final failed = await refreshOverviewPersonalHome(ref, mobile: true);
    if (mounted && _refreshFailed != failed) {
      setState(() => _refreshFailed = failed);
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

/// 移动端「我的 → 片单」Tab：播放列表头部（含新建入口）与可拖拽排序列表。
class MobileOverviewPlaylistsTab extends ConsumerStatefulWidget {
  const MobileOverviewPlaylistsTab({super.key});

  @override
  ConsumerState<MobileOverviewPlaylistsTab> createState() =>
      _MobileOverviewPlaylistsTabState();
}

class _MobileOverviewPlaylistsTabState
    extends ConsumerState<MobileOverviewPlaylistsTab> {
  late final PlaylistsOverviewScope _playlistsScope;
  bool _refreshFailed = false;

  @override
  void initState() {
    super.initState();
    _playlistsScope = PlaylistsOverviewScope(
      orderScopeKey: ref.read(sessionStoreProvider).baseUrl,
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
    try {
      await ref
          .read(playlistsOverviewProvider(_playlistsScope).notifier)
          .refresh();
      if (mounted && _refreshFailed) {
        setState(() => _refreshFailed = false);
      }
    } catch (_) {
      if (mounted) setState(() => _refreshFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);

    return AppAdaptiveRefreshScrollView(
      onRefresh: _handleRefresh,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: spacing.sm, bottom: spacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_refreshFailed) ...<Widget>[
                  AppInlineErrorBanner(
                    message: l10n.overviewRefreshFailed,
                    onRetry: _handleRefresh,
                  ),
                  SizedBox(height: spacing.sm),
                ],
                AppSectionHeader(
                  title: l10n.overviewPlaylists,
                  actionLabel: l10n.playlistCreateAction,
                  actionSize: AppTextButtonSize.xSmall,
                  onActionTap: _openCreatePlaylist,
                ),
              ],
            ),
          ),
        ),
        MobileOverviewPlaylistsSliver(scope: _playlistsScope),
        SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
      ],
    );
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
          title: l10n.baseActionFailed,
          message: apiErrorMessage(
            error,
            fallback: l10n.overviewPlaylistsLoadFailed,
            l10n: l10n,
          ),
          onRetry: () => ref.invalidate(playlistsOverviewProvider(scope)),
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
