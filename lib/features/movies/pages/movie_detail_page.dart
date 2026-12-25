import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/providers/movie_clips_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_actor_section.dart';
import 'package:sakuramedia/features/movies/widgets/movie_clip_strip.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_hero_card.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_info_block.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/widgets/movie_media_item_list.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_gallery.dart';
import 'package:sakuramedia/features/movies/widgets/movie_similar_movie_strip.dart';
import 'package:sakuramedia/features/movies/widgets/movie_subtitle_section.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_no_pull_down_scroll_view.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 首屏信息块压在封面下沿的比例（只桌面 / PC）：基数是 Hero 高度。
const double _desktopHeroInfoOverlapFactor = 0.10;

class MovieDetailPage extends ConsumerStatefulWidget {
  const MovieDetailPage({
    super.key,
    required this.movieNumber,
    required this.mobile,
  });

  final String movieNumber;
  final bool mobile;

  @override
  ConsumerState<MovieDetailPage> createState() => _MovieDetailPageState();
}

class _MovieDetailPageState extends ConsumerState<MovieDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final movieNumber = widget.movieNumber;
      ref.read(movieDetailProvider(movieNumber).notifier).load();
      ref.read(movieClipsProvider(movieNumber).notifier).load();
      ref
          .read(movieDetailInteractionProvider(movieNumber).notifier)
          .loadMovieCollectionStatus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final movieNumber = widget.movieNumber;
    // 保活子区块的 autoDispose Provider，并在进入页面时并行拉取字幕，但不触发整页重建。
    ref.listen(movieClipsProvider(movieNumber), (_, _) {});
    ref.listen(movieDetailInteractionProvider(movieNumber), (_, _) {});
    ref.listen(movieSubtitlesProvider(movieNumber), (_, _) {});

    final detail = ref.watch(
      movieDetailProvider(movieNumber).select(
        (state) => (
          movie: state.movie,
          isLoading: state.isLoading,
          errorMessage: state.errorMessage,
          previewKey: state.selectedPreviewKey,
          previewUrl: state.selectedPreviewUrl,
        ),
      ),
    );
    final surfaceColor = widget.mobile
        ? context.appColors.surfaceCard
        : context.appColors.surfaceElevated;

    final Widget child;
    if (detail.isLoading && detail.movie == null) {
      child = KeyedSubtree(
        key: const ValueKey<String>('movie-detail-loading'),
        child: AppSkeletonizer(
          enabled: true,
          child: _MovieDetailBody(
            movieNumber: movieNumber,
            mobile: widget.mobile,
            movie: movieDetailPlaceholder(),
            previewKey: '',
            previewUrl: null,
            surfaceColor: surfaceColor,
            isPlaceholder: true,
          ),
        ),
      );
    } else if (detail.errorMessage != null || detail.movie == null) {
      final l10n = AppLocalizations.of(context);
      child = KeyedSubtree(
        key: const ValueKey<String>('movie-detail-error'),
        child: AppErrorState(
          title: l10n.baseActionFailed,
          message: detail.errorMessage ?? l10n.moviePageDetailLoadFailed,
          onRetry: () =>
              ref.read(movieDetailProvider(movieNumber).notifier).load(),
        ),
      );
    } else {
      child = KeyedSubtree(
        key: const ValueKey<String>('movie-detail-content'),
        child: _MovieDetailBody(
          movieNumber: movieNumber,
          mobile: widget.mobile,
          movie: detail.movie!,
          previewKey: detail.previewKey,
          previewUrl: detail.previewUrl,
          surfaceColor: surfaceColor,
          isPlaceholder: false,
        ),
      );
    }

    final transition = AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : context.appMotion.slow,
      switchInCurve: context.appMotion.standard,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        children: <Widget>[...previousChildren, ?currentChild],
      ),
      child: child,
    );
    if (!widget.mobile) return transition;
    return ColoredBox(color: context.appColors.surfaceCard, child: transition);
  }
}

class _MovieDetailBody extends StatelessWidget {
  const _MovieDetailBody({
    required this.movieNumber,
    required this.mobile,
    required this.movie,
    required this.previewKey,
    required this.previewUrl,
    required this.surfaceColor,
    required this.isPlaceholder,
  });

  final String movieNumber;
  final bool mobile;
  final MovieDetailDto movie;
  final String previewKey;
  final String? previewUrl;
  final Color surfaceColor;
  final bool isPlaceholder;

  bool get _hasCover => previewUrl != null && previewUrl!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final orderedActors = <MovieActorDto>[
      ...movie.actors.where((actor) => actor.isFemale),
      ...movie.actors.where((actor) => !actor.isFemale),
    ];

    final sections = <Widget>[
      if (movie.plotImages.isNotEmpty) ...[
        SizedBox(height: context.appSpacing.lg),
        MoviePlotGallery(
          movieNumber: movieNumber,
          mobile: mobile,
          movie: movie,
          isPlaceholder: isPlaceholder,
        ),
      ],
      SizedBox(height: context.appComponentTokens.movieDetailSectionGap),
      if (movie.summary.trim().isNotEmpty)
        Padding(
          padding: EdgeInsets.only(
            bottom: context.appComponentTokens.movieDetailSectionGap,
          ),
          child: Text(movie.summary.trim(), style: context.appText.bodySoft),
        ),
      if (movie.playlists.isNotEmpty)
        _buildPlaylistMembership(
          context,
          l10n,
          movie.playlists,
          mobile: mobile,
          movieNumber: movieNumber,
          isPlaceholder: isPlaceholder,
        ),
      ..._buildInlineMetaItems(
        context,
        movie,
        mobile: mobile,
        movieNumber: movieNumber,
      ),
      if (movie.rankings.isNotEmpty)
        MovieDetailSection(
          title: l10n.moviePageSectionRankings,
          child: MovieRankingList(rankings: movie.rankings),
        ),
      if (movie.tags.isNotEmpty)
        MovieDetailSection(
          title: l10n.moviePageSectionTags,
          child: MovieDetailPillWrap(
            emptyMessage: l10n.movieWidgetNoTags,
            items: [
              for (final tag in movie.tags)
                MovieDetailPillItem(
                  label: tag.name,
                  onTap: () => context.push(
                    AppPaths.tagMovies(tag.tagId, mobile: mobile),
                  ),
                ),
            ],
          ),
        ),
      MovieActorSection(
        movieNumber: movieNumber,
        mobile: mobile,
        actors: orderedActors,
        isActorsManuallyManaged: movie.isActorsManuallyManaged,
        canManage: !isPlaceholder,
      ),
      if (movie.mediaItems.isNotEmpty)
        MovieDetailSection(
          title: l10n.moviePageSectionMediaSources,
          child: MovieMediaItemList(
            movieNumber: movieNumber,
            mobile: mobile,
            movie: movie,
          ),
        ),
      MovieSubtitleSection(
        movieNumber: movieNumber,
        isPlaceholder: isPlaceholder,
      ),
      MovieClipStrip(movieNumber: movieNumber, isPlaceholder: isPlaceholder),
      MovieSimilarMovieStrip(
        movieNumber: movieNumber,
        mobile: mobile,
        isPlaceholder: isPlaceholder,
      ),
    ];

    return Stack(
      children: [
        Positioned.fill(child: _buildBackground(context)),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewportHeight =
                  constraints.hasBoundedHeight && constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : MediaQuery.sizeOf(context).height;
              final heroFit = _resolveHeroFit(constraints);
              final heroHeight = _resolveHeroHeight(
                constraints,
                viewportHeight,
                heroFit,
                hasCover: _hasCover,
              );
              final infoOverlap = heroFit == BoxFit.contain && _hasCover
                  ? (heroHeight * _desktopHeroInfoOverlapFactor).clamp(
                      0.0,
                      heroHeight,
                    )
                  : 0.0;
              final header = Column(
                key: const Key('movie-detail-page'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: heroHeight,
                        child: MovieDetailHeroCard(
                          height: heroHeight,
                          mainImageKey: previewKey,
                          mainImageUrl: previewUrl,
                          heroFit: heroFit,
                          veilColor: surfaceColor,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: heroHeight - infoOverlap),
                        child: SizedBox(
                          width: double.infinity,
                          child: MovieDetailInfoBlock(
                            movieNumber: movieNumber,
                            mobile: mobile,
                            movie: movie,
                            isPlaceholder: isPlaceholder,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );

              return AppNoPullDownScrollView(
                slivers: <Widget>[
                  SliverToBoxAdapter(child: header),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.appSpacing.lg,
                    ),
                    sliver: SliverList.builder(
                      itemCount: sections.length,
                      itemBuilder: (context, index) => sections[index],
                    ),
                  ),
                  ...bottomSafeAreaSliver(context),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBackground(BuildContext context) {
    if (!_hasCover) return ColoredBox(color: surfaceColor);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: surfaceColor),
        MaskedImage(
          url: previewUrl!,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          memCacheWidth: MovieDetailVeil.backgroundDecodeWidth,
          filterQuality: FilterQuality.high,
          placeholderColor: surfaceColor,
          animateReveal: false,
          keepPreviousFrame: true,
        ),
        ColoredBox(
          color: surfaceColor.withValues(
            alpha: MovieDetailVeil.veilAlphaFor(Theme.of(context).brightness),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistMembership(
    BuildContext context,
    AppLocalizations l10n,
    List<MoviePlaylistSummaryDto> playlists, {
    required bool mobile,
    required String movieNumber,
    required bool isPlaceholder,
  }) {
    String? resolvePlaylistLocation(MoviePlaylistSummaryDto playlist) {
      if (isPlaceholder) return null;
      return switch (playlist.kind) {
        PlaylistKind.favorites =>
          mobile ? mobileFavoritesPath : desktopFavoritesPath,
        PlaylistKind.recentlyPlayed =>
          mobile ? mobileRecentlyPlayedPath : desktopRecentlyPlayedPath,
        _ => AppPaths.playlistDetail(playlist.id, mobile: mobile),
      };
    }

    final style = context.appText.captionMuted;
    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.only(bottom: context.appSpacing.sm),
        child: Wrap(
          spacing: context.appSpacing.sm,
          runSpacing: context.appSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.moviePagePlaylistAdded, style: style),
            for (final playlist in playlists.take(2))
              Tooltip(
                message: playlist.name,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth / 2,
                  ),
                  child: AppInteractiveSurface(
                    key: Key('movie-detail-playlist-${playlist.id}'),
                    enabled: !isPlaceholder,
                    onTap: resolvePlaylistLocation(playlist) == null
                        ? null
                        : () => context.push(
                            resolvePlaylistLocation(playlist)!,
                            extra: mobile
                                ? null
                                : AppPaths.movieDetail(movieNumber),
                          ),
                    focusRingRadius: context.appRadius.smBorder,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.appSpacing.sm,
                        vertical: context.appSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: context.appColors.surfaceMuted,
                        borderRadius: context.appRadius.smBorder,
                      ),
                      child: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: isPlaceholder
                            ? context.appText.caption
                            : context.appText.caption.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            if (playlists.length > 2)
              Text(
                l10n.moviePagePlaylistTotalCount(playlists.length),
                style: style,
              ),
          ],
        ),
      ),
    );
  }
}

List<Widget> _buildInlineMetaItems(
  BuildContext context,
  MovieDetailDto movie, {
  required bool mobile,
  required String movieNumber,
}) {
  final l10n = AppLocalizations.of(context);
  final seriesId = movie.seriesId;
  final items = <({String label, String value, VoidCallback? onTap})>[
    (
      label: l10n.moviePageMetaSeries,
      value: movie.seriesName.trim(),
      onTap: seriesId == null
          ? null
          : () => context.push(
              AppPaths.movieSeries(
                seriesId: seriesId,
                seriesName: movie.seriesName,
                mobile: mobile,
              ),
              extra: AppPaths.movieDetail(movieNumber, mobile: mobile),
            ),
    ),
    if (movie.metadataSourceName != null)
      (
        label: l10n.moviePageMetaMetadata,
        value: movie.metadataSourceName!,
        onTap: null,
      ),
  ].where((item) => item.value.isNotEmpty).toList();

  if (items.isEmpty) return const <Widget>[];
  return <Widget>[
    Padding(
      padding: EdgeInsets.only(
        bottom: context.appComponentTokens.movieDetailSectionGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) SizedBox(height: context.appSpacing.sm),
            _buildInlineMetaRow(context, items[index]),
          ],
        ],
      ),
    ),
  ];
}

Widget _buildInlineMetaRow(
  BuildContext context,
  ({String label, String value, VoidCallback? onTap}) item,
) {
  final textStyle = context.appText.captionMuted;
  final label = '${item.label} · ${item.value}';
  final onTap = item.onTap;
  if (onTap == null) return Text(label, style: textStyle);
  final primary = Theme.of(context).colorScheme.primary;
  return Material(
    color: Colors.transparent,
    child: AppInteractiveSurface(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.appSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(label, style: textStyle.copyWith(color: primary)),
            ),
            SizedBox(width: context.appSpacing.xs),
            Icon(
              Icons.chevron_right_rounded,
              size: context.appComponentTokens.iconSizeSm,
              color: primary,
            ),
          ],
        ),
      ),
    ),
  );
}

BoxFit _resolveHeroFit(BoxConstraints constraints) {
  final maxWidth = constraints.maxWidth;
  final isWide =
      !maxWidth.isFinite || maxWidth >= MovieDetailInfoBlock.wideBreakpoint;
  return isWide ? BoxFit.contain : BoxFit.cover;
}

double _resolveHeroHeight(
  BoxConstraints constraints,
  double viewportHeight,
  BoxFit fit, {
  required bool hasCover,
}) {
  final maxWidth = constraints.maxWidth;
  if (maxWidth.isFinite && maxWidth > 0) {
    if (maxWidth >= MovieDetailInfoBlock.wideBreakpoint) {
      if (fit == BoxFit.contain && hasCover) {
        return viewportHeight * MovieDetailHeroCard.desktopViewportHeightFactor;
      }
      return (maxWidth * 0.36).clamp(300.0, 440.0).toDouble();
    }
    return (maxWidth * 0.72).clamp(260.0, 380.0).toDouble();
  }
  return (viewportHeight * 0.42).clamp(260.0, 440.0).toDouble();
}
