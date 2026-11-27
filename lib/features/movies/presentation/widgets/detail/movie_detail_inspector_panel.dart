import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_date_format.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/clips/widgets/create_clip_dialog.dart';
import 'package:sakuramedia/features/downloads/data/download_source_link.dart';
import 'package:sakuramedia/features/downloads/presentation/manual_download_dialog.dart';
import 'package:sakuramedia/features/media/data/media_point_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_review_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_plot_image_actions.dart';
import 'package:sakuramedia/features/movies/presentation/movie_placeholders.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_review_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_detail_thumbnail_provider.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_magnet_search_panel.dart';
import 'package:sakuramedia/features/player/widgets/playback_launchers.dart';
import 'package:sakuramedia/features/status/presentation/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_selectable_text_scroll_configuration.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_desktop_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';
import 'package:sakuramedia/widgets/domain/media/media_thumbnail_action_support.dart';
import 'package:sakuramedia/widgets/domain/media/media_thumbnail_tab.dart';

/// 检查器承载的功能：评论 / 磁力搜索 / 缩略图。
enum MovieDetailInspectorPane { review, magnetSearch, thumbnail }

/// 打开影片详情功能检查器（桌面居中弹窗 / 移动底部抽屉）。
Future<void> showMovieDetailInspector({
  required BuildContext context,
  required String movieNumber,
  required MovieMediaItemDto? selectedMedia,
  required MovieDetailInspectorPane pane,
  required bool mobile,
  String? movieTitle,
  String? movieCoverUrl,
  Future<void> Function(
    MovieMediaThumbnailDto thumbnail,
    String imageUrl,
    String fileName,
  )?
  onSearchSimilar,
  void Function(MovieMediaThumbnailDto thumbnail)? onPlay,
}) {
  Widget buildPanel(BuildContext modalContext) {
    return MovieDetailInspectorPanel(
      movieNumber: movieNumber,
      movieTitle: movieTitle,
      movieCoverUrl: movieCoverUrl,
      selectedMedia: selectedMedia,
      pane: pane,
      thumbnailPreviewPresentation: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      onSearchSelection: (query) {
        if (mobile) {
          MobileRoutes.search(query: query).push(context);
        } else {
          DesktopRoutes.search(
            query: query,
            fallbackPath: DesktopRoutes.movieDetail(
              movieNumber: movieNumber,
            ).location,
          ).push(modalContext);
        }
      },
      onSearchSimilar: (thumbnail, imageUrl, fileName) async {
        if (!context.mounted) return;
        if (onSearchSimilar != null) {
          await onSearchSimilar(thumbnail, imageUrl, fileName);
          return;
        }
        await launchMovieImageSearch(
          context,
          movieNumber: movieNumber,
          imageUrl: imageUrl,
          fileName: fileName,
          mobile: mobile,
        );
      },
      onPlay: (thumbnail) {
        if (!context.mounted) return;
        if (onPlay != null) {
          onPlay(thumbnail);
          return;
        }
        unawaited(
          launchMoviePlayback(
            context,
            movieNumber: movieNumber,
            mediaId: thumbnail.mediaId > 0
                ? thumbnail.mediaId
                : (mobile ? selectedMedia?.mediaId : null),
            positionSeconds: thumbnail.offsetSeconds,
          ),
        );
      },
    );
  }

  if (mobile) {
    return showAppBottomDrawer<void>(
      context: context,
      drawerKey: const Key('movie-detail-inspector-bottom-sheet'),
      maxHeightFactor: 0.7,
      ignoreTopSafeArea: true,
      builder: (drawerContext) => AppAdaptiveModalShellScope(
        isDrawer: true,
        child: buildPanel(drawerContext),
      ),
    );
  }

  return showAppDialog<void>(
    context: context,
    // 挂在 shell navigator 上，搜索页才能 push 到弹窗之上并保留弹窗状态。
    useRootNavigator: false,
    builder: (dialogContext) => AppDesktopDialog(
      dialogKey: const Key('movie-detail-inspector-dialog'),
      contentKey: const Key('movie-detail-inspector-dialog-content'),
      width: dialogContext.appComponentTokens.movieDetailDialogWidth,
      height: dialogContext.appComponentTokens.movieDetailDialogMinHeight,
      child: buildPanel(dialogContext),
    ),
  );
}

/// 单个功能的弹窗内容：一行标题 + 对应功能内容。
class MovieDetailInspectorPanel extends ConsumerStatefulWidget {
  const MovieDetailInspectorPanel({
    super.key,
    required this.movieNumber,
    required this.selectedMedia,
    required this.pane,
    this.movieTitle,
    this.movieCoverUrl,
    this.thumbnailPreviewPresentation = AppAdaptiveModalVariant.dialog,
    this.onSearchSimilar,
    this.onPlay,
    this.onSearchSelection,
  });

  final String movieNumber;
  final String? movieTitle;
  final String? movieCoverUrl;
  final MovieMediaItemDto? selectedMedia;
  final MovieDetailInspectorPane pane;
  final AppAdaptiveModalVariant thumbnailPreviewPresentation;
  final Future<void> Function(
    MovieMediaThumbnailDto thumbnail,
    String imageUrl,
    String fileName,
  )?
  onSearchSimilar;
  final void Function(MovieMediaThumbnailDto thumbnail)? onPlay;
  final ValueChanged<String>? onSearchSelection;

  @override
  ConsumerState<MovieDetailInspectorPanel> createState() =>
      _MovieDetailInspectorPanelState();
}

class _MovieDetailInspectorPanelState
    extends ConsumerState<MovieDetailInspectorPanel> {
  MovieDetailReview get _reviewController =>
      ref.read(movieDetailReviewProvider(widget.movieNumber).notifier);
  MovieDetailThumbnail get _thumbnailController => ref.read(
    movieDetailThumbnailProvider(widget.selectedMedia?.mediaId).notifier,
  );
  MovieDetailThumbnailState get _thumbnailState =>
      ref.read(movieDetailThumbnailProvider(widget.selectedMedia?.mediaId));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (widget.pane) {
        case MovieDetailInspectorPane.review:
          unawaited(_reviewController.loadInitial());
        case MovieDetailInspectorPane.magnetSearch:
          break;
        case MovieDetailInspectorPane.thumbnail:
          unawaited(_thumbnailController.loadIfNeeded());
      }
    });
  }

  Future<void> _showThumbnailActions(int index, Offset globalPosition) async {
    final thumbnails = _thumbnailState.thumbnails;
    if (index < 0 || index >= thumbnails.length) return;
    final thumbnail = thumbnails[index];
    final point = await findMediaPointForThumbnail(
      ref: ref,
      thumbnail: thumbnail,
    );
    if (!mounted) return;
    final action = await showAppActionMenu<AppImageActionType>(
      context: context,
      globalPosition: globalPosition,
      items: buildImageActionMenuItems(
        buildMediaThumbnailActionDescriptors(
          l10n: AppLocalizations.of(context),
          showSearchSimilar: ref.read(imageSearchEnabledProvider),
          thumbnail: thumbnail,
          point: point,
          canSearchSimilar: widget.onSearchSimilar != null,
          canPlay: widget.onPlay != null,
        ),
      ),
    );
    if (!mounted || action == null) return;
    await _handleThumbnailAction(thumbnail, action, point);
  }

  Future<void> _handleCreateClip() async {
    final start = _thumbnailState.clipStartThumbnail;
    final end = _thumbnailState.clipEndThumbnail;
    if (start == null || end == null || start.mediaId <= 0) return;
    final created = await showCreateClipDialog(
      context,
      mediaId: start.mediaId,
      movieNumber: widget.movieNumber,
      startThumbnailId: start.thumbnailId,
      endThumbnailId: end.thumbnailId,
      startSeconds: start.offsetSeconds,
      endSeconds: end.offsetSeconds,
    );
    if (!mounted || created == null) return;
    showToast(
      AppLocalizations.of(context).movieWidgetClipCreated,
      tone: AppToastTone.success,
    );
    _thumbnailController.toggleClipSelectionMode();
  }

  Future<void> _handleThumbnailAction(
    MovieMediaThumbnailDto thumbnail,
    AppImageActionType action,
    MediaPointDto? point,
  ) {
    final fileName =
        'movie_thumbnail_${widget.movieNumber}_${thumbnail.thumbnailId}.webp';
    final imageUrl = thumbnail.image.origin;
    return handleMediaThumbnailAction(
      context: context,
      ref: ref,
      thumbnail: thumbnail,
      action: action,
      point: point,
      fileName: fileName,
      onSearchSimilar: widget.onSearchSimilar == null
          ? null
          : () async {
              Navigator.of(context).pop();
              await Future<void>.microtask(
                () => widget.onSearchSimilar!(thumbnail, imageUrl, fileName),
              );
            },
      onPlay: widget.onPlay == null
          ? null
          : () async {
              Navigator.of(context).pop();
              await Future<void>.microtask(() => widget.onPlay!(thumbnail));
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = switch (widget.pane) {
      MovieDetailInspectorPane.review => l10n.movieWidgetReview,
      MovieDetailInspectorPane.magnetSearch => l10n.movieWidgetMagnetSearch,
      MovieDetailInspectorPane.thumbnail => l10n.movieWidgetThumbnail,
    };
    final content = switch (widget.pane) {
      MovieDetailInspectorPane.review => _MovieDetailReviewTab(
        movieNumber: widget.movieNumber,
        movieTitle: widget.movieTitle,
        movieCoverUrl: widget.movieCoverUrl,
        onSearchSelection: widget.onSearchSelection,
      ),
      MovieDetailInspectorPane.magnetSearch => MovieMagnetSearchPanel(
        movieNumber: widget.movieNumber,
      ),
      MovieDetailInspectorPane.thumbnail => MediaThumbnailTab(
        mediaId: widget.selectedMedia?.mediaId,
        thumbnailPreviewPresentation: widget.thumbnailPreviewPresentation,
        onThumbnailMenuRequested: _showThumbnailActions,
        onCreateClip: _handleCreateClip,
      ),
    };
    return Column(
      key: const Key('movie-detail-inspector-panel'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            end: context.appComponentTokens.buttonHeightMd,
          ),
          child: Text(
            title,
            key: const Key('movie-detail-inspector-title'),
            style: context.appText.subtitle,
          ),
        ),
        SizedBox(height: context.appSpacing.md),
        Expanded(child: content),
      ],
    );
  }
}

class _MovieDetailReviewTab extends ConsumerStatefulWidget {
  const _MovieDetailReviewTab({
    required this.movieNumber,
    this.movieTitle,
    this.movieCoverUrl,
    this.onSearchSelection,
  });

  final String movieNumber;
  final String? movieTitle;
  final String? movieCoverUrl;
  final ValueChanged<String>? onSearchSelection;

  @override
  ConsumerState<_MovieDetailReviewTab> createState() =>
      _MovieDetailReviewTabState();
}

class _MovieDetailReviewTabState extends ConsumerState<_MovieDetailReviewTab> {
  final ScrollController _scrollController = ScrollController();

  MovieDetailReview get _controller =>
      ref.read(movieDetailReviewProvider(widget.movieNumber).notifier);
  MovieDetailReviewState get _state =>
      ref.read(movieDetailReviewProvider(widget.movieNumber));

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handleSortChange(MovieReviewSort sort) {
    if (_state.sort == sort) return;
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    unawaited(_controller.setSort(sort));
  }

  Future<void> _addDownloadFromReview(DownloadSourceLink link) async {
    final result = await showManualDownloadDialog(
      context,
      prefill: ManualDownloadPrefill(
        sourceUri: link.uri,
        sourceKind: link.kind,
        movieNumber: widget.movieNumber,
        movieTitle: widget.movieTitle,
        movieCoverUrl: widget.movieCoverUrl,
      ),
    );
    if (result == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    showToast(
      result.response.created
          ? l10n.movieWidgetDownloadSubmitted(result.clientName)
          : l10n.movieWidgetDownloadTaskExists,
      tone: result.response.created ? AppToastTone.success : AppToastTone.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(movieDetailReviewProvider(widget.movieNumber));
    return Padding(
      padding: EdgeInsets.only(
        top: context.appSpacing.sm,
        bottom: context.appSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: context.appSpacing.xs,
            runSpacing: context.appSpacing.xs,
            children: [
              for (final sort in MovieReviewSort.values)
                AppTextButton(
                  key: Key('movie-detail-review-sort-${sort.apiValue}'),
                  label: sort.labelWith(l10n),
                  size: AppTextButtonSize.xSmall,
                  isSelected: state.sort == sort,
                  selectedStyle: AppTextButtonSelectedStyle.plain,
                  onPressed: () => _handleSortChange(sort),
                ),
            ],
          ),
          if (state.filterUpdate.hasFailed)
            AppInlineErrorBanner(
              message:
                  state.filterUpdate.errorMessage ??
                  l10n.baseFilterUpdateFailedMessage,
              onRetry: _controller.retrySort,
            ),
          SizedBox(height: context.appSpacing.sm),
          Expanded(
            child: AppFilterResultLoadingOverlay(
              surfaceColor: context.appColors.surfaceCard,
              isLoading: state.filterUpdate.isLoading,
              hasPreviousItems: state.items.isNotEmpty,
              child: _buildContent(context, state),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, MovieDetailReviewState state) {
    if (state.filterUpdate.hasFailed && state.items.isEmpty) {
      return const SizedBox.shrink();
    }
    if (state.shouldShowInitialSkeleton) {
      return const _MovieDetailReviewLoadingList();
    }
    if (state.initialErrorMessage != null && state.items.isEmpty) {
      return AppErrorState(
        title: AppLocalizations.of(context).baseActionFailed,
        message: state.initialErrorMessage!,
        retryKey: const Key('movie-detail-review-retry-button'),
        onRetry: _controller.loadInitial,
        variant: AppStatePanelVariant.section,
      );
    }
    if (state.items.isEmpty) {
      return Center(
        child: AppEmptyState.section(
          message: AppLocalizations.of(context).movieWidgetNoReviews,
        ),
      );
    }

    return AppBottomDrawerScrollRegion(
      controller: _scrollController,
      enabled: AppAdaptiveModalShellScope.maybeIsDrawer(context),
      builder: (context, controller) => AppSelectableTextScrollConfiguration(
        child: AppPagedLoadMoreScope(
          canLoadMore: () => _state.canAutoLoadMore,
          onLoadMore: _controller.loadMore,
          child: ListView.separated(
            controller: controller,
            key: const Key('movie-detail-review-list'),
            itemCount: state.items.length + 1,
            separatorBuilder: (context, index) =>
                SizedBox(height: context.appSpacing.sm),
            itemBuilder: (context, index) {
              if (index < state.items.length) {
                return _MovieDetailReviewCard(
                  review: state.items[index],
                  onAddDownload: _addDownloadFromReview,
                  onSearchSelection: widget.onSearchSelection,
                );
              }
              return _buildFooter(context, state);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, MovieDetailReviewState state) {
    if (state.isLoadingMore) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: context.appSpacing.sm),
        child: const Center(
          child: AppInlineSpinner(
            key: Key('movie-detail-review-load-more-progress'),
          ),
        ),
      );
    }
    if (state.loadMoreErrorMessage != null) {
      return AppErrorState.inline(
        key: const Key('movie-detail-review-load-more-error'),
        message: state.loadMoreErrorMessage!,
        retryLabel: AppLocalizations.of(context).movieWidgetRetryLoadMore,
        retryKey: const Key('movie-detail-review-load-more-retry-button'),
        onRetry: _controller.loadMore,
      );
    }
    return const SizedBox.shrink();
  }
}

class _MovieDetailReviewCard extends StatelessWidget {
  const _MovieDetailReviewCard({
    required this.review,
    this.onAddDownload,
    this.onSearchSelection,
  });

  final MovieReviewDto review;
  final ValueChanged<DownloadSourceLink>? onAddDownload;
  final ValueChanged<String>? onSearchSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reviewDate = review.createdAt == null
        ? '--/--/--'
        : formatAppDate(review.createdAt!);
    final links = onAddDownload == null
        ? const <DownloadSourceLink>[]
        : extractDownloadLinks(review.content);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.appSpacing.md),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: context.appSpacing.xs,
            runSpacing: context.appSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                review.username.trim().isEmpty
                    ? l10n.movieWidgetAnonymousUser
                    : review.username,
                style: context.appText.bodySoft,
              ),
              Text(reviewDate, style: context.appText.caption),
              _iconStat(
                context,
                Icons.star_rounded,
                context.appColors.movieDetailScoreIcon,
                '${review.score}',
              ),
              _iconStat(
                context,
                Icons.thumb_up_alt_rounded,
                context.appColors.movieCardPlayableBadgeBackground,
                formatAppCount(review.likeCount),
              ),
            ],
          ),
          SizedBox(height: context.appSpacing.xs),
          SelectableText(
            review.content.trim().isEmpty
                ? l10n.movieWidgetNoReviewContent
                : review.content,
            key: const Key('movie-detail-review-content'),
            style: context.appText.bodySoft,
            contextMenuBuilder: (context, editableTextState) {
              final editingValue = editableTextState.textEditingValue;
              final selectedText = editingValue.selection
                  .textInside(editingValue.text)
                  .trim();
              final buttonItems = editableTextState.contextMenuButtonItems;
              if (onSearchSelection != null &&
                  review.content.trim().isNotEmpty &&
                  selectedText.isNotEmpty) {
                buttonItems.insert(
                  0,
                  ContextMenuButtonItem(
                    label: AppLocalizations.of(
                      context,
                    ).movieWidgetSearchMovieNumber,
                    onPressed: () {
                      editableTextState.hideToolbar();
                      onSearchSelection!(selectedText);
                    },
                  ),
                );
              }
              return AdaptiveTextSelectionToolbar.buttonItems(
                anchors: editableTextState.contextMenuAnchors,
                buttonItems: buttonItems,
              );
            },
          ),
          if (links.isNotEmpty) ...[
            SizedBox(height: context.appSpacing.sm),
            Wrap(
              spacing: context.appSpacing.xs,
              runSpacing: context.appSpacing.xs,
              children: [
                for (var linkIndex = 0; linkIndex < links.length; linkIndex++)
                  AppTextButton(
                    key: Key(
                      'movie-detail-review-add-download-${review.id}-$linkIndex',
                    ),
                    label: links.length == 1
                        ? l10n.movieWidgetAddDownload
                        : l10n.movieWidgetAddDownloadIndexed(linkIndex + 1),
                    icon: const Icon(Icons.download_rounded),
                    size: AppTextButtonSize.xSmall,
                    emphasis: AppTextButtonEmphasis.accent,
                    onPressed: () => onAddDownload!(links[linkIndex]),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _iconStat(
    BuildContext context,
    IconData icon,
    Color color,
    String text,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: context.appComponentTokens.iconSizeXs, color: color),
        SizedBox(width: context.appSpacing.xs),
        Text(text, style: context.appText.captionMuted),
      ],
    );
  }
}

class _MovieDetailReviewLoadingList extends StatelessWidget {
  const _MovieDetailReviewLoadingList();

  static const int _minimumSkeletonCount = 3;
  static const double _skeletonLineHeight = 12;
  static const int _skeletonLineCount = 3;
  static const int _internalGapCount = 2;

  int _resolveSkeletonCount(BuildContext context, BoxConstraints constraints) {
    final availableHeight = constraints.maxHeight;
    if (!availableHeight.isFinite) return _minimumSkeletonCount;
    final spacing = context.appSpacing;
    final itemHeight =
        (spacing.md * 2) +
        (_skeletonLineHeight * _skeletonLineCount) +
        (spacing.xs * _internalGapCount);
    final separatorHeight = spacing.sm;
    final estimatedCount =
        ((availableHeight + separatorHeight) / (itemHeight + separatorHeight))
            .ceil();
    return math.max(_minimumSkeletonCount, estimatedCount);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemCount = _resolveSkeletonCount(context, constraints);
        final placeholders = movieReviewPlaceholders(count: itemCount);
        return AppSkeletonizer(
          enabled: true,
          child: ListView.separated(
            itemCount: itemCount,
            separatorBuilder: (context, index) =>
                SizedBox(height: context.appSpacing.sm),
            itemBuilder: (context, index) => KeyedSubtree(
              key: Key('movie-detail-review-skeleton-$index'),
              child: _MovieDetailReviewCard(review: placeholders[index]),
            ),
          ),
        );
      },
    );
  }
}
