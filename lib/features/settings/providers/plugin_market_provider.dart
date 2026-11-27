import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/release_version.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/data/plugins_api.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 市场插件相对已安装插件的状态。
enum PluginMarketStatus { notInstalled, installed, updateAvailable }

/// 插件市场页状态：索引目录、搜索关键词与逐插件忙碌标记。
@immutable
class PluginMarketState {
  const PluginMarketState({
    required this.catalog,
    this.busyPluginIds = const <String>{},
    this.keyword = '',
  });

  final PluginMarketCatalogDto catalog;

  /// 正在下载安装 / 更新的插件 ID，对应卡片进入忙碌态。
  final Set<String> busyPluginIds;

  final String keyword;

  /// 按关键词过滤后的插件列表；关键词为空时返回全量。
  List<PluginMarketItemDto> get visiblePlugins {
    final query = keyword.trim().toLowerCase();
    if (query.isEmpty) {
      return catalog.plugins;
    }
    return <PluginMarketItemDto>[
      for (final plugin in catalog.plugins)
        if (_matches(plugin, query)) plugin,
    ];
  }

  bool _matches(PluginMarketItemDto plugin, String query) {
    // 搜索匹配所有语言变体（中文名、英文名、中英文简介），关键词过滤不依赖
    // 当前语言，切换界面语言也不需要重新拉取索引。
    return plugin.pluginId.toLowerCase().contains(query) ||
        plugin.author.toLowerCase().contains(query) ||
        plugin.searchTexts.any((text) => text.toLowerCase().contains(query));
  }

  PluginMarketState copyWith({Set<String>? busyPluginIds, String? keyword}) {
    return PluginMarketState(
      catalog: catalog,
      busyPluginIds: busyPluginIds ?? this.busyPluginIds,
      keyword: keyword ?? this.keyword,
    );
  }
}

/// 计算市场条目相对已安装插件版本的状态。
///
/// 已安装版本或市场版本无法解析为三段版本号时按「已安装」处理，
/// 不把解析歧义显示成「可更新」。
PluginMarketStatus pluginMarketStatus(
  PluginMarketItemDto item,
  PluginSummaryDto? installed,
) {
  if (installed == null) {
    return PluginMarketStatus.notInstalled;
  }
  final latestVersion = item.latest?.version;
  if (latestVersion == null) {
    return PluginMarketStatus.installed;
  }
  final installedVersion = ReleaseVersion.tryParse(installed.version);
  final marketVersion = ReleaseVersion.tryParse(latestVersion);
  if (installedVersion == null || marketVersion == null) {
    return PluginMarketStatus.installed;
  }
  return marketVersion.compareTo(installedVersion) > 0
      ? PluginMarketStatus.updateAvailable
      : PluginMarketStatus.installed;
}

/// 插件市场索引与市场安装 / 更新操作的会话级共享状态。
final pluginMarketProvider =
    AsyncNotifierProvider<PluginMarket, PluginMarketState>(
      PluginMarket.new,
      retry: kNoAsyncNotifierRetry,
    );

class PluginMarket extends AsyncNotifier<PluginMarketState>
    with AsyncNotifierDisposeGuardMixin<PluginMarketState> {
  PluginsApi get _api => ref.read(pluginsApiProvider);

  @override
  Future<PluginMarketState> build() async {
    invalidateOnSessionChange(ref);
    attachDisposeGuard();
    return PluginMarketState(catalog: await _fetchCatalog());
  }

  Future<PluginMarketCatalogDto> _fetchCatalog() {
    return _api.fetchMarketCatalog(kPluginMarketIndexUrl);
  }

  Future<void> reload() async {
    final previousKeyword = state.value?.keyword ?? '';
    state = const AsyncLoading<PluginMarketState>();
    final next = await AsyncValue.guard(() async {
      final catalog = await _fetchCatalog();
      return PluginMarketState(catalog: catalog, keyword: previousKeyword);
    });
    if (!isDisposed) {
      state = next;
    }
  }

  void setKeyword(String keyword) {
    final current = state.value;
    if (current == null || current.keyword == keyword) {
      return;
    }
    state = AsyncData(current.copyWith(keyword: keyword));
  }

  /// 下载市场插件安装包并交给后端安装，随后刷新已安装插件列表。
  Future<void> install(PluginMarketItemDto plugin) {
    return _runMarketReleaseAction(plugin, (release, fileBytes) {
      return _api.install(
        fileBytes: fileBytes,
        fileName: _zipFileName(release.downloadUrl),
        sha256: release.sha256,
      );
    });
  }

  /// 下载市场最新版本并交给后端升级，随后刷新已安装插件列表。
  Future<void> upgrade(PluginMarketItemDto plugin) {
    return _runMarketReleaseAction(plugin, (release, fileBytes) {
      return _api.upgrade(
        pluginId: plugin.pluginId,
        update: PluginReleaseUpdate(
          version: release.version,
          notes: '',
          assetUrl: release.downloadUrl,
          assetFileName: _zipFileName(release.downloadUrl),
          sha256: release.sha256,
        ),
        fileBytes: fileBytes,
      );
    });
  }

  Future<void> _runMarketReleaseAction(
    PluginMarketItemDto plugin,
    Future<Object?> Function(PluginMarketReleaseDto release, Uint8List bytes)
    action,
  ) async {
    final release = plugin.latest;
    if (release == null || _isBusy(plugin.pluginId)) {
      return;
    }
    _setBusy(plugin.pluginId, true);
    try {
      final fileBytes = await _api.downloadMarketRelease(release);
      await action(release, fileBytes);
      await ref.read(pluginsProvider.notifier).reload();
    } finally {
      _setBusy(plugin.pluginId, false);
    }
  }

  bool _isBusy(String pluginId) {
    return state.value?.busyPluginIds.contains(pluginId) ?? false;
  }

  void _setBusy(String pluginId, bool busy) {
    if (isDisposed) {
      return;
    }
    final current = state.value;
    if (current == null) {
      return;
    }
    final busyPluginIds = Set<String>.of(current.busyPluginIds);
    if (busy) {
      busyPluginIds.add(pluginId);
    } else {
      busyPluginIds.remove(pluginId);
    }
    state = AsyncData(current.copyWith(busyPluginIds: busyPluginIds));
  }
}

String _zipFileName(String downloadUrl) {
  final segments = Uri.tryParse(downloadUrl)?.pathSegments;
  final name = (segments == null || segments.isEmpty) ? null : segments.last;
  if (name != null && name.toLowerCase().endsWith('.zip')) {
    return name;
  }
  return 'plugin.zip';
}
