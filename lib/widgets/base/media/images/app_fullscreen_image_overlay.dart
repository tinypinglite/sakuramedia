part of 'app_image_fullscreen.dart';

const double _fullscreenTapDismissSlop = 10.0;
const double _fullscreenSwipeDismissThreshold = 96.0;

extension _AppImageFullscreenOverlayMixin on _AppImageFullscreenHostState {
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
      _tapDismissCancelled = false;
      _swipeDismissActive = false;
      session.activePointers[event.pointer] = event.position;
      _startImageMenuLongPress(event, session);
    } else {
      _clearPointerGesture();
      _tapDismissCancelled = true;
      session.activePointers[event.pointer] = event.position;
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final session = _session;
    if (session == null || !session.activePointers.containsKey(event.pointer)) {
      return;
    }

    session.activePointers[event.pointer] = event.position;
    if (_gesturePointer == event.pointer && _gestureStart != null) {
      if ((event.position - _gestureStart!).distance >
          _fullscreenTapDismissSlop) {
        _tapDismissCancelled = true;
        _cancelImageMenuLongPress();
      }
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
    if (_gesturePointer == event.pointer) {
      _cancelImageMenuLongPress();
    }
    final shouldDismiss = _shouldDismissOnPointerUp(event);
    if (_gesturePointer == event.pointer) {
      _clearPointerGesture();
    }
    if (shouldDismiss) {
      dismiss();
      return;
    }
    if (session.activePointers.isEmpty) {
      _startResetAnimation();
    }
  }

  bool _updateSwipeDismissCandidate(Offset position) {
    final session = _session;
    final start = _gestureStart;
    if (session == null ||
        session.phase != _FullscreenPhase.active ||
        _gesturePointer == null ||
        start == null ||
        session.isZoomed ||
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

    _tapDismissCancelled = true;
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
        session.activePointers.isNotEmpty) {
      return false;
    }

    final delta = event.position - start;
    if (_swipeDismissActive) {
      return delta.dy >= _fullscreenSwipeDismissThreshold &&
          delta.dy.abs() > delta.dx.abs();
    }
    return !_tapDismissCancelled && delta.distance <= _fullscreenTapDismissSlop;
  }

  void _startImageMenuLongPress(
    PointerDownEvent event,
    _FullscreenSession session,
  ) {
    _cancelImageMenuLongPress();
    if (session.onImageMenuRequested == null) {
      return;
    }

    _imageMenuLongPressTimer = Timer(kLongPressTimeout, () {
      final currentSession = _session;
      final callback = currentSession?.onImageMenuRequested;
      if (currentSession == null ||
          callback == null ||
          currentSession.phase != _FullscreenPhase.active ||
          !currentSession.activePointers.containsKey(event.pointer)) {
        return;
      }

      _tapDismissCancelled = true;
      _swipeDismissActive = false;
      triggerSelectionHaptic();
      callback(_resolveCurrentGalleryIndex(currentSession), event.position);
    });
  }

  void _cancelImageMenuLongPress() {
    _imageMenuLongPressTimer?.cancel();
    _imageMenuLongPressTimer = null;
  }

  void _clearPointerGesture() {
    _cancelImageMenuLongPress();
    _gesturePointer = null;
    _gestureStart = null;
    _tapDismissCancelled = false;
    _swipeDismissActive = false;
  }

  int _resolveCurrentGalleryIndex(_FullscreenSession session) {
    final page = session.pageController.hasClients
        ? session.pageController.page
        : null;
    if (page == null) {
      return session.galleryIndex;
    }

    final index = page.round().clamp(0, session.itemCount - 1);
    session.galleryIndex = index;
    return index;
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
              child: _buildFullscreenGallery(session),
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
                          child: Image(
                            key: session.fullscreenImageKey,
                            image: session.imageProvider,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => _brokenImagePlaceholder,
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

  Widget _buildFullscreenGallery(_FullscreenSession session) {
    return PhotoViewGallery.builder(
      pageController: session.pageController,
      itemCount: session.itemCount,
      backgroundDecoration: const BoxDecoration(color: Colors.transparent),
      scaleStateChangedCallback: (scaleState) {
        session.isZoomed = scaleState != PhotoViewScaleState.initial;
      },
      onPageChanged: (index) {
        if (session.galleryIndex == index) {
          return;
        }
        session.galleryIndex = index;
        session.isZoomed = false;
        session.onImageIndexChanged?.call(index);
      },
      builder: (context, index) {
        final item = session.itemAt(index);
        final provider = resolveFullscreenImageProvider(
          ref,
          url: item.url,
          imageProvider: item.imageProvider,
        );
        if (provider == null) {
          return PhotoViewGalleryPageOptions.customChild(
            child: _brokenImagePlaceholder,
            initialScale: PhotoViewComputedScale.contained,
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 4,
          );
        }

        return PhotoViewGalleryPageOptions(
          imageProvider: provider,
          initialScale: PhotoViewComputedScale.contained,
          minScale: PhotoViewComputedScale.contained,
          maxScale: PhotoViewComputedScale.covered * 4,
          basePosition: Alignment.center,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => _brokenImagePlaceholder,
        );
      },
    );
  }
}
