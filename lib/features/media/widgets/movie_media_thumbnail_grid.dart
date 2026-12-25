import 'dart:async';

import 'package:flutter/gestures.dart';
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
    this.markedThumbnailIds = const <int>{},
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
  final Set<int> markedThumbnailIds;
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
  static const Duration _manualBrowseHoldDuration = Duration(seconds: 4);
  static const double _gridCacheExtent = 240;

  ThumbnailSectionState get _state => widget.state;
  List<MovieMediaThumbnailDto> get _thumbnails => _state.thumbnails;
  int? get _activeIndex => _state.activeIndex;
  bool get _isScrollLocked => _state.isScrollLocked;
  double get _gridSpacing => widget.spacing ?? context.appSpacing.sm;

  final ScrollController _scrollController = ScrollController();
  Timer? _autoScrollThrottleTimer;
  Timer? _manualBrowseHoldTimer;
  bool _hasPendingAutoScroll = false;
  StaggeredLayoutResult? _staggeredLayout;
  double? _staggeredLayoutWidth;

  @override
  void initState() {
    super.initState();
    if (_isScrollLocked) {
      _scheduleScrollToActive(immediate: true);
    }
  }

  @override
  void dispose() {
    _autoScrollThrottleTimer?.cancel();
    _manualBrowseHoldTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MovieMediaThumbnailGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.thumbnails.length != _thumbnails.length ||
        oldWidget.columns != widget.columns ||
        oldWidget.layout != widget.layout ||
        oldWidget.spacing != widget.spacing) {
      _staggeredLayout = null;
      _staggeredLayoutWidth = null;
    }
    if (!oldWidget.state.isScrollLocked && _isScrollLocked) {
      _clearManualBrowseHold();
    } else if (oldWidget.state.isScrollLocked && !_isScrollLocked) {
      _clearManualBrowseHold();
      _cancelAutoScrollThrottle();
    }
    if (_isScrollLocked &&
        _shouldAutoScroll(oldWidget) &&
        !_isHoldingForManualBrowse) {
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

  bool get _isHoldingForManualBrowse =>
      _manualBrowseHoldTimer?.isActive ?? false;

  void _recordManualBrowseScroll() {
    if (!_isScrollLocked) return;
    _cancelAutoScrollThrottle();
    _manualBrowseHoldTimer?.cancel();
    _manualBrowseHoldTimer = Timer(_manualBrowseHoldDuration, () {
      _manualBrowseHoldTimer = null;
      if (mounted && _isScrollLocked) {
        _scrollToActive();
      }
    });
  }

  void _clearManualBrowseHold() {
    _manualBrowseHoldTimer?.cancel();
    _manualBrowseHoldTimer = null;
  }

  void _scheduleScrollToActive({required bool immediate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isScrollLocked || _isHoldingForManualBrowse) return;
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
      if (!_hasPendingAutoScroll ||
          !_isScrollLocked ||
          _isHoldingForManualBrowse) {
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
    if (!_isScrollLocked || _isHoldingForManualBrowse) return;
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
      return;
    }
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!_isScrollLocked || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if ((notification is ScrollStartNotification &&
            notification.dragDetails != null) ||
        (notification is ScrollUpdateNotification &&
            notification.dragDetails != null)) {
      _recordManualBrowseScroll();
    }
    return false;
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (_isScrollLocked &&
        event is PointerScrollEvent &&
        event.scrollDelta.dy != 0) {
      _recordManualBrowseScroll();
    }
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
      isActive: _activeIndex == index,
      isClipStart: widget.clipStartIndex == index,
      isClipEnd: widget.clipEndIndex == index,
      isInClipBand: _isWithinClipBand(index),
      isMarked: _state.markedThumbnailIds.contains(
        _thumbnails[index].thumbnailId,
      ),
      onTap: () {
        _clearManualBrowseHold();
        widget.onThumbnailTap(index);
      },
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

    const physics = ClampingScrollPhysics();
    final spacing = _gridSpacing;
    final Widget scrollView = widget.layout == ThumbnailGridLayout.staggered
        ? CustomScrollView(
            controller: _scrollController,
            cacheExtent: _gridCacheExtent,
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
            cacheExtent: _gridCacheExtent,
            physics: physics,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: widget.columns,
              crossAxisSpacing: spacing,
              mainAxisSpacing: spacing,
              childAspectRatio:
                  context.appComponentTokens.moviePlayerThumbnailAspectRatio,
            ),
            itemCount: _thumbnails.length,
            itemBuilder: (context, index) =>
                _buildTile(index, useAdaptiveFit: true),
          );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _handlePointerSignal,
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: scrollView,
      ),
    );
  }
}
