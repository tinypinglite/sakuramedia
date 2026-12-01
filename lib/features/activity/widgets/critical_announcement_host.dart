import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/activity/providers/announcement_feed_provider.dart';
import 'package:sakuramedia/features/activity/widgets/announcement_dialogs.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

class CriticalAnnouncementHost extends ConsumerStatefulWidget {
  const CriticalAnnouncementHost({
    super.key,
    required this.sessionStore,
    required this.navigatorKey,
    required this.isLoginPage,
    required this.child,
  });

  final SessionStore sessionStore;
  final GlobalKey<NavigatorState> navigatorKey;
  final bool Function() isLoginPage;
  final Widget child;

  @override
  ConsumerState<CriticalAnnouncementHost> createState() =>
      _CriticalAnnouncementHostState();
}

class _CriticalAnnouncementHostState
    extends ConsumerState<CriticalAnnouncementHost> {
  late SessionStore _sessionStore;
  late bool _wasAuthenticated;
  Timer? _refreshTimer;
  RouterDelegate<Object?>? _listenedRouterDelegate;
  bool _isShowing = false;
  bool _checkScheduled = false;

  @override
  void initState() {
    super.initState();
    _bindSessionStore();
    _refreshTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      ref.read(announcementFeedProvider.notifier).load();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_sessionStore.hasSession) {
        ref.read(announcementFeedProvider.notifier).load();
      }
      _scheduleCheck();
    });
  }

  @override
  void didUpdateWidget(covariant CriticalAnnouncementHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionStore == widget.sessionStore) {
      return;
    }
    oldWidget.sessionStore.removeListener(_handleSessionChanged);
    _bindSessionStore();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _clearRouteListener();
    _sessionStore.removeListener(_handleSessionChanged);
    super.dispose();
  }

  void _bindSessionStore() {
    _sessionStore = widget.sessionStore;
    _wasAuthenticated = _sessionStore.hasSession;
    _sessionStore.addListener(_handleSessionChanged);
  }

  void _handleSessionChanged() {
    final isAuthenticated = _sessionStore.hasSession;
    if (isAuthenticated && !_wasAuthenticated) {
      ref.read(announcementFeedProvider.notifier).load();
    } else if (!isAuthenticated && _wasAuthenticated) {
      _clearRouteListener();
      ref.read(announcementFeedProvider.notifier).reset();
    }
    _wasAuthenticated = isAuthenticated;
  }

  void _scheduleCheck() {
    if (_checkScheduled || _isShowing || !mounted) {
      return;
    }
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (mounted) {
        _showCriticalIfNeeded();
      }
    });
  }

  void _listenForRouteExit(BuildContext overlayContext) {
    RouterDelegate<Object?>? delegate;
    overlayContext.visitAncestorElements((element) {
      final ancestorWidget = element.widget;
      if (ancestorWidget is Router) {
        delegate = ancestorWidget.routerDelegate;
        return false;
      }
      return true;
    });
    if (delegate == null || identical(_listenedRouterDelegate, delegate)) {
      return;
    }
    _clearRouteListener();
    _listenedRouterDelegate = delegate;
    delegate!.addListener(_handleRouteChanged);
  }

  void _handleRouteChanged() {
    if (!mounted) {
      _clearRouteListener();
      return;
    }
    if (widget.isLoginPage()) {
      return;
    }
    _clearRouteListener();
    if (_sessionStore.hasSession &&
        ref.read(announcementFeedProvider).criticalUnacknowledged.isNotEmpty) {
      _scheduleCheck();
    }
  }

  void _clearRouteListener() {
    _listenedRouterDelegate?.removeListener(_handleRouteChanged);
    _listenedRouterDelegate = null;
  }

  Future<void> _showCriticalIfNeeded() async {
    if (_isShowing || !_sessionStore.hasSession || !mounted) {
      return;
    }
    final overlayContext = widget.navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null) {
      return;
    }
    if (widget.isLoginPage()) {
      _listenForRouteExit(overlayContext);
      return;
    }
    _clearRouteListener();
    final announcements = ref
        .read(announcementFeedProvider)
        .criticalUnacknowledged;
    if (announcements.isEmpty) {
      return;
    }

    _isShowing = true;
    final ids = [for (final announcement in announcements) announcement.id];
    try {
      await showAppAdaptiveModal<void>(
        context: overlayContext,
        modalKey: const Key('critical-announcements-dialog'),
        desktopWidth: 520,
        mobileHeightFactor: 0.42,
        barrierDismissible: false,
        enableDrag: false,
        showDesktopCloseButton: false,
        showDrawerHandle: false,
        builder: (_) => CriticalAnnouncementsDialog(
          announcements: announcements,
          onAcknowledge: () async {
            await ref
                .read(announcementFeedProvider.notifier)
                .acknowledgeCritical(ids);
          },
          onOpenLink: (url) => openAnnouncementLink(overlayContext, ref, url),
        ),
      );
    } finally {
      _isShowing = false;
      if (mounted) {
        _scheduleCheck();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AnnouncementFeedState>(announcementFeedProvider, (_, next) {
      if (next.criticalUnacknowledged.isNotEmpty) {
        _scheduleCheck();
      }
    });
    return widget.child;
  }
}
