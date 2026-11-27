import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/grids/staggered_layout.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_mask.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

// 瀑布流布局工具已抽到 lib/widgets/base/layout/grids/staggered_layout.dart 共用，本文件 re-export 三符号
// 兼容历史 import 路径与单测；新代码请直接 import 公共模块。
export 'package:sakuramedia/widgets/base/layout/grids/staggered_layout.dart'
    show StaggeredLayoutResult, StaggeredTilePlacement, computeStaggeredLayout;

/// 缩略图网格的两种布局：
/// - [uniform16x9]：所有 tile 统一 16:9，竖图运行时回退 `BoxFit.contain` 两侧留底（历史行为）。
/// - [staggered]：按帧自带 `width`/`height` 排版的瀑布流，pornbox 合集连播页使用——同集内
///   tile 等高、集与集之间自然错落，混合横竖图无两侧留底。
enum ThumbnailGridLayout { uniform16x9, staggered }

/// pornbox 关键帧多为竖图；宽高比 < 此阈值时用 contain 完整展示，否则 cover 填满 tile。
/// 仅 [ThumbnailGridLayout.uniform16x9] 分支使用——瀑布流分支预先按真实比例切 tile，cover 即可。
const double _kAdaptiveFitAspectThreshold = 1.5;

/// 播放器缩略图统一按长边 512 个**物理像素**解码。
///
/// 这个值刻意不依赖 tile 的实际布局尺寸或设备 DPR：用户切换列数、拖动播放器
/// 分栏或调整窗口时，同一张图始终命中同一个 [ResizeImage] 缓存键，避免批量重复
/// 解码。横图按宽限制，竖图按高限制，使两种方向的像素面积都受控。
const int kMoviePlayerThumbnailDecodeLongEdge = 512;

/// 按图片真实宽高比（宽/高）选填充方式：竖/方图（< 1.5）用 contain 完整展示，
/// 横图（>= 1.5）用 cover 填满。测得前（null）或无效（<=0）回退 cover，等同原行为、不闪烁。
@visibleForTesting
BoxFit resolveAdaptiveThumbnailFit(double? aspectRatio) {
  if (aspectRatio == null || aspectRatio <= 0) {
    return BoxFit.cover;
  }
  return aspectRatio < _kAdaptiveFitAspectThreshold
      ? BoxFit.contain
      : BoxFit.cover;
}

/// 返回播放器缩略图稳定的解码尺寸提示。
///
/// 有效的宽高数据表明图片为竖图时，改用固定高，确保长边始终不超过
/// [kMoviePlayerThumbnailDecodeLongEdge]。缺尺寸时按横图回退，仍保持缓存键稳定；
/// 此时自适应 fit 会继续在图片就绪后测量真实比例。
@visibleForTesting
({int? width, int? height}) resolveMoviePlayerThumbnailDecodeHint({
  required int? imageWidth,
  required int? imageHeight,
}) {
  if (imageWidth != null &&
      imageHeight != null &&
      imageWidth > 0 &&
      imageHeight > imageWidth) {
    return (width: null, height: kMoviePlayerThumbnailDecodeLongEdge);
  }
  return (width: kMoviePlayerThumbnailDecodeLongEdge, height: null);
}

@visibleForTesting
double? resolveMoviePlayerThumbnailAspectRatio({
  required int? imageWidth,
  required int? imageHeight,
}) {
  if (imageWidth == null ||
      imageHeight == null ||
      imageWidth <= 0 ||
      imageHeight <= 0) {
    return null;
  }
  return imageWidth / imageHeight;
}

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

  /// 网格布局：默认走历史的统一 16:9；pornbox 合集连播页传 [ThumbnailGridLayout.staggered]
  /// 走瀑布流，按帧自带 w/h 排版。
  final ThumbnailGridLayout layout;

  /// 网格横纵间距；null 时用主题 `appSpacing.sm`。
  /// 播放器缩略图面板传 `appSpacing.xs` 收紧留白，详情页签保持默认。
  final double? spacing;

  @override
  State<MovieMediaThumbnailGrid> createState() =>
      _MovieMediaThumbnailGridState();
}

class _MovieMediaThumbnailGridState extends State<MovieMediaThumbnailGrid> {
  static const Duration _scrollIdleDuration = Duration(milliseconds: 100);
  static const Duration _autoScrollThrottleDuration = Duration(
    milliseconds: 180,
  );
  static const int _visibleRowBuffer = 2;

  /// 尺寸计算与真实布局共用同一间距：滚动跟随和可视范围估算不能按固定 8px 算，
  /// 否则面板传更小的间距时定位会有偏差。
  double get _gridSpacing => widget.spacing ?? context.appSpacing.sm;

  late final ScrollController _scrollController;
  Timer? _scrollIdleTimer;
  Timer? _autoScrollThrottleTimer;
  bool _isUserScrollInProgress = false;
  bool _hasPendingAutoScroll = false;
  bool _hasPendingVisibleRangeRefresh = false;
  Size? _lastGridLayoutSize;
  int? _visibleStartIndex;
  int? _visibleEndIndex;
  final Set<int> _renderedImageIndices = <int>{};

  /// 瀑布流分支：每 tile 归位（按当前 grid 宽 + 列数 + thumbnails 算出），随 layout 变化重算。
  StaggeredLayoutResult? _staggeredLayout;

  /// 算出 [_staggeredLayout] 时的 grid 宽度；宽度变化（分栏拖动 / 窗口缩放）即令缓存失效。
  double? _staggeredLayoutWidth;

  /// 瀑布流分支可视范围（不连续，故用 Set；uniform 分支继续走 start/end 双指针）。
  final Set<int> _staggeredVisibleIndices = <int>{};

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _markScrollSettled();
    });
    if (widget.isScrollLocked) {
      _scheduleScrollToActive(immediate: true);
    }
  }

  @override
  void dispose() {
    _scrollIdleTimer?.cancel();
    _autoScrollThrottleTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MovieMediaThumbnailGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRenderedImageCache(oldWidget);
    final shouldAutoScroll =
        widget.isScrollLocked && _shouldAutoScroll(oldWidget);
    if (oldWidget.thumbnails.length != widget.thumbnails.length ||
        oldWidget.columns != widget.columns ||
        oldWidget.layout != widget.layout ||
        oldWidget.spacing != widget.spacing) {
      // 瀑布流缓存的 layout 依赖 thumbnails/columns/layout 模式，任一变就失效重算。
      _staggeredLayout = null;
      _staggeredLayoutWidth = null;
      _scheduleVisibleRangeRefreshAfterLayout();
    }
    if (oldWidget.isScrollLocked && !widget.isScrollLocked) {
      _cancelAutoScrollThrottle();
    }
    if (shouldAutoScroll) {
      _scheduleScrollToActive(immediate: _shouldScrollImmediately(oldWidget));
    }
  }

  bool _shouldAutoScroll(MovieMediaThumbnailGrid oldWidget) {
    return oldWidget.activeIndex != widget.activeIndex ||
        oldWidget.columns != widget.columns ||
        oldWidget.isScrollLocked != widget.isScrollLocked ||
        oldWidget.thumbnails.length != widget.thumbnails.length;
  }

  bool _shouldScrollImmediately(MovieMediaThumbnailGrid oldWidget) {
    return !oldWidget.isScrollLocked && widget.isScrollLocked ||
        oldWidget.columns != widget.columns ||
        oldWidget.thumbnails.length != widget.thumbnails.length;
  }

  void _syncRenderedImageCache(MovieMediaThumbnailGrid oldWidget) {
    if (widget.thumbnails.isEmpty) {
      _renderedImageIndices.clear();
      return;
    }

    if (_didThumbnailDatasetChange(oldWidget)) {
      _renderedImageIndices.clear();
      return;
    }

    _renderedImageIndices.removeWhere(
      (index) => index >= widget.thumbnails.length,
    );
  }

  bool _didThumbnailDatasetChange(MovieMediaThumbnailGrid oldWidget) {
    final oldThumbnails = oldWidget.thumbnails;
    final nextThumbnails = widget.thumbnails;
    if (oldThumbnails.length != nextThumbnails.length) {
      return true;
    }

    for (var index = 0; index < nextThumbnails.length; index++) {
      final oldThumbnail = oldThumbnails[index];
      final nextThumbnail = nextThumbnails[index];
      if (oldThumbnail.thumbnailId != nextThumbnail.thumbnailId ||
          oldThumbnail.mediaId != nextThumbnail.mediaId ||
          oldThumbnail.offsetSeconds != nextThumbnail.offsetSeconds ||
          oldThumbnail.image.origin != nextThumbnail.image.origin ||
          oldThumbnail.width != nextThumbnail.width ||
          oldThumbnail.height != nextThumbnail.height) {
        return true;
      }
    }

    return false;
  }

  void _scheduleScrollToActive({required bool immediate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _requestAutoScroll(immediate: immediate);
    });
  }

  void _requestAutoScroll({required bool immediate}) {
    if (!widget.isScrollLocked) {
      return;
    }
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
  }

  void _startAutoScrollThrottleWindow() {
    _autoScrollThrottleTimer?.cancel();
    _autoScrollThrottleTimer = Timer(_autoScrollThrottleDuration, () {
      if (!mounted) {
        return;
      }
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
    if (!widget.isScrollLocked) {
      return;
    }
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
    _scrollToActiveByLayout(activeIndex);
  }

  void _scrollToActiveByLayout(int activeIndex) {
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
      if (layout == null ||
          activeIndex < 0 ||
          activeIndex >= layout.tiles.length) {
        return;
      }
      final tile = layout.tiles[activeIndex];
      centeredOffset = tile.topOffset + tile.height / 2 - viewportDimension / 2;
    } else {
      final aspectRatio =
          context.appComponentTokens.moviePlayerThumbnailAspectRatio;
      final tileWidth =
          (gridSize.width - spacing * (widget.columns - 1)) / widget.columns;
      final tileHeight = tileWidth / aspectRatio;
      final rowExtent = tileHeight + spacing;
      final rowIndex = activeIndex ~/ widget.columns;
      centeredOffset =
          (rowIndex * rowExtent) - (viewportDimension - tileHeight) / 2;
    }

    final targetOffset = centeredOffset.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );

    final distance = (_scrollController.offset - targetOffset).abs();
    if (distance < 1) {
      return;
    }

    if (distance > viewportDimension) {
      _scrollController.jumpTo(targetOffset);
      _markScrollSettled();
      return;
    }

    if (!_isUserScrollInProgress) {
      setState(() {
        _isUserScrollInProgress = true;
      });
    }
    _scrollIdleTimer?.cancel();
    _scrollController
        .animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (!mounted) {
            return;
          }
          _markScrollSettled();
        });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (widget.thumbnails.isEmpty || widget.isScrollLocked) {
      return false;
    }

    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }

    switch (notification) {
      case ScrollStartNotification():
      case ScrollUpdateNotification():
      case UserScrollNotification():
      case OverscrollNotification():
        _handleScrollUpdate(notification.metrics);
      case ScrollEndNotification():
        _scheduleScrollSettled();
    }

    return false;
  }

  void _handleScrollUpdate(ScrollMetrics metrics) {
    _scrollIdleTimer?.cancel();
    final rangeChanged = _updateVisibleIndexRange(metrics: metrics);
    if (_isUserScrollInProgress) {
      if (rangeChanged) {
        setState(() {});
      }
    } else {
      setState(() {
        _isUserScrollInProgress = true;
      });
    }
    _scheduleScrollSettled();
  }

  void _scheduleScrollSettled() {
    _scrollIdleTimer?.cancel();
    _scrollIdleTimer = Timer(_scrollIdleDuration, _markScrollSettled);
  }

  void _scheduleVisibleRangeRefreshIfLayoutChanged(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth ||
        !constraints.hasBoundedHeight ||
        !constraints.maxWidth.isFinite ||
        !constraints.maxHeight.isFinite ||
        constraints.maxWidth <= 0 ||
        constraints.maxHeight <= 0) {
      return;
    }

    final nextSize = Size(constraints.maxWidth, constraints.maxHeight);
    if (_lastGridLayoutSize == nextSize) {
      return;
    }
    _lastGridLayoutSize = nextSize;
    _scheduleVisibleRangeRefreshAfterLayout();
  }

  void _scheduleVisibleRangeRefreshAfterLayout() {
    if (_hasPendingVisibleRangeRefresh) {
      return;
    }
    _hasPendingVisibleRangeRefresh = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _hasPendingVisibleRangeRefresh = false;
      _markScrollSettled();
    });
  }

  void _markScrollSettled() {
    _scrollIdleTimer?.cancel();
    final rangeChanged = _updateVisibleIndexRange();
    if (!mounted) {
      return;
    }
    if (_isUserScrollInProgress || rangeChanged) {
      setState(() {
        _isUserScrollInProgress = false;
      });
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
    if (effectiveMetrics == null || gridSize == null) {
      return false;
    }

    final spacing = _gridSpacing;
    final viewportDimension = effectiveMetrics.viewportDimension;
    final offset = effectiveMetrics.pixels.clamp(
      effectiveMetrics.minScrollExtent,
      effectiveMetrics.maxScrollExtent,
    );

    if (widget.layout == ThumbnailGridLayout.staggered) {
      final layout = _ensureStaggeredLayout(gridSize.width, spacing);
      if (layout == null) {
        return false;
      }
      // 用 tile 自身高度算 buffer：buffer ~= _visibleRowBuffer 行 * 平均 tile 高。
      // 平均高取「总高 / 平均每列 tile 数」，与 uniform 分支按行缓冲粗略对齐。
      final averageTileHeight = layout.tiles.isEmpty
          ? 0.0
          : layout.tiles.map((t) => t.height).reduce((a, b) => a + b) /
                layout.tiles.length;
      final buffer = (averageTileHeight + spacing) * _visibleRowBuffer;
      final from = offset - buffer;
      final to = offset + viewportDimension + buffer;
      final nextVisible = <int>{};
      for (var i = 0; i < layout.tiles.length; i++) {
        final tile = layout.tiles[i];
        if (tile.bottomOffset < from) continue;
        if (tile.topOffset > to) continue;
        nextVisible.add(i);
      }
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
    final tileHeight = tileWidth / aspectRatio;
    final rowExtent = tileHeight + spacing;

    final startRow = (offset / rowExtent).floor();
    final endRow =
        ((offset + viewportDimension) / rowExtent).ceil().clamp(1, 1 << 20) - 1;
    final bufferedStartRow = (startRow - _visibleRowBuffer).clamp(0, 1 << 20);
    final bufferedEndRow = endRow + _visibleRowBuffer;
    final nextStart = bufferedStartRow * widget.columns;
    final nextEnd = (((bufferedEndRow + 1) * widget.columns) - 1).clamp(
      0,
      widget.thumbnails.length - 1,
    );

    final changed =
        _visibleStartIndex != nextStart || _visibleEndIndex != nextEnd;
    _visibleStartIndex = nextStart;
    _visibleEndIndex = nextEnd;
    return changed;
  }

  /// 瀑布流 layout 缓存：依赖 gridWidth + spacing + columns + thumbnails。任一变化
  /// 时由 `didUpdateWidget` 或 `_scheduleVisibleRangeRefreshAfterLayout` 清零，下次
  /// 调用时按当前快照重算一次并复用。
  StaggeredLayoutResult? _ensureStaggeredLayout(
    double gridWidth,
    double spacing,
  ) {
    if (gridWidth <= 0 || widget.thumbnails.isEmpty) {
      return null;
    }
    final cached = _staggeredLayout;
    // 命中需同时满足帧数与 grid 宽度一致：宽度变了（分栏拖动 / 窗口缩放）即使帧数没变
    // 也必须按新宽重算，否则 tile 的 topOffset/height 仍是旧宽算出、与实际渲染脱节。
    if (cached != null &&
        cached.tiles.length == widget.thumbnails.length &&
        _staggeredLayoutWidth == gridWidth) {
      return cached;
    }
    final items = widget.thumbnails
        .map((t) => (width: t.width, height: t.height))
        .toList(growable: false);
    final result = computeStaggeredLayout(
      crossAxisCount: widget.columns,
      availableWidth: gridWidth,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      items: items,
    );
    _staggeredLayout = result;
    _staggeredLayoutWidth = gridWidth;
    return result;
  }

  bool _shouldBuildImageForIndex(int index) {
    // 已加载过的保持渲染，避免来回滚动时反复变回占位图。
    if (_renderedImageIndices.contains(index)) {
      return true;
    }
    // 在（带上下缓冲的）可见范围内即建图，滚动过程中也立即加载，不再等手指离开。
    if (!_isWithinVisibleRange(index)) {
      return false;
    }
    _renderedImageIndices.add(index);
    return true;
  }

  bool _isWithinClipBand(int index) {
    final start = widget.clipStartIndex;
    final end = widget.clipEndIndex;
    if (start == null || end == null) {
      return false;
    }
    final lo = start < end ? start : end;
    final hi = start < end ? end : start;
    return index >= lo && index <= hi;
  }

  bool _isWithinVisibleRange(int index) {
    if (widget.layout == ThumbnailGridLayout.staggered) {
      // 首帧未算过 layout（_staggeredVisibleIndices 空且没失效标记）时放行，让首屏可见。
      if (_staggeredVisibleIndices.isEmpty && _staggeredLayout == null) {
        return true;
      }
      return _staggeredVisibleIndices.contains(index);
    }
    final visibleStartIndex = _visibleStartIndex;
    final visibleEndIndex = _visibleEndIndex;
    if (visibleStartIndex == null || visibleEndIndex == null) {
      return true;
    }
    return index >= visibleStartIndex && index <= visibleEndIndex;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return _MovieMediaThumbnailGridSkeleton(
        columns: widget.columns,
        keyPrefix: widget.keyPrefix,
        spacing: _gridSpacing,
      );
    }
    if (widget.errorMessage != null) {
      return AppErrorState(
        key: Key('${widget.keyPrefix}-thumbnail-error'),
        title: AppLocalizations.of(context).widgetMediaThumbnailLoadFailedTitle,
        icon: Icons.broken_image_outlined,
        message: widget.errorMessage!,
        onRetry: widget.onRetry,
        retryKey: Key('${widget.keyPrefix}-thumbnail-retry'),
      );
    }
    if (widget.thumbnails.isEmpty) {
      return Center(
        child: AppEmptyState(
          message: AppLocalizations.of(context).widgetMediaThumbnailEmpty,
          onRetry: widget.onRetry,
          retryLabel: AppLocalizations.of(context).widgetMediaThumbnailReload,
          retryKey: Key('${widget.keyPrefix}-thumbnail-empty-reload'),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        _scheduleVisibleRangeRefreshIfLayoutChanged(constraints);
        return NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: widget.layout == ThumbnailGridLayout.staggered
              ? _buildStaggeredGrid(context)
              : _buildUniformGrid(context),
        );
      },
    );
  }

  Widget _buildUniformGrid(BuildContext context) {
    return GridView.builder(
      key: Key('${widget.keyPrefix}-thumbnail-grid'),
      controller: _scrollController,
      cacheExtent: 500,
      physics: widget.isScrollLocked
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: widget.columns,
        crossAxisSpacing: _gridSpacing,
        mainAxisSpacing: _gridSpacing,
        childAspectRatio:
            context.appComponentTokens.moviePlayerThumbnailAspectRatio,
      ),
      itemCount: widget.thumbnails.length,
      itemBuilder: (context, index) =>
          _buildTile(context, index, useAdaptiveFit: true),
    );
  }

  Widget _buildStaggeredGrid(BuildContext context) {
    final spacing = _gridSpacing;
    return CustomScrollView(
      key: Key('${widget.keyPrefix}-thumbnail-grid'),
      controller: _scrollController,
      cacheExtent: 500,
      physics: widget.isScrollLocked
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      slivers: [
        SliverMasonryGrid.count(
          crossAxisCount: widget.columns,
          mainAxisSpacing: spacing,
          crossAxisSpacing: spacing,
          childCount: widget.thumbnails.length,
          itemBuilder: (context, index) {
            final thumbnail = widget.thumbnails[index];
            final w = thumbnail.width;
            final h = thumbnail.height;
            final aspect = (w != null && h != null && w > 0 && h > 0)
                ? w / h
                : kStaggeredFallbackAspect;
            // AspectRatio 让 SliverMasonryGrid 无须解码图片即可定 tile 高度，懒构建照常生效。
            return AspectRatio(
              aspectRatio: aspect,
              child: _buildTile(context, index, useAdaptiveFit: false),
            );
          },
        ),
      ],
    );
  }

  /// 单 tile：装饰边框 + 当前帧/切片端点 badge + 图片或占位 + 点击/菜单交互。
  /// [useAdaptiveFit]=true 走 uniform 分支的运行时测图选 fit；
  /// [useAdaptiveFit]=false（staggered 分支）按已知 [aspect] 切 tile，图片直接 `BoxFit.cover`。
  Widget _buildTile(
    BuildContext context,
    int index, {
    required bool useAdaptiveFit,
  }) {
    final thumbnail = widget.thumbnails[index];
    final isActive = widget.activeIndex == index;
    final isClipStart = widget.clipStartIndex == index;
    final isClipEnd = widget.clipEndIndex == index;
    final isClipEndpoint = isClipStart || isClipEnd;
    final isInClipBand = _isWithinClipBand(index);
    final isHighlighted = isActive || isClipEndpoint || isInClipBand;
    final primary = Theme.of(context).colorScheme.primary;

    final Color tileColor;
    final Color borderColor;
    final double borderWidth;
    if (isActive) {
      tileColor = primary.withValues(alpha: 0.12);
      borderColor = primary;
      borderWidth = 3;
    } else if (isClipEndpoint) {
      tileColor = primary.withValues(alpha: 0.18);
      borderColor = primary;
      borderWidth = 2.5;
    } else if (isInClipBand) {
      tileColor = primary.withValues(alpha: 0.10);
      borderColor = primary.withValues(alpha: 0.45);
      borderWidth = 1.5;
    } else {
      tileColor = context.appColors.surfaceCard;
      borderColor = context.appColors.borderSubtle;
      borderWidth = 1;
    }

    final decodeHint = resolveMoviePlayerThumbnailDecodeHint(
      imageWidth: thumbnail.width,
      imageHeight: thumbnail.height,
    );
    final aspectRatio = resolveMoviePlayerThumbnailAspectRatio(
      imageWidth: thumbnail.width,
      imageHeight: thumbnail.height,
    );
    final image = _shouldBuildImageForIndex(index)
        ? useAdaptiveFit
              ? _AdaptiveFitThumbnailImage(
                  url: thumbnail.image.origin,
                  memCacheWidth: decodeHint.width,
                  memCacheHeight: decodeHint.height,
                  knownAspectRatio: aspectRatio,
                )
              // 瀑布流分支按真实比例切 tile，cover 不再裁掉关键内容。
              : MaskedImage(
                  url: thumbnail.image.origin,
                  fit: BoxFit.cover,
                  memCacheWidth: decodeHint.width,
                  memCacheHeight: decodeHint.height,
                )
        : const _MovieMediaThumbnailImagePlaceholder();

    Widget tileContent = ClipRRect(
      borderRadius: context.appRadius.xsBorder,
      child: isClipEndpoint
          ? Stack(
              fit: StackFit.expand,
              children: [
                image,
                Positioned(
                  top: 4,
                  left: 4,
                  child: _ClipEndpointBadge(
                    label: isClipStart
                        ? AppLocalizations.of(context).widgetMediaClipStartBadge
                        : AppLocalizations.of(context).widgetMediaClipEndBadge,
                  ),
                ),
              ],
            )
          : image,
    );

    // 高亮边框必须叠在图片上层：tile 用 cover 铺满时，背景 DecoratedBox 的边框会被图片盖住，
    // 导致选中态在横图上不可见。前景层只画边框、不填充，避免遮住画面。
    if (isHighlighted) {
      final highlightBorder = isActive
          ? DecoratedBox(
              key: Key('${widget.keyPrefix}-thumbnail-tile-$index-highlight'),
              decoration: BoxDecoration(
                borderRadius: context.appRadius.xsBorder,
                border: Border.all(
                  color: context.appTextPalette.onMedia,
                  width: 1,
                ),
              ),
              child: Padding(
                padding: EdgeInsets.all(context.appSpacing.xs / 4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: context.appRadius.xsBorder,
                    border: Border.all(color: borderColor, width: 3),
                  ),
                ),
              ),
            )
          : DecoratedBox(
              key: Key('${widget.keyPrefix}-thumbnail-tile-$index-highlight'),
              decoration: BoxDecoration(
                borderRadius: context.appRadius.xsBorder,
                border: Border.all(color: borderColor, width: borderWidth),
              ),
            );
      tileContent = Stack(
        fit: StackFit.expand,
        children: [
          tileContent,
          Positioned.fill(child: IgnorePointer(child: highlightBorder)),
          if (isActive)
            Positioned(
              top: context.appSpacing.xs,
              right: context.appSpacing.xs,
              child: IgnorePointer(
                child: _ActiveThumbnailBadge(
                  key: Key(
                    '${widget.keyPrefix}-thumbnail-tile-$index-current-badge',
                  ),
                ),
              ),
            ),
        ],
      );
    }

    final child = KeyedSubtree(
      key: Key('${widget.keyPrefix}-thumb-$index'),
      child: DecoratedBox(
        key: Key('${widget.keyPrefix}-thumbnail-tile-$index-decoration'),
        decoration: BoxDecoration(
          color: tileColor,
          borderRadius: context.appRadius.xsBorder,
          border: Border.all(color: borderColor, width: borderWidth),
          boxShadow: (isActive || isClipEndpoint)
              ? context.appShadows.panel
              : null,
        ),
        child: tileContent,
      ),
    );

    final menuHandler = widget.onThumbnailMenuRequested;
    if (menuHandler == null) {
      return AppInteractiveSurface(
        onTap: () => widget.onThumbnailTap(index),
        child: child,
      );
    }

    return AppImageActionTrigger(
      onTap: () => widget.onThumbnailTap(index),
      onRequestMenu: (globalPosition) => menuHandler(index, globalPosition),
      child: child,
    );
  }
}

class _ActiveThumbnailBadge extends StatelessWidget {
  const _ActiveThumbnailBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final size =
        context.appComponentTokens.iconSizeXs + context.appSpacing.xs * 2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.primary,
        border: Border.all(color: context.appTextPalette.onMedia),
      ),
      child: Center(
        child: Icon(
          Icons.play_arrow_rounded,
          size: context.appComponentTokens.iconSize2xs,
          color: colorScheme.onPrimary,
        ),
      ),
    );
  }
}

class _ClipEndpointBadge extends StatelessWidget {
  const _ClipEndpointBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: EdgeInsets.all(context.appSpacing.xs),
      decoration: BoxDecoration(
        color: primary,
        borderRadius: context.appRadius.xsBorder,
      ),
      child: Text(
        label,
        style: context.appText.caption
            .copyWith(
              fontWeight: FontWeight.w600,
              color: context.appTextPalette.primary,
            )
            .copyWith(color: Theme.of(context).colorScheme.onPrimary),
      ),
    );
  }
}

/// 关键帧缩略图：按已有宽高比或运行时测量结果选 cover/contain，再交标准入口
/// [MaskedImage] 渲染。
///
/// 后端已提供尺寸时直接使用，不再为每张图额外建立测量流；旧数据缺尺寸时才回退
/// `ImageStreamListener` 测量。回退测量与 [MaskedImage] 共享同一解码缓存键，不触发
/// 额外整图解码。
class _AdaptiveFitThumbnailImage extends ConsumerStatefulWidget {
  const _AdaptiveFitThumbnailImage({
    required this.url,
    required this.memCacheWidth,
    required this.memCacheHeight,
    required this.knownAspectRatio,
  });

  final String url;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final double? knownAspectRatio;

  @override
  ConsumerState<_AdaptiveFitThumbnailImage> createState() =>
      _AdaptiveFitThumbnailImageState();
}

class _AdaptiveFitThumbnailImageState
    extends ConsumerState<_AdaptiveFitThumbnailImage> {
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;
  ImageProvider<Object>? _measureProvider;
  double? _aspectRatio;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.knownAspectRatio == null) {
      _resolveMeasureProvider();
    }
  }

  @override
  void didUpdateWidget(covariant _AdaptiveFitThumbnailImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.knownAspectRatio != null) {
      _stopListening();
      _aspectRatio = null;
      return;
    }
    if (oldWidget.knownAspectRatio != null ||
        oldWidget.url != widget.url ||
        oldWidget.memCacheWidth != widget.memCacheWidth ||
        oldWidget.memCacheHeight != widget.memCacheHeight) {
      _resolveMeasureProvider();
    }
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  void _resolveMeasureProvider() {
    if (AppImageMask.enabled) {
      _stopListening();
      _measureProvider = null;
      _aspectRatio = null;
      return;
    }

    final provider = _buildMeasureProvider();
    if (_measureProvider == provider) {
      return;
    }
    _measureProvider = provider;
    // 换 url：先回退 cover，待新图测得再切。
    _aspectRatio = null;
    _listen(provider);
  }

  ImageProvider<Object>? _buildMeasureProvider() {
    final baseUrl = ref.read(sessionStoreProvider).baseUrl;
    final resolvedUrl = resolveMediaUrl(rawUrl: widget.url, baseUrl: baseUrl);
    if (resolvedUrl == null) {
      // 与 MaskedImage 的 null 处理一致：不测量，由 MaskedImage 自渲占位。
      return null;
    }
    final base = buildRemoteImageProvider(resolvedUrl);
    // 镜像 CachedNetworkImage 传入 memCacheWidth/Height 时的内部 ResizeImage 包装，
    // 用相同尺寸 → 与 MaskedImage 共享同一解码缓存键。
    if (widget.memCacheWidth == null && widget.memCacheHeight == null) {
      return base;
    }
    return ResizeImage(
      base,
      width: widget.memCacheWidth,
      height: widget.memCacheHeight,
      allowUpscaling: false,
    );
  }

  void _listen(ImageProvider<Object>? provider) {
    _stopListening();
    if (provider == null) {
      return;
    }
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((ImageInfo info, bool _) {
      final width = info.image.width.toDouble();
      final height = info.image.height.toDouble();
      if (!mounted || width <= 0 || height <= 0) {
        return;
      }
      final ratio = width / height;
      if (_aspectRatio == ratio) {
        return;
      }
      setState(() => _aspectRatio = ratio);
    }, onError: (Object error, StackTrace? stackTrace) {});
    stream.addListener(listener);
    _imageStream = stream;
    _imageStreamListener = listener;
  }

  void _stopListening() {
    final stream = _imageStream;
    final listener = _imageStreamListener;
    if (stream != null && listener != null) {
      stream.removeListener(listener);
    }
    _imageStream = null;
    _imageStreamListener = null;
  }

  @override
  Widget build(BuildContext context) {
    return MaskedImage(
      url: widget.url,
      fit: resolveAdaptiveThumbnailFit(widget.knownAspectRatio ?? _aspectRatio),
      memCacheWidth: widget.memCacheWidth,
      memCacheHeight: widget.memCacheHeight,
    );
  }
}

class _MovieMediaThumbnailImagePlaceholder extends StatelessWidget {
  const _MovieMediaThumbnailImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.appColors.surfaceMuted,
      child: const Center(),
    );
  }
}

class _MovieMediaThumbnailGridSkeleton extends StatelessWidget {
  const _MovieMediaThumbnailGridSkeleton({
    required this.columns,
    required this.keyPrefix,
    required this.spacing,
  });

  final int columns;
  final String keyPrefix;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    // loading 用真实 tile 外形（边框 / 圆角 / 占位封面）渲染，由 [AppSkeletonizer] 灰化。
    return AppSkeletonizer(
      enabled: true,
      child: GridView.builder(
        key: Key('$keyPrefix-thumbnail-grid-skeleton'),
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: spacing,
          mainAxisSpacing: spacing,
          childAspectRatio:
              context.appComponentTokens.moviePlayerThumbnailAspectRatio,
        ),
        itemCount: columns * 4,
        itemBuilder: (context, index) {
          final radius = context.appRadius.xsBorder;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: context.appColors.surfaceCard,
              borderRadius: radius,
              border: Border.all(color: context.appColors.borderSubtle),
            ),
            child: ClipRRect(
              borderRadius: radius,
              // 骨架态整卡收敛成一块 shimmer 圆角块（非骨架态原样渲染）。
              child: AppSkeletonUnite(
                borderRadius: radius,
                child: const _MovieMediaThumbnailImagePlaceholder(),
              ),
            ),
          );
        },
      ),
    );
  }
}
