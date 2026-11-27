import 'dart:async';

import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_tile.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/layout/grids/staggered_layout.dart';

export 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_tile.dart'
    show
        kMoviePlayerThumbnailDecodeLongEdge,
        resolveAdaptiveThumbnailFit,
        resolveMoviePlayerThumbnailAspectRatio,
        resolveMoviePlayerThumbnailDecodeHint;

/// 缩略图网格布局：`uniform16x9`（统一 16:9，竖图自适应 contain）或 `staggered`（瀑布流）。
enum ThumbnailGridLayout { uniform16x9, staggered }

class MovieMediaThumbnailGrid extends StatefulWidget {
  const MovieMediaThumbnailGrid({
    super.key,
    required this.thumbnails,
    required this.isLoading,
    required this.errorMessage,
    required this.columns,
    required this.activeIndex,
    required this.isScrollLocked,
    required this.onThumbnailTap,
    required this.onRetry,
    this.onThumbnailMenuRequested,
    this.clipStartIndex,
    this.clipEndIndex,
    this.keyPrefix = 'movie-media',
    this.layout = ThumbnailGridLayout.uniform16x9,
    this.spacing,
  });

  final List<MovieMediaThumbnailDto> thumbnails;
  final bool isLoading;
  final String? errorMessage;
  final int columns;
  final int? activeIndex;
  final bool isScrollLocked;
  final int? clipStartIndex;
  final int? clipEndIndex;
  final ValueChanged<int> onThumbnailTap;
  final VoidCallback onRetry;
  final void Function(int index, Offset globalPosition)?
  onThumbnailMenuRequested;
  final String keyPrefix;
  final ThumbnailGridLayout layout;
  final double? spacing;

  @override
  State<MovieMediaThumbnailGrid> createState() =>
      _MovieMediaThumbnailGridState();
}

class _MovieMediaThumbnailGridState extends State<MovieMediaThumbnailGrid> {
  static const Duration _autoScrollThrottleDuration = Duration(
    milliseconds: 180,
  );
  static const int _visibleRowBuffer = 2;

  double get _gridSpacing => widget.spacing ?? context.appSpacing.sm;

  final ScrollController _scrollController = ScrollController();
  Timer? _autoScrollThrottleTimer;
  bool _hasPendingAutoScroll = false;
  bool _hasPendingVisibleRangeRefresh = false;
  Size? _lastGridLayoutSize;
  int? _visibleStartIndex;
  int? _visibleEndIndex;
  final Set<int> _renderedImageIndices = <int>{};
  StaggeredLayoutResult? _staggeredLayout;
  double? _staggeredLayoutWidth;
  final Set<int> _staggeredVisibleIndices = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshVisibleRange();
    });
    if (widget.isScrollLocked) {
      _scheduleScrollToActive(immediate: true);
    }
  }

  @override
  void dispose() {
    _autoScrollThrottleTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MovieMediaThumbnailGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRenderedImageCache(oldWidget);
    if (oldWidget.thumbnails.length != widget.thumbnails.length ||
        oldWidget.columns != widget.columns ||
        oldWidget.layout != widget.layout ||
        oldWidget.spacing != widget.spacing) {
      _staggeredLayout = null;
      _staggeredLayoutWidth = null;
      _scheduleVisibleRangeRefreshAfterLayout();
    }
    if (oldWidget.isScrollLocked && !widget.isScrollLocked) {
      _cancelAutoScrollThrottle();
    }
    if (widget.isScrollLocked && _shouldAutoScroll(oldWidget)) {
      _scheduleScrollToActive(
        immediate:
            !oldWidget.isScrollLocked ||
            oldWidget.columns != widget.columns ||
            oldWidget.thumbnails.length != widget.thumbnails.length,
      );
    }
  }

  bool _shouldAutoScroll(MovieMediaThumbnailGrid oldWidget) {
    return oldWidget.activeIndex != widget.activeIndex ||
        oldWidget.columns != widget.columns ||
        oldWidget.isScrollLocked != widget.isScrollLocked ||
        oldWidget.thumbnails.length != widget.thumbnails.length;
  }

  void _syncRenderedImageCache(MovieMediaThumbnailGrid oldWidget) {
    if (widget.thumbnails.isEmpty || _didThumbnailDatasetChange(oldWidget)) {
      _renderedImageIndices.clear();
      return;
    }
    _renderedImageIndices.removeWhere(
      (index) => index >= widget.thumbnails.length,
    );
  }

  bool _didThumbnailDatasetChange(MovieMediaThumbnailGrid oldWidget) {
    final oldItems = oldWidget.thumbnails;
    final nextItems = widget.thumbnails;
    if (oldItems.length != nextItems.length) return true;
    for (var i = 0; i < nextItems.length; i++) {
      final a = oldItems[i];
      final b = nextItems[i];
      if (a.thumbnailId != b.thumbnailId ||
          a.mediaId != b.mediaId ||
          a.offsetSeconds != b.offsetSeconds ||
          a.image.origin != b.image.origin ||
          a.width != b.width ||
          a.height != b.height) {
        return true;
      }
    }
    return false;
  }

  void _scheduleScrollToActive({required bool immediate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isScrollLocked) return;
      if (immediate) {
        _cancelAutoScrollThrottle();
        _scrollToActive();
        return;
      }
      if (_autoScrollThrottleTimer == null) {
        _scrollToActive();
        _startAutoScrollThrottleWindow();
        return;
      }
      _hasPendingAutoScroll = true;
    });
  }

  void _startAutoScrollThrottleWindow() {
    _autoScrollThrottleTimer?.cancel();
    _autoScrollThrottleTimer = Timer(_autoScrollThrottleDuration, () {
      if (!mounted) return;
      if (!_hasPendingAutoScroll || !widget.isScrollLocked) {
        _autoScrollThrottleTimer = null;
        _hasPendingAutoScroll = false;
        return;
      }
      _hasPendingAutoScroll = false;
      _scrollToActive();
      _startAutoScrollThrottleWindow();
    });
  }

  void _cancelAutoScrollThrottle() {
    _autoScrollThrottleTimer?.cancel();
    _autoScrollThrottleTimer = null;
    _hasPendingAutoScroll = false;
  }

  void _scrollToActive() {
    if (!widget.isScrollLocked) return;
    if (!_scrollController.hasClients) {
      _scheduleScrollToActive(immediate: true);
      return;
    }
    final activeIndex = widget.activeIndex;
    if (activeIndex == null ||
        activeIndex < 0 ||
        activeIndex >= widget.thumbnails.length) {
      return;
    }
    final gridSize = context.size;
    if (gridSize == null) {
      _scheduleScrollToActive(immediate: true);
      return;
    }

    final spacing = _gridSpacing;
    final viewportDimension = _scrollController.position.viewportDimension;
    final double centeredOffset;
    if (widget.layout == ThumbnailGridLayout.staggered) {
      final layout = _ensureStaggeredLayout(gridSize.width, spacing);
      if (layout == null || activeIndex >= layout.tiles.length) return;
      final tile = layout.tiles[activeIndex];
      centeredOffset = tile.topOffset + tile.height / 2 - viewportDimension / 2;
    } else {
      final aspectRatio =
          context.appComponentTokens.moviePlayerThumbnailAspectRatio;
      final tileWidth =
          (gridSize.width - spacing * (widget.columns - 1)) / widget.columns;
      final tileHeight = tileWidth / aspectRatio;
      final rowIndex = activeIndex ~/ widget.columns;
      centeredOffset =
          rowIndex * (tileHeight + spacing) -
          (viewportDimension - tileHeight) / 2;
    }

    final targetOffset = centeredOffset.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    final distance = (_scrollController.offset - targetOffset).abs();
    if (distance < 1) return;

    if (distance > viewportDimension) {
      _scrollController.jumpTo(targetOffset);
      _refreshVisibleRange();
      return;
    }
    _scrollController
        .animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (mounted) _refreshVisibleRange();
        });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (widget.thumbnails.isEmpty ||
        widget.isScrollLocked ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollUpdateNotification ||
        notification is ScrollStartNotification ||
        notification is ScrollEndNotification ||
        notification is UserScrollNotification ||
        notification is OverscrollNotification) {
      _refreshVisibleRange(metrics: notification.metrics);
    }
    return false;
  }

  void _scheduleVisibleRangeRefreshIfLayoutChanged(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth ||
        !constraints.hasBoundedHeight ||
        constraints.maxWidth <= 0 ||
        constraints.maxHeight <= 0) {
      return;
    }
    final nextSize = Size(constraints.maxWidth, constraints.maxHeight);
    if (_lastGridLayoutSize == nextSize) return;
    _lastGridLayoutSize = nextSize;
    _scheduleVisibleRangeRefreshAfterLayout();
  }

  void _scheduleVisibleRangeRefreshAfterLayout() {
    if (_hasPendingVisibleRangeRefresh) return;
    _hasPendingVisibleRangeRefresh = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _hasPendingVisibleRangeRefresh = false;
      _refreshVisibleRange();
    });
  }

  void _refreshVisibleRange({ScrollMetrics? metrics}) {
    if (_updateVisibleIndexRange(metrics: metrics) && mounted) {
      setState(() {});
    }
  }

  bool _updateVisibleIndexRange({ScrollMetrics? metrics}) {
    if (widget.thumbnails.isEmpty) {
      final changed =
          _visibleStartIndex != null ||
          _visibleEndIndex != null ||
          _staggeredVisibleIndices.isNotEmpty;
      _visibleStartIndex = null;
      _visibleEndIndex = null;
      _staggeredVisibleIndices.clear();
      _renderedImageIndices.clear();
      return changed;
    }

    final effectiveMetrics =
        metrics ??
        (_scrollController.hasClients ? _scrollController.position : null);
    final gridSize = context.size;
    if (effectiveMetrics == null || gridSize == null) return false;

    final spacing = _gridSpacing;
    final viewportDimension = effectiveMetrics.viewportDimension;
    final offset = effectiveMetrics.pixels.clamp(
      effectiveMetrics.minScrollExtent,
      effectiveMetrics.maxScrollExtent,
    );

    if (widget.layout == ThumbnailGridLayout.staggered) {
      final layout = _ensureStaggeredLayout(gridSize.width, spacing);
      if (layout == null) return false;
      final averageTileHeight = layout.tiles.isEmpty
          ? 0.0
          : layout.tiles.map((t) => t.height).reduce((a, b) => a + b) /
                layout.tiles.length;
      final buffer = (averageTileHeight + spacing) * _visibleRowBuffer;
      final from = offset - buffer;
      final to = offset + viewportDimension + buffer;
      final nextVisible = <int>{
        for (var i = 0; i < layout.tiles.length; i++)
          if (layout.tiles[i].bottomOffset >= from &&
              layout.tiles[i].topOffset <= to)
            i,
      };
      final changed =
          nextVisible.length != _staggeredVisibleIndices.length ||
          !nextVisible.containsAll(_staggeredVisibleIndices);
      _staggeredVisibleIndices
        ..clear()
        ..addAll(nextVisible);
      return changed;
    }

    final aspectRatio =
        context.appComponentTokens.moviePlayerThumbnailAspectRatio;
    final tileWidth =
        (gridSize.width - spacing * (widget.columns - 1)) / widget.columns;
    final rowExtent = tileWidth / aspectRatio + spacing;
    final startRow = (offset / rowExtent).floor();
    final endRow =
        ((offset + viewportDimension) / rowExtent).ceil().clamp(1, 1 << 20) - 1;
    final nextStart =
        (startRow - _visibleRowBuffer).clamp(0, 1 << 20) * widget.columns;
    final nextEnd = (((endRow + _visibleRowBuffer + 1) * widget.columns) - 1)
        .clamp(0, widget.thumbnails.length - 1);
    final changed =
        _visibleStartIndex != nextStart || _visibleEndIndex != nextEnd;
    _visibleStartIndex = nextStart;
    _visibleEndIndex = nextEnd;
    return changed;
  }

  StaggeredLayoutResult? _ensureStaggeredLayout(
    double gridWidth,
    double spacing,
  ) {
    if (gridWidth <= 0 || widget.thumbnails.isEmpty) return null;
    final cached = _staggeredLayout;
    if (cached != null &&
        cached.tiles.length == widget.thumbnails.length &&
        _staggeredLayoutWidth == gridWidth) {
      return cached;
    }
    final result = computeStaggeredLayout(
      crossAxisCount: widget.columns,
      availableWidth: gridWidth,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      items: widget.thumbnails
          .map((t) => (width: t.width, height: t.height))
          .toList(growable: false),
    );
    _staggeredLayout = result;
    _staggeredLayoutWidth = gridWidth;
    return result;
  }

  bool _shouldBuildImageForIndex(int index) {
    if (_renderedImageIndices.contains(index)) return true;
    final isVisible = widget.layout == ThumbnailGridLayout.staggered
        ? (_staggeredVisibleIndices.isEmpty && _staggeredLayout == null) ||
              _staggeredVisibleIndices.contains(index)
        : _visibleStartIndex == null ||
              _visibleEndIndex == null ||
              (index >= _visibleStartIndex! && index <= _visibleEndIndex!);
    if (!isVisible) return false;
    _renderedImageIndices.add(index);
    return true;
  }

  bool _isWithinClipBand(int index) {
    final start = widget.clipStartIndex;
    final end = widget.clipEndIndex;
    if (start == null || end == null) return false;
    return index >= (start < end ? start : end) &&
        index <= (start < end ? end : start);
  }

  Widget _buildTile(int index, {required bool useAdaptiveFit}) {
    final menuHandler = widget.onThumbnailMenuRequested;
    return MovieMediaThumbnailTile(
      index: index,
      thumbnail: widget.thumbnails[index],
      keyPrefix: widget.keyPrefix,
      useAdaptiveFit: useAdaptiveFit,
      shouldBuildImage: _shouldBuildImageForIndex(index),
      isActive: widget.activeIndex == index,
      isClipStart: widget.clipStartIndex == index,
      isClipEnd: widget.clipEndIndex == index,
      isInClipBand: _isWithinClipBand(index),
      onTap: () => widget.onThumbnailTap(index),
      onMenuRequested: menuHandler == null
          ? null
          : (pos) => menuHandler(index, pos),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.isLoading) {
      return MovieMediaThumbnailGridSkeleton(
        columns: widget.columns,
        keyPrefix: widget.keyPrefix,
        spacing: _gridSpacing,
      );
    }
    if (widget.errorMessage != null) {
      return AppErrorState(
        key: Key('${widget.keyPrefix}-thumbnail-error'),
        title: l10n.widgetMediaThumbnailLoadFailedTitle,
        icon: Icons.broken_image_outlined,
        message: widget.errorMessage!,
        onRetry: widget.onRetry,
        retryKey: Key('${widget.keyPrefix}-thumbnail-retry'),
      );
    }
    if (widget.thumbnails.isEmpty) {
      return Center(
        child: AppEmptyState(
          message: l10n.widgetMediaThumbnailEmpty,
          onRetry: widget.onRetry,
          retryLabel: l10n.widgetMediaThumbnailReload,
          retryKey: Key('${widget.keyPrefix}-thumbnail-empty-reload'),
        ),
      );
    }

    final physics = widget.isScrollLocked
        ? const NeverScrollableScrollPhysics()
        : const ClampingScrollPhysics();
    final spacing = _gridSpacing;
    final gridKey = Key('${widget.keyPrefix}-thumbnail-grid');

    return LayoutBuilder(
      builder: (context, constraints) {
        _scheduleVisibleRangeRefreshIfLayoutChanged(constraints);
        return NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: widget.layout == ThumbnailGridLayout.staggered
              ? CustomScrollView(
                  key: gridKey,
                  controller: _scrollController,
                  cacheExtent: 500,
                  physics: physics,
                  slivers: [
                    SliverMasonryGrid.count(
                      crossAxisCount: widget.columns,
                      mainAxisSpacing: spacing,
                      crossAxisSpacing: spacing,
                      childCount: widget.thumbnails.length,
                      itemBuilder: (context, index) {
                        final t = widget.thumbnails[index];
                        final aspect =
                            (t.width != null &&
                                t.height != null &&
                                t.width! > 0 &&
                                t.height! > 0)
                            ? t.width! / t.height!
                            : kStaggeredFallbackAspect;
                        return AspectRatio(
                          aspectRatio: aspect,
                          child: _buildTile(index, useAdaptiveFit: false),
                        );
                      },
                    ),
                  ],
                )
              : GridView.builder(
                  key: gridKey,
                  controller: _scrollController,
                  cacheExtent: 500,
                  physics: physics,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: widget.columns,
                    crossAxisSpacing: spacing,
                    mainAxisSpacing: spacing,
                    childAspectRatio: context
                        .appComponentTokens
                        .moviePlayerThumbnailAspectRatio,
                  ),
                  itemCount: widget.thumbnails.length,
                  itemBuilder: (context, index) =>
                      _buildTile(index, useAdaptiveFit: true),
                ),
        );
      },
    );
  }
}
