part of 'app_image_fullscreen.dart';

const double _fullscreenTapDismissSlop = 10.0;
const double _fullscreenSwipeDismissThreshold = 96.0;
const double _fullscreenMaxScale = 6.0;
const double _fullscreenDoubleTapScale = 2.5;
const double _fullscreenZoomedThreshold = 1.01;

Matrix4 _buildFullscreenZoomMatrix({
  required Size viewport,
  required double scale,
  required Offset focalPoint,
}) {
  final clampedScale = scale.clamp(1.0, _fullscreenMaxScale).toDouble();
  if (clampedScale <= 1.0) return Matrix4.identity();
  final tx = (focalPoint.dx * (1.0 - clampedScale))
      .clamp(viewport.width * (1.0 - clampedScale), 0.0)
      .toDouble();
  final ty = (focalPoint.dy * (1.0 - clampedScale))
      .clamp(viewport.height * (1.0 - clampedScale), 0.0)
      .toDouble();
  return Matrix4.identity()
    ..setEntry(0, 0, clampedScale)
    ..setEntry(1, 1, clampedScale)
    ..setEntry(0, 3, tx)
    ..setEntry(1, 3, ty);
}

extension _AppImageFullscreenOverlayMixin on _AppImageFullscreenHostState {
  void _syncZoomState(_FullscreenSession session) {
    if (_session != session) return;
    final zoomed =
        session.transformController.value.getMaxScaleOnAxis() >
        _fullscreenZoomedThreshold;
    if (session.isZoomed != zoomed) {
      session.isZoomed = zoomed;
      _refresh();
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    final session = _session;
    if (session == null) {
      return;
    }
    _stopResetAnimation();
    if (session.phase == _FullscreenPhase.active &&
        session.activePointers.isEmpty) {
      _gesturePointer = event.pointer;
      _gestureStart = event.position;
      _swipeDismissActive = false;
      session.activePointers[event.pointer] = event.position;
    } else {
      _clearPointerGesture();
      session.activePointers[event.pointer] = event.position;
    }
    _syncMultiTouchState(session);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final session = _session;
    if (session == null || !session.activePointers.containsKey(event.pointer)) {
      return;
    }

    session.activePointers[event.pointer] = event.position;
    if (_gesturePointer == event.pointer && _gestureStart != null) {
      if (_updateSwipeDismissCandidate(event.position)) {
        _refresh();
      }
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    final session = _session;
    if (session == null) {
      return;
    }

    session.activePointers.remove(event.pointer);
    final shouldDismiss = _shouldDismissOnPointerUp(event);
    if (_gesturePointer == event.pointer) {
      _clearPointerGesture();
    }
    _syncMultiTouchState(session);
    if (shouldDismiss) {
      dismiss();
      return;
    }
    if (session.activePointers.isEmpty) {
      _startResetAnimation();
    }
  }

  void _syncMultiTouchState(_FullscreenSession session) {
    final nextMultiTouch = session.activePointers.length >= 2;
    if (session.isMultiTouchActive == nextMultiTouch) {
      return;
    }
    session.isMultiTouchActive = nextMultiTouch;
    _refresh();
  }

  bool _updateSwipeDismissCandidate(Offset position) {
    final session = _session;
    final start = _gestureStart;
    if (session == null ||
        session.phase != _FullscreenPhase.active ||
        _bottomDrawerSession != null ||
        _gesturePointer == null ||
        start == null ||
        session.isZoomed ||
        session.isMultiTouchActive ||
        session.activePointers.length != 1) {
      return false;
    }

    final delta = position - start;
    if (delta.dy <= _fullscreenTapDismissSlop ||
        delta.dy.abs() <= delta.dx.abs()) {
      final shouldRefresh =
          _swipeDismissActive || session.translation != Offset.zero;
      _swipeDismissActive = false;
      session.translation = Offset.zero;
      return shouldRefresh;
    }

    _swipeDismissActive = true;
    session.translation = Offset(0, delta.dy);
    return true;
  }

  bool _shouldDismissOnPointerUp(PointerEvent event) {
    final session = _session;
    final start = _gestureStart;
    if (session == null ||
        event is! PointerUpEvent ||
        session.phase != _FullscreenPhase.active ||
        _gesturePointer != event.pointer ||
        start == null ||
        session.activePointers.isNotEmpty ||
        !_swipeDismissActive) {
      return false;
    }

    final delta = event.position - start;
    return delta.dy >= _fullscreenSwipeDismissThreshold &&
        delta.dy.abs() > delta.dx.abs();
  }

  void _clearPointerGesture() {
    _gesturePointer = null;
    _gestureStart = null;
    _swipeDismissActive = false;
  }

  void _startResetAnimation() {
    final session = _session;
    if (session == null) {
      return;
    }

    final currentTranslation = session.translation;
    if (currentTranslation.distanceSquared < 0.001) {
      session.translation = Offset.zero;
      _resetFrom = Offset.zero;
      _refresh();
      return;
    }

    _resetFrom = currentTranslation;
    session.translation = Offset.zero;
    _resetController.forward(from: 0);
  }

  void _stopResetAnimation() {
    final session = _session;
    if (_resetController.isAnimating) {
      if (session != null) {
        session.translation = Offset.lerp(
          _resetFrom,
          Offset.zero,
          Curves.easeOut.transform(_resetController.value),
        )!;
      }
      _resetController.stop();
    }
    _resetFrom = Offset.zero;
  }

  Widget _buildOverlay(BuildContext context, _FullscreenSession session) {
    final viewport = MediaQuery.sizeOf(context);
    final targetRect = resolveContainRect(viewport, session.aspectRatio);
    final gallery = session.phase == _FullscreenPhase.active
        ? ClipRect(
            child: KeyedSubtree(
              key: session.fullscreenImageKey,
              child: _buildFullscreenGallery(session, viewport),
            ),
          )
        : null;

    return Positioned.fill(
      child: Listener(
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerEnd,
        onPointerCancel: _handlePointerEnd,
        behavior: HitTestBehavior.translucent,
        child: AnimatedBuilder(
          animation: _transitionController,
          builder: (context, _) {
            final baseRect = Rect.lerp(
              session.sourceRect,
              targetRect,
              Curves.easeOutCubic.transform(_transitionController.value),
            )!;
            final rawAlpha = session.phase == _FullscreenPhase.exiting
                ? _transitionController.value
                : Curves.easeOut.transform(_transitionController.value);
            final alpha = rawAlpha.clamp(0.0, 1.0);

            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    key: kAppImageFullscreenOverlayKey,
                    color: Colors.black.withValues(alpha: alpha),
                  ),
                ),
                if (gallery != null)
                  Positioned.fill(
                    child: Opacity(
                      opacity: alpha,
                      child: AnimatedBuilder(
                        animation: _resetController,
                        child: gallery,
                        builder: (context, child) {
                          final offset = _resetController.isAnimating
                              ? Offset.lerp(
                                  _resetFrom,
                                  Offset.zero,
                                  Curves.easeOut.transform(
                                    _resetController.value,
                                  ),
                                )!
                              : session.translation;
                          return Transform.translate(
                            offset: offset,
                            child: child,
                          );
                        },
                      ),
                    ),
                  ),
                if (session.phase != _FullscreenPhase.active)
                  Positioned.fromRect(
                    rect: baseRect,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: alpha,
                        child: SizedBox.expand(
                          child: _buildFullscreenContent(
                            context,
                            provider: session.imageProvider,
                            maskSeed: session.maskSeed,
                            key: session.fullscreenImageKey,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: context.appSpacing.lg,
                  right: context.appSpacing.lg,
                  child: Opacity(
                    opacity: alpha,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        borderRadius: context.appRadius.pillBorder,
                      ),
                      child: IconButton(
                        key: kAppImageFullscreenCloseButtonKey,
                        onPressed: dismiss,
                        icon: const Icon(Icons.close_rounded),
                        color: Colors.white,
                        tooltip: null,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFullscreenGallery(_FullscreenSession session, Size viewport) {
    final lockPageScroll = session.isZoomed || session.isMultiTouchActive;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: dismiss,
      onDoubleTapDown: (d) => session.doubleTapPosition = d.localPosition,
      onDoubleTap: () {
        session.transformController.value = session.isZoomed
            ? Matrix4.identity()
            : _buildFullscreenZoomMatrix(
                viewport: viewport,
                scale: _fullscreenDoubleTapScale,
                focalPoint:
                    session.doubleTapPosition ?? viewport.center(Offset.zero),
              );
      },
      onLongPressStart: session.onImageMenuRequested == null
          ? null
          : (d) {
              triggerSelectionHaptic();
              session.onImageMenuRequested!(
                session.galleryIndex,
                d.globalPosition,
              );
            },
      child: InteractiveViewer(
        transformationController: session.transformController,
        minScale: 1.0,
        maxScale: _fullscreenMaxScale,
        // 放在 PageView 外层让未放大时的水平滑翻页优先胜出，放大或双指时再锁页交由缩放/平移。
        panEnabled: session.isZoomed,
        scaleEnabled: true,
        clipBehavior: Clip.none,
        child: PageView.builder(
          controller: session.pageController,
          physics: lockPageScroll ? const NeverScrollableScrollPhysics() : null,
          itemCount: session.itemCount,
          onPageChanged: (index) {
            if (session.galleryIndex == index) return;
            session.transformController.value = Matrix4.identity();
            session.galleryIndex = index;
            session.isZoomed = false;
            session.onImageIndexChanged?.call(index);
            _refresh();
          },
          itemBuilder: (context, index) {
            final ImageProvider<Object>? provider;
            final String? maskSeed;
            if (session.galleryItems.isEmpty) {
              provider = session.imageProvider;
              maskSeed = session.maskSeed;
            } else {
              final item = session.galleryItems[index];
              provider = resolveFullscreenImageProvider(
                ref,
                url: item.url,
                imageProvider: item.imageProvider,
              );
              maskSeed = AppImageMask.enabled
                  ? resolveFullscreenMaskSeed(
                      url: item.url,
                      imageProvider: item.imageProvider,
                    )
                  : null;
            }
            return SizedBox.expand(
              child: _buildFullscreenContent(
                context,
                provider: provider,
                maskSeed: maskSeed,
                filterQuality: FilterQuality.medium,
                aspectRatio: session.aspectRatio,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFullscreenContent(
    BuildContext context, {
    required ImageProvider<Object>? provider,
    required String? maskSeed,
    Key? key,
    FilterQuality filterQuality = FilterQuality.low,
    double? aspectRatio,
  }) {
    if (provider != null) {
      return Image(
        key: key,
        image: provider,
        fit: BoxFit.contain,
        filterQuality: filterQuality,
        errorBuilder: (_, _, _) => _brokenImagePlaceholder,
      );
    }
    if (AppImageMask.enabled && maskSeed != null && maskSeed.isNotEmpty) {
      final box = ColoredBox(
        key: key,
        color: AppImageMask.colorFor(context, maskSeed),
      );
      return aspectRatio == null
          ? box
          : Center(
              child: AspectRatio(aspectRatio: aspectRatio, child: box),
            );
    }
    return _brokenImagePlaceholder;
  }
}
