import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/platform/haptic_feedback.dart';
import 'package:sakuramedia/core/platform/immersive_system_ui.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_mask.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

export 'app_pinch_to_fullscreen_image.dart';

part 'app_fullscreen_image_overlay.dart';

const Key kAppImageFullscreenOverlayKey = Key('app-image-fullscreen-overlay');
const Key kAppImageFullscreenCloseButtonKey = Key(
  'app-image-fullscreen-close-button',
);

const Widget _brokenImagePlaceholder = ColoredBox(
  color: Colors.black,
  child: Center(
    child: Icon(Icons.broken_image_outlined, color: Colors.white70),
  ),
);

typedef AppFullscreenBottomDrawerBuilder =
    Widget Function(BuildContext context, ValueChanged<Object?> close);

enum _FullscreenPhase { entering, active, exiting }

class AppFullscreenImageItem {
  const AppFullscreenImageItem({this.url, this.imageProvider})
    : assert(url != null || imageProvider != null);

  final String? url;
  final ImageProvider<Object>? imageProvider;
}

Rect resolveContainRect(Size viewport, double aspectRatio) {
  if (aspectRatio <= 0 || viewport.width <= 0 || viewport.height <= 0) {
    return Offset.zero & viewport;
  }

  final viewportAspectRatio = viewport.width / viewport.height;
  final double width;
  final double height;
  if (viewportAspectRatio > aspectRatio) {
    height = viewport.height;
    width = height * aspectRatio;
  } else {
    width = viewport.width;
    height = width / aspectRatio;
  }

  return Rect.fromLTWH(
    (viewport.width - width) / 2,
    (viewport.height - height) / 2,
    width,
    height,
  );
}

String resolveFullscreenMaskSeed({
  String? url,
  ImageProvider<Object>? imageProvider,
}) {
  if (url != null && url.trim().isNotEmpty) {
    return AppImageMask.seedForUrl(url);
  }
  return AppImageMask.seedForProvider(imageProvider);
}

ImageProvider<Object>? resolveFullscreenImageProvider(
  WidgetRef ref, {
  String? url,
  ImageProvider<Object>? imageProvider,
}) {
  if (AppImageMask.enabled) {
    return AppImageMask.imageProviderFor(
      resolveFullscreenMaskSeed(url: url, imageProvider: imageProvider),
    );
  }

  if (imageProvider != null) {
    return imageProvider;
  }

  final resolvedUrl = resolveMediaUrl(
    rawUrl: url,
    baseUrl: ref.read(sessionStoreProvider).baseUrl,
  );
  return resolvedUrl == null ? null : buildRemoteImageProvider(resolvedUrl);
}

class _FullscreenSession {
  _FullscreenSession({
    required this.sourceRect,
    required this.imageProvider,
    required this.aspectRatio,
    required this.pageController,
    this.maskSeed,
    this.galleryItems = const <AppFullscreenImageItem>[],
    this.galleryIndex = 0,
    this.fullscreenImageKey,
    this.onImageIndexChanged,
    this.onImageMenuRequested,
    this.onVisibilityChanged,
  });

  final Rect sourceRect;
  final ImageProvider<Object>? imageProvider;
  final String? maskSeed;
  final double aspectRatio;
  final PageController pageController;
  final List<AppFullscreenImageItem> galleryItems;
  int galleryIndex;
  final Key? fullscreenImageKey;
  final ValueChanged<int>? onImageIndexChanged;
  final void Function(int index, Offset globalPosition)? onImageMenuRequested;
  final ValueChanged<bool>? onVisibilityChanged;
  final Map<int, Offset> activePointers = <int, Offset>{};
  final TransformationController transformController =
      TransformationController();

  _FullscreenPhase phase = _FullscreenPhase.entering;
  Offset translation = Offset.zero;
  Offset? doubleTapPosition;
  bool isZoomed = false;
  bool isMultiTouchActive = false;

  int get itemCount => galleryItems.isEmpty ? 1 : galleryItems.length;

  void dispose() {
    pageController.dispose();
    transformController.dispose();
  }
}

class _AppFullscreenBottomDrawerSession {
  _AppFullscreenBottomDrawerSession({
    required this.completer,
    required this.child,
  });

  final Completer<Object?> completer;
  final Widget child;
  Object? result;
  bool isClosing = false;
}

class AppImageFullscreenHost extends ConsumerStatefulWidget {
  const AppImageFullscreenHost({super.key, required this.child});

  final Widget child;

  static bool startSession(
    BuildContext context, {
    required Rect sourceRect,
    ImageProvider<Object>? imageProvider,
    String? maskSeed,
    required double aspectRatio,
    List<AppFullscreenImageItem> galleryItems =
        const <AppFullscreenImageItem>[],
    int galleryIndex = 0,
    Key? fullscreenImageKey,
    ValueChanged<int>? onImageIndexChanged,
    void Function(int index, Offset globalPosition)? onImageMenuRequested,
    ValueChanged<bool>? onVisibilityChanged,
  }) {
    final host = context
        .findAncestorStateOfType<_AppImageFullscreenHostState>();
    final hasMaskFallback =
        AppImageMask.enabled && maskSeed != null && maskSeed.isNotEmpty;
    if (host == null ||
        host._session != null ||
        aspectRatio <= 0 ||
        (imageProvider == null && !hasMaskFallback)) {
      return false;
    }

    final itemCount = galleryItems.isEmpty ? 1 : galleryItems.length;
    final resolvedIndex = galleryIndex.clamp(0, itemCount - 1).toInt();
    host._openSession(
      _FullscreenSession(
        sourceRect: sourceRect,
        imageProvider: imageProvider,
        maskSeed: maskSeed,
        aspectRatio: aspectRatio,
        pageController: PageController(initialPage: resolvedIndex),
        galleryItems: galleryItems,
        galleryIndex: resolvedIndex,
        fullscreenImageKey: fullscreenImageKey,
        onImageIndexChanged: onImageIndexChanged,
        onImageMenuRequested: onImageMenuRequested,
        onVisibilityChanged: onVisibilityChanged,
      ),
    );
    return true;
  }

  static Future<T?>? showBottomDrawer<T>({
    required BuildContext context,
    required AppFullscreenBottomDrawerBuilder builder,
    Key? drawerKey,
    double heightFactor = 0.9,
    bool ignoreTopSafeArea = false,
    bool showHandle = true,
    EdgeInsetsGeometry? contentPadding,
  }) {
    final host = context
        .findAncestorStateOfType<_AppImageFullscreenHostState>();
    if (host == null || !host.isVisible) {
      return null;
    }
    return host._showBottomDrawer<T>(
      AppBottomDrawerSurface(
        key: drawerKey,
        heightFactor: heightFactor,
        showHandle: showHandle,
        contentPadding: contentPadding,
        includeBottomSafeArea: ignoreTopSafeArea,
        child: Builder(
          builder: (drawerContext) =>
              builder(drawerContext, host._closeBottomDrawer),
        ),
      ),
    );
  }

  @override
  ConsumerState<AppImageFullscreenHost> createState() =>
      _AppImageFullscreenHostState();
}

class _AppImageFullscreenHostState extends ConsumerState<AppImageFullscreenHost>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _transitionDuration = Duration(milliseconds: 180);
  static const Duration _resetDuration = Duration(milliseconds: 140);
  static const Duration _bottomDrawerDuration = Duration(milliseconds: 180);

  late final AnimationController _transitionController;
  late final AnimationController _resetController;
  late final AnimationController _bottomDrawerController;
  _FullscreenSession? _session;
  _AppFullscreenBottomDrawerSession? _bottomDrawerSession;
  Offset _resetFrom = Offset.zero;
  int? _gesturePointer;
  Offset? _gestureStart;
  bool _swipeDismissActive = false;
  bool _isSystemUiHidden = false;

  bool get isVisible => _session != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _transitionController =
        AnimationController(vsync: this, duration: _transitionDuration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && _session != null) {
              _session!.phase = _FullscreenPhase.active;
              if (mounted) {
                setState(() {});
              }
            }
            if (status == AnimationStatus.dismissed &&
                _session?.phase == _FullscreenPhase.exiting) {
              _finalizeDismiss();
            }
          });
    _resetController =
        AnimationController(vsync: this, duration: _resetDuration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              _resetFrom = Offset.zero;
            }
          });
    _bottomDrawerController =
        AnimationController(vsync: this, duration: _bottomDrawerDuration)
          ..addStatusListener((status) {
            final drawer = _bottomDrawerSession;
            if (status == AnimationStatus.dismissed &&
                drawer != null &&
                drawer.isClosing) {
              _completeBottomDrawer(drawer.result);
            }
          });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    _stopResetAnimation();
    final drawerCompleter = _bottomDrawerSession?.completer;
    _bottomDrawerSession = null;
    if (drawerCompleter != null && !drawerCompleter.isCompleted) {
      drawerCompleter.complete(null);
    }
    _session?.dispose();
    unawaited(_setSystemUiHidden(false));
    _bottomDrawerController.dispose();
    _resetController.dispose();
    _transitionController.dispose();
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        _session == null) {
      return false;
    }
    if (_bottomDrawerSession != null) {
      _closeBottomDrawer();
    } else {
      dismiss();
    }
    return true;
  }

  @override
  Future<bool> didPopRoute() async {
    if (_session == null) {
      return false;
    }
    dismiss();
    return true;
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  void _openSession(_FullscreenSession session) {
    _stopResetAnimation();
    _clearPointerGesture();
    _session = session;
    session.transformController.addListener(() => _syncZoomState(session));
    session.onVisibilityChanged?.call(true);
    _transitionController.value = 0;
    _transitionController.forward();
    unawaited(_setSystemUiHidden(true));
    if (mounted) {
      setState(() {});
    }
  }

  void dismiss() {
    final session = _session;
    if (session == null || session.phase == _FullscreenPhase.exiting) {
      return;
    }

    _stopResetAnimation();
    _clearPointerGesture();
    _completeBottomDrawer();
    session.phase = _FullscreenPhase.exiting;
    session.onVisibilityChanged?.call(false);
    _transitionController.reverse(
      from: _transitionController.value.clamp(0.01, 1.0),
    );
    setState(() {});
  }

  Future<void> _setSystemUiHidden(bool hidden) async {
    if (_isSystemUiHidden == hidden) {
      return;
    }
    _isSystemUiHidden = hidden;
    await setImmersiveSystemUi(enabled: hidden);
  }

  void _finalizeDismiss() {
    _stopResetAnimation();
    _clearPointerGesture();
    _completeBottomDrawer();
    final session = _session;
    _session = null;
    session?.dispose();
    unawaited(_setSystemUiHidden(false));
    if (mounted) {
      setState(() {});
    }
  }

  Future<T?> _showBottomDrawer<T>(Widget child) {
    _completeBottomDrawer();
    final completer = Completer<Object?>();
    _bottomDrawerSession = _AppFullscreenBottomDrawerSession(
      completer: completer,
      child: child,
    );
    if (mounted) {
      setState(() {});
    }
    _bottomDrawerController.forward(from: 0);
    return completer.future.then((value) => value as T?);
  }

  void _closeBottomDrawer([Object? result]) {
    final session = _bottomDrawerSession;
    if (session == null || session.isClosing) {
      return;
    }
    session.result = result;
    session.isClosing = true;
    if (_bottomDrawerController.isDismissed) {
      _completeBottomDrawer(result);
      return;
    }
    _bottomDrawerController.reverse();
  }

  void _completeBottomDrawer([Object? result]) {
    final session = _bottomDrawerSession;
    if (session == null) {
      return;
    }
    _bottomDrawerSession = null;
    _bottomDrawerController.value = 0;
    if (!session.completer.isCompleted) {
      session.completer.complete(result);
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final overlay = session == null
        ? const SizedBox.shrink()
        : _buildOverlay(context, session);

    return PopScope<void>(
      canPop: session == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _bottomDrawerSession != null) {
          _closeBottomDrawer();
          return;
        }
        if (!didPop && session != null) {
          dismiss();
        }
      },
      child: Stack(children: [widget.child, overlay, _buildBottomDrawer()]),
    );
  }

  Widget _buildBottomDrawer() {
    final session = _bottomDrawerSession;
    if (session == null) {
      return const SizedBox.shrink();
    }

    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _closeBottomDrawer,
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedBuilder(
              animation: _bottomDrawerController,
              builder: (context, child) {
                final progress = Curves.easeOutCubic.transform(
                  _bottomDrawerController.value,
                );
                return FractionalTranslation(
                  translation: Offset(0, 1 - progress),
                  child: child,
                );
              },
              child: session.child,
            ),
          ),
        ],
      ),
    );
  }
}
