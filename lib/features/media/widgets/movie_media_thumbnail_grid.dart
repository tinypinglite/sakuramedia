import 'dart:async';

import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/media/widgets/movie_media_thumbnail_tile.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';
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

/// 缩略图面板的展示数据与同步状态。
@immutable
class ThumbnailSectionState {
  const ThumbnailSectionState({
    required this.thumbnails,
    required this.isLoading,
    required this.errorMessage,
    required this.columns,
    this.usesAutoColumns = false,
    this.activeIndex,
    this.isScrollLocked = false,
    this.thumbnailGenerationState = MediaThumbnailGenerationState.unknown,
    this.isMediaValid = true,
  });

  final List<MovieMediaThumbnailDto> thumbnails;
  final bool isLoading;
  final String? errorMessage;
  final int? columns;
  final bool usesAutoColumns;
  final int? activeIndex;
  final bool isScrollLocked;
  final MediaThumbnailGenerationState thumbnailGenerationState;
  final bool isMediaValid;
}

class MovieMediaThumbnailGrid extends StatefulWidget {
  const MovieMediaThumbnailGrid({
    super.key,
    required this.state,
    required this.columns,
    required this.onThumbnailTap,
    this.onRetry,
    this.onThumbnailMenuRequested,
    this.clipStartIndex,
    this.clipEndIndex,
    this.layout = ThumbnailGridLayout.uniform16x9,
    this.spacing,
  });

  final ThumbnailSectionState state;
  final int columns;
  final int? clipStartIndex;
  final int? clipEndIndex;
  final ValueChanged<int> onThumbnailTap;
  final VoidCallback? onRetry;
  final void Function(int index, Offset globalPosition)?
  onThumbnailMenuRequested;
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

  ThumbnailSectionState get _state => widget.state;
  List<MovieMediaThumbnailDto> get _thumbnails => _state.thumbnails;
  int? get _activeIndex => _state.activeIndex;
  bool get _isScrollLocked => _state.isScrollLocked;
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
    if (_isScrollLocked) {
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
    if (oldWidget.state.thumbnails.length != _thumbnails.length ||
        oldWidget.columns != widget.columns ||
        oldWidget.layout != widget.layout ||
        oldWidget.spacing != widget.spacing) {
      _staggeredLayout = null;
      _staggeredLayoutWidth = null;
      _scheduleVisibleRangeRefreshAfterLayout();
    }
    if (oldWidget.state.isScrollLocked && !_isScrollLocked) {
      _cancelAutoScrollThrottle();
    }
    if (_isScrollLocked && _shouldAutoScroll(oldWidget)) {
      _scheduleScrollToActive(
        immediate:
            !oldWidget.state.isScrollLocked ||
            oldWidget.columns != widget.columns ||
            oldWidget.state.thumbnails.length != _thumbnails.length,
      );
    }
  }

  bool _shouldAutoScroll(MovieMediaThumbnailGrid oldWidget) {
    return oldWidget.state.activeIndex != _activeIndex ||
        oldWidget.columns != widget.columns ||
        oldWidget.state.isScrollLocked != _isScrollLocked ||
        oldWidget.state.thumbnails.length != _thumbnails.length;
  }

  void _syncRenderedImageCache(MovieMediaThumbnailGrid oldWidget) {
    if (_thumbnails.isEmpty || _didThumbnailDatasetChange(oldWidget)) {
      _renderedImageIndices.clear();
      return;
    }
    _renderedImageIndices.removeWhere((index) => index >= _thumbnails.length);
  }

  bool _didThumbnailDatasetChange(MovieMediaThumbnailGrid oldWidget) {
    final oldItems = oldWidget.state.thumbnails;
    final nextItems = _thumbnails;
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
      if (!mounted || !_isScrollLocked) return;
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
      if (!_hasPendingAutoScroll || !_isScrollLocked) {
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
    if (!_isScrollLocked) return;
    if (!_scrollController.hasClients) {
      _scheduleScrollToActive(immediate: true);
      return;
    }
    final activeIndex = _activeIndex;
    if (activeIndex == null ||
        activeIndex < 0 ||
        activeIndex >= _thumbnails.length) {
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
    if (_thumbnails.isEmpty ||
        _isScrollLocked ||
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
    if (_thumbnails.isEmpty) {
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
        .clamp(0, _thumbnails.length - 1);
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
    if (gridWidth <= 0 || _thumbnails.isEmpty) return null;
    final cached = _staggeredLayout;
    if (cached != null &&
        cached.tiles.length == _thumbnails.length &&
        _staggeredLayoutWidth == gridWidth) {
      return cached;
    }
    final result = computeStaggeredLayout(
      crossAxisCount: widget.columns,
      availableWidth: gridWidth,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      items: [for (final t in _thumbnails) (width: t.width, height: t.height)],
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
      thumbnail: _thumbnails[index],
      useAdaptiveFit: useAdaptiveFit,
      shouldBuildImage: _shouldBuildImageForIndex(index),
      isActive: _activeIndex == index,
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
    if (_state.isLoading) {
      return MovieMediaThumbnailGridSkeleton(
        columns: widget.columns,
        spacing: _gridSpacing,
      );
    }
    if (_state.errorMessage != null) {
      return AppErrorState(
        title: l10n.widgetMediaThumbnailLoadFailedTitle,
        icon: Icons.broken_image_outlined,
        message: _state.errorMessage!,
        onRetry: widget.onRetry,
      );
    }
    if (_thumbnails.isEmpty) {
      final emptyMessage = !_state.isMediaValid
          ? l10n.widgetMediaThumbnailEmptyInvalidMedia
          : switch (_state.thumbnailGenerationState) {
              MediaThumbnailGenerationState.terminal =>
                l10n.widgetMediaThumbnailEmptyFailed,
              MediaThumbnailGenerationState.retryWait =>
                l10n.widgetMediaThumbnailEmptyRetryWait,
              MediaThumbnailGenerationState.pending =>
                l10n.widgetMediaThumbnailEmptyPending,
              MediaThumbnailGenerationState.succeeded ||
              MediaThumbnailGenerationState.unknown =>
                l10n.widgetMediaThumbnailEmpty,
            };
      return Center(
        child: AppEmptyState(
          message: emptyMessage,
          onRetry: _state.isMediaValid ? widget.onRetry : null,
          retryLabel: l10n.widgetMediaThumbnailReload,
        ),
      );
    }

    final physics = _isScrollLocked
        ? const NeverScrollableScrollPhysics()
        : const ClampingScrollPhysics();
    final spacing = _gridSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        _scheduleVisibleRangeRefreshIfLayoutChanged(constraints);
        return NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: widget.layout == ThumbnailGridLayout.staggered
              ? CustomScrollView(
                  controller: _scrollController,
                  cacheExtent: 500,
                  physics: physics,
                  slivers: [
                    SliverMasonryGrid.count(
                      crossAxisCount: widget.columns,
                      mainAxisSpacing: spacing,
                      crossAxisSpacing: spacing,
                      childCount: _thumbnails.length,
                      itemBuilder: (context, index) {
                        final t = _thumbnails[index];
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
                  itemCount: _thumbnails.length,
                  itemBuilder: (context, index) =>
                      _buildTile(index, useAdaptiveFit: true),
                ),
        );
      },
    );
  }
}
