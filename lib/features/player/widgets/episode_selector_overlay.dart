import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

/// 在根 Navigator 浮层中打开锚定到播放器画面的「选集」面板。
///
/// 全屏态铺满窗口，窗口态跟随 [videoKey] 对应播放区域边界（窗口缩放实时跟随）。
Future<void> showAnchoredEpisodeSelectorDialog({
  required BuildContext context,
  required GlobalKey<VideoState> videoKey,
  required Player player,
  required int Function() itemCount,
  required int Function() currentIndex,
  required String Function(BuildContext panelContext) titleBuilder,
  required Widget Function(BuildContext panelContext, int index) itemBuilder,
  ValueListenable<int>? revisionListenable,
}) {
  final fullscreen = videoKey.currentState!.isFullscreen();
  final overlayBox =
      Navigator.of(
            context,
            rootNavigator: true,
          ).overlay!.context.findRenderObject()!
          as RenderBox;
  return showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    pageBuilder: (panelContext, _, _) {
      Widget buildStream() => StreamBuilder<Playlist>(
        stream: player.stream.playlist,
        builder: (_, _) => LayoutBuilder(
          builder: (_, constraints) {
            final box =
                videoKey.currentContext!.findRenderObject()! as RenderBox;
            final bounds = fullscreen
                ? Offset.zero & constraints.biggest
                : box.localToGlobal(Offset.zero, ancestor: overlayBox) &
                      box.size;
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: bounds,
                  child: Stack(
                    children: [
                      EpisodeSelectorOverlay(
                        isOpen: true,
                        itemCount: itemCount(),
                        currentIndex: currentIndex(),
                        title: titleBuilder(panelContext),
                        onClose: () => Navigator.of(panelContext).pop(),
                        itemBuilder: (_, index) =>
                            itemBuilder(panelContext, index),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
      if (revisionListenable == null) {
        return buildStream();
      }
      return ValueListenableBuilder<int>(
        valueListenable: revisionListenable,
        builder: (_, _, _) => buildStream(),
      );
    },
  );
}

/// 合集连播页的「选集」浮层：从播放器右侧滑出一个剧集列表面板，盖在画面上，
/// 点击空白处或某一集后关闭。
class EpisodeSelectorOverlay extends StatefulWidget {
  const EpisodeSelectorOverlay({
    super.key,
    required this.isOpen,
    required this.itemCount,
    required this.currentIndex,
    required this.itemBuilder,
    required this.onClose,
    required this.title,
    this.itemExtent = 72,
  });

  final bool isOpen;
  final int itemCount;
  final int currentIndex;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback onClose;
  final String title;
  final double itemExtent;

  @override
  State<EpisodeSelectorOverlay> createState() => _EpisodeSelectorOverlayState();
}

class _EpisodeSelectorOverlayState extends State<EpisodeSelectorOverlay> {
  static const Duration _animationDuration = Duration(milliseconds: 220);

  final ScrollController _scrollController = ScrollController();
  double _viewportHeight = 0;
  double _effectiveItemExtent = 0;

  @override
  void initState() {
    super.initState();
    if (widget.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
    }
  }

  @override
  void didUpdateWidget(covariant EpisodeSelectorOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isOpen && widget.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrent() {
    if (!_scrollController.hasClients || widget.currentIndex < 0) {
      return;
    }
    final extent = _effectiveItemExtent > 0
        ? _effectiveItemExtent
        : widget.itemExtent;
    final target =
        widget.currentIndex * extent - (_viewportHeight - extent) / 2;
    final maxOffset = _scrollController.position.maxScrollExtent;
    _scrollController.jumpTo(target.clamp(0.0, maxOffset));
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !widget.isOpen,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: widget.onClose,
                behavior: HitTestBehavior.opaque,
                child: AnimatedOpacity(
                  opacity: widget.isOpen ? 1 : 0,
                  duration: _animationDuration,
                  child: ColoredBox(
                    color: context.appColors.mediaOverlayStrong,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: AnimatedSlide(
                offset: widget.isOpen ? Offset.zero : const Offset(1, 0),
                duration: _animationDuration,
                curve: Curves.easeOutCubic,
                child: _buildPanel(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final spacing = context.appSpacing;
    return GestureDetector(
      onTap: () {},
      child: LayoutBuilder(
        builder: (context, constraints) {
          final panelWidth = math
              .min(360.0, constraints.maxWidth * 0.5)
              .clamp(280.0, 360.0)
              .toDouble();
          return SizedBox(
            width: panelWidth,
            height: double.infinity,
            child: Material(
              type: MaterialType.transparency,
              child: AppSurface(
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(context.appOverlayTokens.surfaceRadius),
                ),
                role: AppSurfaceRole.popover,
                child: SafeArea(
                  left: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.all(spacing.md),
                        child: Text(
                          widget.title,
                          style: context.appText.bodyBold,
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, listConstraints) {
                            _viewportHeight = listConstraints.maxHeight;
                            final textScale = MediaQuery.textScalerOf(
                              context,
                            ).scale(1);
                            _effectiveItemExtent =
                                widget.itemExtent *
                                (textScale < 1 ? 1 : textScale);
                            return ListView.builder(
                              key: const Key('episode-selector-list'),
                              controller: _scrollController,
                              padding: EdgeInsets.symmetric(
                                horizontal: spacing.sm,
                              ),
                              itemCount: widget.itemCount,
                              itemExtent: _effectiveItemExtent,
                              itemBuilder: (context, index) =>
                                  DefaultTextStyle.merge(
                                    style: context.appText.body,
                                    child: widget.itemBuilder(context, index),
                                  ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
