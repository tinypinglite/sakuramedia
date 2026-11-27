import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sakuramedia/app/app_version_info_state.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';

/// 桌面壳侧边栏折叠状态（会话内跨路由常驻）。
final appShellSidebarCollapsedProvider =
    NotifierProvider<AppShellSidebarCollapsed, bool>(
      AppShellSidebarCollapsed.new,
    );

class AppShellSidebarCollapsed extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() {
    state = !state;
  }
}

typedef AppPackageInfoLoader = Future<PackageInfo> Function();

final appPackageInfoLoaderProvider = Provider<AppPackageInfoLoader>(
  (ref) => PackageInfo.fromPlatform,
);

/// 前后端版本信息。provider 本身常驻，但 [load] 仍由版本 UI 出现时显式
/// 触发，避免仅创建应用容器就请求 `/status`。
final appVersionInfoProvider =
    AsyncNotifierProvider<AppVersionInfo, AppVersionInfoState>(
      AppVersionInfo.new,
      retry: kNoAsyncNotifierRetry,
    );

class AppVersionInfo extends AsyncNotifier<AppVersionInfoState> {
  Future<void>? _loadFuture;
  Future<String>? _frontendVersionFuture;

  @override
  FutureOr<AppVersionInfoState> build() => AppVersionInfoState.initial;

  Future<void> load() {
    final inFlight = _loadFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final next = _loadVersions();
    _loadFuture = next;
    return next.whenComplete(() {
      if (identical(_loadFuture, next)) {
        _loadFuture = null;
      }
    });
  }

  Future<void> _loadVersions() async {
    final results = await Future.wait<String>([
      _frontendVersionFuture ??= _loadFrontendVersion(),
      _loadBackendVersion(),
    ]);
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(
      AppVersionInfoState(
        frontendVersion: results[0],
        backendVersion: results[1],
      ),
    );
  }

  Future<String> _loadFrontendVersion() async {
    try {
      final packageInfo = await ref.read(appPackageInfoLoaderProvider)();
      return packageInfo.version.trim();
    } catch (_) {
      return '';
    }
  }

  Future<String> _loadBackendVersion() async {
    try {
      final status = await ref.read(statusApiProvider).getStatus();
      return status.backendVersion.trim();
    } catch (_) {
      return '';
    }
  }
}
