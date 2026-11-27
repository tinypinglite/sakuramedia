import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/presentation/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_clips_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_actor_section.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_clip_strip.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_hero_card.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_info_block.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_pill_wrap.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_media_item_list.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_plot_gallery.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_ranking_list.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_similar_movie_strip.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_subtitle_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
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
  /// 正文滚动容器（[AppNoPullDownScrollView]，顶部不可下拉）的测试锚点。
  static const Key scrollViewKey = Key('movie-detail-scroll-view');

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
      unawaited(ref.read(movieDetailProvider(movieNumber).notifier).load());
      unawaited(ref.read(movieClipsProvider(movieNumber).notifier).load());
      unawaited(
        ref
            .read(movieDetailInteractionProvider(movieNumber).notifier)
            .loadMovieCollectionStatus(),
      );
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
      child = KeyedSubtree(
        key: const ValueKey<String>('movie-detail-error'),
        child: MovieDetailErrorState(
          message:
              detail.errorMessage ??
              AppLocalizations.of(context).moviePageDetailLoadFailed,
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

    final transition = _MovieDetailStateTransition(child: child);
    if (!widget.mobile) return transition;
    return ColoredBox(
      key: const Key('mobile-movie-detail-page-surface'),
      color: context.appColors.surfaceCard,
      child: transition,
    );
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
          plotImages: movie.plotImages,
        ),
      ],
      SizedBox(height: context.appComponentTokens.movieDetailSectionGap),
      if (movie.preferredDescription.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(
            bottom: context.appComponentTokens.movieDetailSectionGap,
          ),
          child: Text(
            movie.preferredDescription,
            key: const Key('movie-detail-summary'),
            style: context.appText.bodySoft,
          ),
        ),
      if (movie.playlists.isNotEmpty)
        _MoviePlaylistMembership(playlists: movie.playlists),
      ..._buildInlineMetaItems(
        context,
        movie,
        mobile: mobile,
        movieNumber: movieNumber,
      ),
      if (movie.rankings.isNotEmpty)
        MovieDetailSection(
          title: l10n.moviePageSectionRankings,
          titleKey: const Key('movie-rankings-title'),
          child: MovieRankingList(rankings: movie.rankings),
        ),
      if (movie.tags.isNotEmpty)
        MovieDetailSection(
          title: l10n.moviePageSectionTags,
          child: MovieDetailPillWrap(
            emptyMessage: l10n.movieWidgetNoTags,
            items: movie.tags
                .map(
                  (tag) => MovieDetailPillItem(
                    label: tag.name,
                    onTap: () =>
                        (mobile
                                ? MobileRoutes.tagMovies(tagId: tag.tagId)
                                : DesktopRoutes.tagMovies(tagId: tag.tagId))
                            .push(context),
                  ),
                )
                .toList(growable: false),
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
        Positioned.fill(
          child: _MovieDetailBackground(
            url: previewUrl,
            baseColor: surfaceColor,
          ),
        ),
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
                key: MovieDetailPage.scrollViewKey,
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
}

class _MoviePlaylistMembership extends StatelessWidget {
  const _MoviePlaylistMembership({required this.playlists});

  final List<MoviePlaylistSummaryDto> playlists;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
                      style: context.appText.caption,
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
          : () =>
                (mobile
                        ? MobileRoutes.movieSeries(
                            seriesId: seriesId,
                            seriesName: movie.seriesName,
                            fallbackPath: MobileRoutes.movieDetail(
                              movieNumber: movieNumber,
                            ).location,
                          )
                        : DesktopRoutes.movieSeries(
                            seriesId: seriesId,
                            seriesName: movie.seriesName,
                            fallbackPath: DesktopRoutes.movieDetail(
                              movieNumber: movieNumber,
                            ).location,
                          ))
                    .push(context),
    ),
    if (movie.metadataSourceName != null)
      (
        label: l10n.moviePageMetaMetadata,
        value: movie.metadataSourceName!,
        onTap: null,
      ),
  ].where((item) => item.value.isNotEmpty).toList(growable: false);

  if (items.isEmpty) return const <Widget>[];
  return <Widget>[
    Padding(
      padding: EdgeInsets.only(
        bottom: context.appComponentTokens.movieDetailSectionGap,
      ),
      child: Column(
        key: const Key('movie-detail-inline-meta-group'),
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
      key: const Key('movie-detail-series-link'),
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

class _MovieDetailBackground extends StatelessWidget {
  const _MovieDetailBackground({required this.url, required this.baseColor});

  final String? url;
  final Color baseColor;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) return ColoredBox(color: baseColor);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: baseColor),
        MaskedImage(
          url: url!,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          memCacheWidth: MovieDetailVeil.backgroundDecodeWidth,
          filterQuality: FilterQuality.high,
          placeholderColor: baseColor,
          animateReveal: false,
        ),
        ColoredBox(
          color: baseColor.withValues(
            alpha: MovieDetailVeil.veilAlphaFor(Theme.of(context).brightness),
          ),
        ),
      ],
    );
  }
}

class MovieDetailErrorState extends StatelessWidget {
  const MovieDetailErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppErrorState(
      title: AppLocalizations.of(context).baseActionFailed,
      message: message,
      onRetry: onRetry,
    );
  }
}

class _MovieDetailStateTransition extends StatelessWidget {
  const _MovieDetailStateTransition({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : context.appMotion.slow;
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: context.appMotion.standard,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        children: <Widget>[...previousChildren, ?currentChild],
      ),
      child: child,
    );
  }
}
