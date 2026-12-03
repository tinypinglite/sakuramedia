import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/release_version.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/data/plugins_api.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

@immutable
class PluginsState {
  const PluginsState({
    required this.plugins,
    this.busyPluginIds = const <String>{},
    this.updates = const <String, PluginReleaseUpdate>{},
    this.isInstalling = false,
    this.isCheckingUpdates = false,
  });

  final List<PluginSummaryDto> plugins;

  /// 正在执行启停 / 删除的插件 ID，对应行进入忙碌态。
  final Set<String> busyPluginIds;

  /// 已检查到、可直接安装的 Release 更新，以插件 ID 为键。
  final Map<String, PluginReleaseUpdate> updates;

  /// 是否正在上传安装插件包；安装期间禁用其它写操作。
  final bool isInstalling;

  /// 是否正在检查已安装插件的可用更新。
  final bool isCheckingUpdates;

  PluginsState copyWith({
    List<PluginSummaryDto>? plugins,
    Set<String>? busyPluginIds,
    Map<String, PluginReleaseUpdate>? updates,
    bool? isInstalling,
    bool? isCheckingUpdates,
  }) {
    return PluginsState(
      plugins: plugins ?? this.plugins,
      busyPluginIds: busyPluginIds ?? this.busyPluginIds,
      updates: updates ?? this.updates,
      isInstalling: isInstalling ?? this.isInstalling,
      isCheckingUpdates: isCheckingUpdates ?? this.isCheckingUpdates,
    );
  }
}

/// 已安装插件列表与安装 / 启停 / 删除操作的会话级共享状态。
final pluginsProvider = AsyncNotifierProvider<Plugins, PluginsState>(
  Plugins.new,
  retry: kNoAsyncNotifierRetry,
);

/// 当前互动数/评论来源绑定与可绑定插件。
final pluginBindingsProvider = FutureProvider<PluginBindingsDto>((ref) {
  // 插件名与互动数字段文案由后端按请求语言解析，语言切换后需重新拉取。
  ref.watch(appLanguageControllerProvider);
  invalidateOnSessionChange(ref);
  return ref.watch(pluginsApiProvider).getBindings();
});

/// 互动数来源已绑定且当前插件可用。
final statsFeaturesEnabledProvider = Provider<bool>((ref) {
  final bindings = ref.watch(pluginBindingsProvider);
  if (bindings.hasError) return false;
  return bindings.value?.statsSourceAvailable ?? false;
});

/// 评论来源已显式绑定且当前插件可用。
final reviewFeaturesEnabledProvider = Provider<bool>((ref) {
  final bindings = ref.watch(pluginBindingsProvider);
  if (bindings.hasError) return false;
  return bindings.value?.reviewSourceAvailable ?? false;
});

class Plugins extends AsyncNotifier<PluginsState> {
  PluginsApi get _api => ref.read(pluginsApiProvider);

  @override
  Future<PluginsState> build() async {
    // 插件 display_name / load_error 由后端按请求语言解析（读时文案），
    // 语言一变这份快照就过期，必须跟着重拉。
    ref.watch(appLanguageControllerProvider);
    invalidateOnSessionChange(ref);
    return _fetchPlugins();
  }

  Future<void> reload() async {
    state = const AsyncLoading<PluginsState>();
    final next = await AsyncValue.guard(_fetchPlugins);
    if (ref.mounted) {
      state = next;
    }
  }

  Future<PluginsState> _fetchPlugins() async {
    final plugins = await _api.list();
    return PluginsState(plugins: plugins);
  }

  /// 上传安装插件并刷新列表。
  ///
  /// 上传失败会抛异常；上传成功但列表刷新失败时保留旧列表并返回 `false`，
  /// 让 UI 区分「没装上」和「装上了但列表没刷新」两种结果。
  Future<bool> install({
    required Uint8List fileBytes,
    required String fileName,
  }) async {
    final current = state.value;
    if (current == null ||
        current.isInstalling ||
        current.busyPluginIds.isNotEmpty) {
      return false;
    }
    state = AsyncData(current.copyWith(isInstalling: true));
    try {
      await _api.install(fileBytes: fileBytes, fileName: fileName);
    } catch (_) {
      _setInstalling(false);
      rethrow;
    }
    try {
      final next = await _fetchPlugins();
      if (ref.mounted) {
        _applyInstalledPlugins(next.plugins);
      }
      return true;
    } catch (_) {
      _setInstalling(false);
      return false;
    }
  }

  /// 检查已安装插件的可用更新。
  ///
  /// 优先拉取一次插件市场 `index.json` 批量比对版本，避免逐个插件串行请求；
  /// 仅对确实有新版本的市场插件按需补拉 `releaseApiUrl` 获取更新说明，
  /// 不在市场索引中的第三方插件仍通过各自 `releaseApiUrl` 并发查询。
  /// 单个请求失败不影响其他插件，返回值用于让页面提示部分失败。
  Future<bool> checkUpdates() async {
    final current = state.value;
    if (current == null ||
        current.isInstalling ||
        current.isCheckingUpdates ||
        current.busyPluginIds.isNotEmpty) {
      return false;
    }
    if (current.plugins.isEmpty) {
      return true;
    }
    state = AsyncData(current.copyWith(isCheckingUpdates: true));
    final checkedVersions = <String, String>{
      for (final plugin in current.plugins) plugin.pluginId: plugin.version,
    };
    final results = <String, PluginReleaseUpdate?>{};
    var allChecksSucceeded = true;

    Map<String, PluginMarketItemDto>? marketById;
    try {
      final catalog = await _api.fetchMarketCatalog(kPluginMarketIndexUrl);
      marketById = <String, PluginMarketItemDto>{
        for (final item in catalog.plugins)
          if (item.pluginId.isNotEmpty) item.pluginId: item,
      };
    } catch (_) {
      allChecksSucceeded = false;
    }
    if (!ref.mounted) {
      return allChecksSucceeded;
    }

    final notesEnrichTargets = <(PluginSummaryDto, PluginReleaseUpdate)>[];
    final directCheckTargets = <PluginSummaryDto>[];

    for (final plugin in current.plugins) {
      if (marketById != null) {
        final marketItem = marketById[plugin.pluginId];
        if (marketItem != null) {
          final marketUpdate = _resolveMarketUpdate(plugin, marketItem);
          if (marketUpdate == null) {
            results[plugin.pluginId] = null;
          } else if (plugin.releaseApiUrl != null) {
            notesEnrichTargets.add((plugin, marketUpdate));
          } else {
            results[plugin.pluginId] = marketUpdate;
          }
          continue;
        }
        if (plugin.releaseApiUrl != null) {
          directCheckTargets.add(plugin);
        }
      } else {
        // 市场索引不可达时跳过同源 Pages 托管插件，避免向同一故障源发起 N 次超时；
        // 独立第三方 releaseApiUrl 仍照常检查。
        final url = plugin.releaseApiUrl;
        if (url != null && !_isMarketHostedUrl(url)) {
          directCheckTargets.add(plugin);
        }
      }
    }

    await _runBounded(notesEnrichTargets, (target) async {
      final (plugin, fallbackUpdate) = target;
      results[plugin.pluginId] = await _enrichUpdateNotes(
        plugin,
        fallbackUpdate,
      );
    });

    await _runBounded(directCheckTargets, (plugin) async {
      try {
        results[plugin.pluginId] = await _api.checkForUpdate(plugin);
      } catch (_) {
        allChecksSucceeded = false;
      }
    });

    if (ref.mounted) {
      _applyUpdateResults(results, checkedVersions);
    }
    return allChecksSucceeded;
  }

  Future<PluginReleaseUpdate> _enrichUpdateNotes(
    PluginSummaryDto plugin,
    PluginReleaseUpdate fallback,
  ) async {
    try {
      final detailed = await _api.checkForUpdate(plugin);
      if (detailed != null) {
        final detailedVersion = ReleaseVersion.tryParse(detailed.version);
        final fallbackVersion = ReleaseVersion.tryParse(fallback.version);
        if (detailedVersion != null &&
            fallbackVersion != null &&
            detailedVersion.compareTo(fallbackVersion) >= 0) {
          return detailed;
        }
      }
    } catch (_) {
      // 补拉更新说明失败不阻塞升级，回退市场索引里的版本与校验信息。
    }
    return fallback;
  }

  /// 下载 Release zip 并交给后端替换已安装插件；生效时机仍由用户手动重启容器决定。
  Future<void> upgrade(String pluginId) async {
    final current = state.value;
    final update = current?.updates[pluginId];
    if (!_canMutatePlugin(current, pluginId) || update == null) {
      return;
    }
    _setBusy(pluginId, true);
    try {
      final fileBytes = await _api.downloadUpdate(update);
      final version = await _api.upgrade(
        pluginId: pluginId,
        update: update,
        fileBytes: fileBytes,
      );
      _applyUpgrade(pluginId, version);
    } catch (_) {
      _setBusy(pluginId, false);
      rethrow;
    }
  }

  Future<void> setEnabled(String pluginId, bool enabled) async {
    if (!_canMutatePlugin(state.value, pluginId)) {
      return;
    }
    _setBusy(pluginId, true);
    try {
      final updated = await _api.setEnabled(pluginId, enabled: enabled);
      _replacePlugin(updated);
    } catch (_) {
      _setBusy(pluginId, false);
      rethrow;
    }
  }

  Future<void> remove(String pluginId) async {
    final current = state.value;
    if (!_canMutatePlugin(current, pluginId)) {
      return;
    }
    _setBusy(pluginId, true);
    try {
      await _api.remove(pluginId);
      if (ref.mounted) {
        final updates = Map<String, PluginReleaseUpdate>.of(current!.updates)
          ..remove(pluginId);
        state = AsyncData(
          current.copyWith(
            plugins: current.plugins
                .where((plugin) => plugin.pluginId != pluginId)
                .toList(),
            updates: updates,
          ),
        );
      }
    } catch (_) {
      _setBusy(pluginId, false);
      rethrow;
    }
  }

  bool _canMutatePlugin(PluginsState? current, String pluginId) {
    return current != null &&
        !current.isInstalling &&
        !current.isCheckingUpdates &&
        !current.busyPluginIds.contains(pluginId);
  }

  void _setBusy(String pluginId, bool busy) {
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

  void _setInstalling(bool installing) {
    if (!ref.mounted) {
      return;
    }
    final current = state.value;
    if (current == null) {
      return;
    }
    state = AsyncData(current.copyWith(isInstalling: installing));
  }

  /// 把安装后的列表合并进最新状态，避免覆盖检查更新期间得到的更新结果。
  void _applyInstalledPlugins(List<PluginSummaryDto> plugins) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final previousVersions = <String, String>{
      for (final plugin in current.plugins) plugin.pluginId: plugin.version,
    };
    final installedVersions = <String, String>{
      for (final plugin in plugins) plugin.pluginId: plugin.version,
    };
    final updates = Map<String, PluginReleaseUpdate>.of(current.updates)
      ..removeWhere(
        (pluginId, _) =>
            previousVersions[pluginId] != installedVersions[pluginId],
      );
    state = AsyncData(
      current.copyWith(plugins: plugins, updates: updates, isInstalling: false),
    );
  }

  /// 只应用仍对应当前已安装版本的检查结果，避免安装期间回写旧版本更新。
  void _applyUpdateResults(
    Map<String, PluginReleaseUpdate?> results,
    Map<String, String> checkedVersions,
  ) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final installedVersions = <String, String>{
      for (final plugin in current.plugins) plugin.pluginId: plugin.version,
    };
    final updates = Map<String, PluginReleaseUpdate>.of(current.updates);
    for (final entry in results.entries) {
      if (checkedVersions[entry.key] != installedVersions[entry.key]) {
        continue;
      }
      final update = entry.value;
      if (update == null) {
        updates.remove(entry.key);
      } else {
        updates[entry.key] = update;
      }
    }
    state = AsyncData(
      current.copyWith(updates: updates, isCheckingUpdates: false),
    );
  }

  void _replacePlugin(PluginSummaryDto updated) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final busyPluginIds = Set<String>.of(current.busyPluginIds)
      ..remove(updated.pluginId);
    state = AsyncData(
      current.copyWith(
        plugins: <PluginSummaryDto>[
          for (final plugin in current.plugins)
            if (plugin.pluginId == updated.pluginId) updated else plugin,
        ],
        busyPluginIds: busyPluginIds,
      ),
    );
  }

  void _applyUpgrade(String pluginId, String version) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final busyPluginIds = Set<String>.of(current.busyPluginIds)
      ..remove(pluginId);
    final updates = Map<String, PluginReleaseUpdate>.of(current.updates)
      ..remove(pluginId);
    state = AsyncData(
      current.copyWith(
        plugins: <PluginSummaryDto>[
          for (final plugin in current.plugins)
            if (plugin.pluginId == pluginId)
              plugin.copyWith(version: version)
            else
              plugin,
        ],
        busyPluginIds: busyPluginIds,
        updates: updates,
      ),
    );
  }
}

const int _maxConcurrentUpdateChecks = 4;

bool _isMarketHostedUrl(String url) => url.startsWith('$kPluginMarketBaseUrl/');

PluginReleaseUpdate? _resolveMarketUpdate(
  PluginSummaryDto plugin,
  PluginMarketItemDto marketItem,
) {
  final installedVersion = ReleaseVersion.tryParse(plugin.version);
  final release = marketItem.latest;
  if (installedVersion == null ||
      release == null ||
      release.downloadUrl.isEmpty) {
    return null;
  }
  final latestVersion = ReleaseVersion.tryParse(release.version);
  if (latestVersion == null || latestVersion.compareTo(installedVersion) <= 0) {
    return null;
  }
  return release.toReleaseUpdate();
}

Future<void> _runBounded<T>(
  List<T> items,
  Future<void> Function(T item) task,
) async {
  if (items.isEmpty) {
    return;
  }
  var nextIndex = 0;
  final workerCount = items.length < _maxConcurrentUpdateChecks
      ? items.length
      : _maxConcurrentUpdateChecks;
  await Future.wait(
    List<Future<void>>.generate(workerCount, (_) async {
      while (nextIndex < items.length) {
        final item = items[nextIndex++];
        await task(item);
      }
    }),
  );
}
