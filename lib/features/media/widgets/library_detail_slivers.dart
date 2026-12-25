import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/data/media_library_browse_api.dart';
import 'package:sakuramedia/features/media/providers/media_library_browse_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_mutation_events_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_actions_panel.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/features/videos/widgets/video_placeholders.dart';
import 'package:sakuramedia/features/videos/widgets/video_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/app_context_menu_trigger.dart';
import 'package:sakuramedia/widgets/base/interaction/app_cover_hover_info.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_bottom_shade.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 媒体库详情页的「影片」标签页列表。
class LibraryMoviesSliver extends ConsumerWidget {
  const LibraryMoviesSliver({
    super.key,
    required this.libraryId,
    required this.mobile,
  });

  final int libraryId;
  final bool mobile;

  MovieSummaryScope get _scope =>
      MovieSummaryScope.library(libraryId: libraryId);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final paged = ref.watch(
      movieSummaryProvider(_scope).select(
        (asyncState) => pagedViewSnapshot(asyncState, (state) => state.paged),
      ),
    );
    final isLoading = paged.isInitialLoading;
    final items = isLoading
        ? movieListItemPlaceholders(count: 24)
        : paged.items;

    return SliverMainAxisGroup(
      slivers: [
        AppSkeletonizer.sliver(
          enabled: isLoading,
          child: MovieSummarySliver(
            items: items,
            errorMessage: paged.initialError != null
                ? _scope.errorText(l10n)
                : null,
            onErrorRetry: () =>
                ref.read(movieSummaryProvider(_scope).notifier).reload(),
            emptyMessage: l10n.libraryBrowseMoviesEmpty,
            actions: MovieSummaryActions(
              onTap: (movie) => context.push(
                AppPaths.movieDetail(movie.movieNumber, mobile: mobile),
              ),
              useDefaultSubscription: true,
            ),
          ),
        ),
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            movieSummaryProvider(
              _scope,
            ).select((s) => pagedLoadMoreFooterSnapshot(s.value?.paged)),
          ),
          onLoadMore: (ref) =>
              ref.read(movieSummaryProvider(_scope).notifier).loadMore(),
        ),
      ],
    );
  }
}

/// 媒体库详情页的「平铺视频」标签页列表。
class LibraryVideosFlatSliver extends ConsumerWidget {
  const LibraryVideosFlatSliver({
    super.key,
    required this.libraryId,
    required this.mobile,
  });

  final int libraryId;
  final bool mobile;

  Future<void> _playVideo(
    BuildContext context,
    VideoItemListItemDto video,
  ) async {
    if (await tryLaunchExternalVideoPlayback(
      context,
      videoId: video.id,
      title: video.displayTitle(AppLocalizations.of(context)),
    )) {
      return;
    }
    if (!context.mounted) return;
    context.push(AppPaths.videoPlayer(videoId: video.id, mobile: mobile));
  }

  void _openThumbnails(BuildContext context, int videoId) {
    context.push<void>(AppPaths.videoThumbnail(videoId, mobile: mobile));
  }

  Future<void> _addToCollection(
    BuildContext context,
    WidgetRef ref,
    VideoItemListItemDto video,
  ) async {
    await showAddToVideoCollectionDialog(
      context,
      videoItemId: video.id,
      collectedRefs: video.collections,
      presentation: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
    );
    if (!context.mounted) return;
    ref
        .read(videoMutationEventsProvider.notifier)
        .reportCollectionMembershipChanged(videoId: video.id);
  }

  void _openActions(
    BuildContext context,
    WidgetRef ref,
    VideoItemListItemDto video,
  ) {
    showVideoActions(
      context,
      video: video,
      onPlay: () => _playVideo(context, video),
      onThumbnails: () => _openThumbnails(context, video.id),
      onAddToCollection: () => _addToCollection(context, ref, video),
      collections: video.collections,
      onCollectionTap: (collectionRef) => context.push(
        AppPaths.videoCollectionDetail(collectionRef.id, mobile: mobile),
      ),
      variant: AppAdaptiveModalVariant.drawer,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final paged = ref.watch(
      libraryVideosProvider(
        libraryId,
      ).select((asyncState) => pagedViewSnapshot(asyncState, (state) => state)),
    );
    final isLoading = paged.isInitialLoading;
    final items = isLoading
        ? videoSummaryPlaceholders(count: mobile ? 8 : 18)
        : paged.items;

    return SliverMainAxisGroup(
      slivers: [
        AppSkeletonizer.sliver(
          enabled: isLoading,
          child: AppAdaptiveCardSliver<VideoItemListItemDto>(
            items: items,
            errorMessage: paged.initialError != null
                ? apiErrorMessage(
                    paged.initialError!,
                    fallback: l10n.mediaLibraryLoadFailedFallback,
                    l10n: l10n,
                  )
                : null,
            onErrorRetry: () =>
                ref.read(libraryVideosProvider(libraryId).notifier).reload(),
            emptyMessage: l10n.libraryBrowseFolderEmpty,
            layout: AppAdaptiveCardGridLayout.masonry,
            tileAspect: (index) => items[index].coverAspectRatio,
            itemBuilder: (context, video, index) => VideoSummaryCard(
              key: ValueKey<int>(video.id),
              video: video,
              onTap: isLoading ? null : () => _playVideo(context, video),
              onLongPress: !isLoading && mobile
                  ? () => _openActions(context, ref, video)
                  : null,
              onPlay: !isLoading && !mobile
                  ? () => _playVideo(context, video)
                  : null,
              onThumbnails: !isLoading && !mobile
                  ? () => _openThumbnails(context, video.id)
                  : null,
              onAddToCollection: !isLoading && !mobile
                  ? () => _addToCollection(context, ref, video)
                  : null,
            ),
          ),
        ),
        PagedLoadMoreFooterSliver(
          watchFooter: (ref) => ref.watch(
            libraryVideosProvider(
              libraryId,
            ).select((s) => pagedLoadMoreFooterSnapshot(s.value)),
          ),
          onLoadMore: (ref) =>
              ref.read(libraryVideosProvider(libraryId).notifier).loadMore(),
        ),
      ],
    );
  }
}

/// 外部扫描库文件夹浏览中的单条媒体封面卡片。
class LibraryFolderMediaCard extends StatelessWidget {
  const LibraryFolderMediaCard({
    super.key,
    required this.item,
    required this.canSetFolderCover,
    required this.onTap,
    required this.onSetFolderCover,
  });

  final LibraryFolderMediaItemDto item;
  final bool canSetFolderCover;
  final VoidCallback onTap;
  final VoidCallback onSetFolderCover;

  Future<void> _openMenu(BuildContext context, Offset globalPosition) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<String>(
      context: context,
      globalPosition: globalPosition,
      title: item.title,
      items: [
        AppMenuItem<String>(
          value: 'cover',
          label: l10n.libraryBrowseFolderSetCover,
          icon: Icons.photo_outlined,
        ),
      ],
    );
    if (action == 'cover') {
      onSetFolderCover();
    }
  }

  Widget _buildHoverInfo(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final metaParts = <String>[
      if (item.durationSeconds > 0) formatMediaTimecode(item.durationSeconds),
      if (item.fileSizeBytes > 0) formatFileSize(item.fileSizeBytes),
    ];
    return AppCoverHoverPanel(
      info: AppCoverHoverInfoRow(
        label: item.title,
        meta: metaParts.isEmpty ? null : metaParts.join(' · '),
      ),
      actions: [
        AppCoverHoverActionButton(
          icon: Icons.play_arrow_rounded,
          onTap: onTap,
          primary: true,
          tooltip: l10n.videoPlay,
        ),
        if (canSetFolderCover)
          AppCoverHoverActionButton(
            icon: Icons.photo_outlined,
            onTap: onSetFolderCover,
            tooltip: l10n.libraryBrowseFolderSetCover,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final coverUrl = item.coverImageUrl;

    final card = AppInteractiveSurface(
      onTap: onTap,
      focusRingRadius: context.appRadius.lgBorder,
      child: AppCoverCard(
        cover: coverUrl != null && coverUrl.isNotEmpty
            ? MaskedImage(url: coverUrl, fit: BoxFit.cover)
            : ColoredBox(color: context.appColors.surfaceMuted),
        collapsedOverlay: Stack(
          fit: StackFit.expand,
          children: [
            const AppCoverBottomShade(),
            Positioned(
              left: spacing.sm,
              right: spacing.sm,
              bottom: spacing.sm,
              child: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: resolveCoverOverlayTextStyle(
                  context,
                  base: context.appText.captionStrong,
                ),
              ),
            ),
          ],
        ),
        infoBuilder: _buildHoverInfo,
        overlays: <Widget>[
          if (item.matchStatus == 'unmatched')
            Positioned(
              left: spacing.xs,
              top: spacing.xs,
              child: AppMediaBadge(label: l10n.libraryBrowseTabUnmatched),
            ),
          if (item.durationSeconds > 0)
            Positioned(
              right: spacing.xs,
              top: spacing.xs,
              child: AppMediaBadge.duration(seconds: item.durationSeconds),
            ),
        ],
      ),
    );

    if (!canSetFolderCover) {
      return card;
    }
    return AppContextMenuTrigger(
      onRequestMenu: (position) => _openMenu(context, position),
      child: card,
    );
  }
}
