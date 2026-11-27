import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/data/diagnostic_hints.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/data/system_diagnostics_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 一组诊断项在页面上的分组渲染单位。
///
/// 汇总规则见 [mergeDiagnosticStatuses]。
@immutable
class DiagnosticCategoryState {
  const DiagnosticCategoryState({
    required this.label,
    required this.icon,
    required this.items,
  });

  final String label;
  final IconData icon;
  final List<DiagnosticItemState> items;

  DiagnosticItemStatus get aggregate =>
      mergeDiagnosticStatuses(items.map((item) => item.status));
}

/// 两个宿主各自保留一次诊断会话，避免概览条与独立页互相覆盖运行状态。
enum SystemDiagnosticsHost { overviewStrip, desktopPage }

@immutable
class SystemDiagnosticsState {
  const SystemDiagnosticsState({
    required this.categories,
    required this.isRunning,
    required this.lastRunAt,
  });

  final List<DiagnosticCategoryState> categories;
  final bool isRunning;
  final DateTime? lastRunAt;

  DiagnosticItemStatus get overallStatus =>
      mergeDiagnosticStatuses(categories.map((cat) => cat.aggregate));
  int get unhealthyCount => categories
      .expand((cat) => cat.items)
      .where((item) => item.status == DiagnosticItemStatus.unhealthy)
      .length;
  int get totalItemCount =>
      categories.fold(0, (sum, cat) => sum + cat.items.length);
  int get completedItemCount => categories
      .expand((cat) => cat.items)
      .where(
        (item) =>
            item.status != DiagnosticItemStatus.notTested &&
            item.status != DiagnosticItemStatus.probing,
      )
      .length;
}

/// 一次「组件诊断」检测的调度器。
///
/// 调度算法（[runAll]）：
///   Stage A（基础资源）：媒体库。空 → 后置全部 blocked。
///   Stage B（独立探针，与 A 并行）：元数据源、嵌入服务。
///   Stage C（依赖 A）：索引器 —— 静态校验、绑定核对和真实搜索测试。
///
/// 单项 try/catch 隔离，任何一项抛异常不影响整体流水推进。
final systemDiagnosticsProvider = NotifierProvider.autoDispose
    .family<SystemDiagnostics, SystemDiagnosticsState, SystemDiagnosticsHost>(
      SystemDiagnostics.new,
    );

class SystemDiagnostics extends Notifier<SystemDiagnosticsState> {
  SystemDiagnostics(this.host);

  final SystemDiagnosticsHost host;

  static const _mediaLibraryItemKey = 'media-library';
  static const _metadataSourcesItemKey = 'metadata-sources';
  static const _indexerItemKey = 'indexer';
  static const _joyTagItemKey = 'joytag';

  bool _isRunning = false;
  DateTime? _lastRunAt;
  late List<DiagnosticCategoryState> _categories;

  @override
  SystemDiagnosticsState build() {
    _categories = _buildInitialCategories(
      l10n: ref.read(appLocalizationsProvider),
    );
    return _snapshot();
  }

  void _publish() {
    if (ref.mounted) state = _snapshot();
  }

  SystemDiagnosticsState _snapshot() => SystemDiagnosticsState(
    categories: _categories,
    isRunning: _isRunning,
    lastRunAt: _lastRunAt,
  );

  /// 幂等：正在跑就直接 return。
  Future<void> runAll() async {
    if (_isRunning) return;
    final l10n = ref.read(appLocalizationsProvider);
    _isRunning = true;
    _categories = _buildInitialCategories(
      l10n: l10n,
      status: DiagnosticItemStatus.probing,
    );
    _publish();

    // Stage A + Stage B 完全并发（独立项互不依赖）。
    final mediaLibraryFuture = _probeMediaLibrary(l10n);
    final metadataSourcesFuture = _probeMetadataSources(l10n);
    final joyTagFuture = _probeJoyTag(l10n);

    final mediaLibrary = await mediaLibraryFuture;
    _replaceItem(l10n.diagnosticCategoryBasicResources, mediaLibrary);
    _publish();

    // Stage C：媒体库不通 → 索引器 blocked。
    final indexerItem = mediaLibrary.status != DiagnosticItemStatus.healthy
        ? DiagnosticItemState.blocked(
            kind: DiagnosticItemKind.indexer,
            itemKey: _indexerItemKey,
            displayName: l10n.diagnosticItemIndexer,
            blockedByLabel: l10n.diagnosticItemMediaLibrary,
            summary: l10n.diagnosticBlockedWaiting(
              l10n.diagnosticItemMediaLibrary,
            ),
          )
        : await _probeIndexer(l10n);
    _replaceCategoryItems(l10n.diagnosticCategoryDownloadAndIndexing, [
      indexerItem,
    ]);
    _publish();

    // 收 stage B。
    await metadataSourcesFuture;
    final joyTag = await joyTagFuture;
    _replaceCategoryItems(l10n.diagnosticCategoryIntelligence, [joyTag]);

    _isRunning = false;
    _lastRunAt = DateTime.now();
    _publish();
  }

  // --------- 单项探针 ---------

  Future<DiagnosticItemState> _probeMediaLibrary(AppLocalizations l10n) async {
    final started = DateTime.now();
    DiagnosticItemState unhealthy(
      DiagnosticHint hint,
      String summary, {
      int? elapsedMs,
    }) => _fromHint(
      kind: DiagnosticItemKind.mediaLibrary,
      itemKey: _mediaLibraryItemKey,
      displayName: l10n.diagnosticItemMediaLibrary,
      status: DiagnosticItemStatus.unhealthy,
      hint: hint,
      elapsedMs: elapsedMs,
      summary: summary,
    );

    try {
      final libraries = await ref
          .read(mediaLibrariesApiProvider)
          .getLibraries();
      final elapsed = DateTime.now().difference(started).inMilliseconds;
      if (libraries.isEmpty) {
        return unhealthy(
          mediaLibraryEmptyHint(l10n),
          l10n.diagnosticMediaLibraryNoneConfigured,
          elapsedMs: elapsed,
        );
      }
      return DiagnosticItemState.healthy(
        kind: DiagnosticItemKind.mediaLibrary,
        itemKey: _mediaLibraryItemKey,
        displayName: l10n.diagnosticItemMediaLibrary,
        elapsedMs: elapsed,
        summary: _mediaLibrarySummary(libraries, l10n),
      );
    } catch (error) {
      // 请求本身失败 ≠ 没配媒体库，用另一份 hint，否则会误导用户去建媒体库。
      return unhealthy(
        mediaLibraryProbeFailedHint(l10n),
        _shortenError(
          ref.apiErrorMessage(
            error,
            fallback: l10n.diagnosticErrorMediaLibraryLoadFailed,
          ),
        ),
      );
    }
  }

  /// 元数据源列表决定本次要跑哪些插件；列表本身失败和“没有启用插件”是
  /// 两种不同状态，不能混成同一个错误。
  Future<void> _probeMetadataSources(AppLocalizations l10n) async {
    final started = DateTime.now();
    final List<MetadataSourceDto> sources;
    try {
      sources = await ref.read(metadataSourcesApiProvider).list();
    } catch (error) {
      _replaceCategoryItems(l10n.diagnosticCategoryMetadataSources, [
        _fromHint(
          kind: DiagnosticItemKind.metadataSource,
          itemKey: _metadataSourcesItemKey,
          displayName: l10n.diagnosticItemMetadataSources,
          status: DiagnosticItemStatus.unhealthy,
          hint: metadataSourcesProbeFailedHint(l10n),
          elapsedMs: DateTime.now().difference(started).inMilliseconds,
          summary: _shortenError(
            ref.apiErrorMessage(
              error,
              fallback: l10n.diagnosticErrorMetadataSourcesLoadFailed,
            ),
          ),
        ),
      ]);
      _publish();
      return;
    }

    final usableSources = sources
        .where((source) => source.pluginId.trim().isNotEmpty)
        .toList();
    if (usableSources.isEmpty) {
      _replaceCategoryItems(l10n.diagnosticCategoryMetadataSources, [
        _fromHint(
          kind: DiagnosticItemKind.metadataSource,
          itemKey: _metadataSourcesItemKey,
          displayName: l10n.diagnosticItemMetadataSources,
          status: DiagnosticItemStatus.warning,
          hint: metadataSourcesEmptyHint(l10n),
          summary: l10n.diagnosticMetadataSourcesEmptySummary,
        ),
      ]);
      _publish();
      return;
    }

    _replaceCategoryItems(l10n.diagnosticCategoryMetadataSources, [
      for (final source in usableSources)
        DiagnosticItemState.probing(
          kind: DiagnosticItemKind.metadataSource,
          itemKey: _metadataSourceItemKey(source),
          displayName: _metadataSourceName(source),
        ),
    ]);
    _publish();

    await Future.wait<void>(
      usableSources.map((source) async {
        final item = await _probeMetadataSource(source, l10n);
        _replaceItem(l10n.diagnosticCategoryMetadataSources, item);
        _publish();
      }),
    );
  }

  Future<DiagnosticItemState> _probeMetadataSource(
    MetadataSourceDto source,
    AppLocalizations l10n,
  ) async {
    final started = DateTime.now();
    final itemKey = _metadataSourceItemKey(source);
    final displayName = _metadataSourceName(source);
    DiagnosticItemState fromHint(
      DiagnosticItemStatus status,
      DiagnosticHint hint,
      String summary,
      int elapsedMs,
    ) => _fromHint(
      kind: DiagnosticItemKind.metadataSource,
      itemKey: itemKey,
      displayName: displayName,
      status: status,
      hint: hint,
      elapsedMs: elapsedMs,
      summary: summary,
    );

    try {
      final result = await ref
          .read(pluginsApiProvider)
          .testCapability(source.pluginId, PluginTestCapability.metadata);
      final elapsedMs = result.durationMs > 0
          ? result.durationMs
          : DateTime.now().difference(started).inMilliseconds;
      switch (result.status) {
        case PluginTestStatus.ok:
          final metadata = result.metadata;
          if (metadata == null) {
            return fromHint(
              DiagnosticItemStatus.unhealthy,
              metadataSourceFailedHint(l10n),
              l10n.diagnosticMetadataSourceFailedSummary,
              elapsedMs,
            );
          }
          return DiagnosticItemState.healthy(
            kind: DiagnosticItemKind.metadataSource,
            itemKey: itemKey,
            displayName: displayName,
            elapsedMs: elapsedMs,
            summary: l10n.diagnosticMetadataSourceSummary(
              metadata.title.trim().isEmpty ? displayName : metadata.title,
              metadata.actorCount,
              metadata.tagCount,
              metadata.imageCount,
            ),
          );
        case PluginTestStatus.empty:
          return fromHint(
            DiagnosticItemStatus.warning,
            metadataSourceEmptyHint(l10n),
            l10n.diagnosticMetadataSourceEmptySummary(
              result.movieNumber.trim().isEmpty
                  ? l10n.diagnosticItemMetadataSources
                  : result.movieNumber,
            ),
            elapsedMs,
          );
        case PluginTestStatus.failed:
          final message = result.errorMessage?.trim() ?? '';
          return fromHint(
            DiagnosticItemStatus.unhealthy,
            metadataSourceFailedHint(l10n),
            message.isEmpty
                ? l10n.diagnosticMetadataSourceFailedSummary
                : _shortenError(message),
            elapsedMs,
          );
      }
    } catch (error) {
      return fromHint(
        DiagnosticItemStatus.unhealthy,
        metadataSourceRequestFailedHint(l10n),
        _shortenError(
          ref.apiErrorMessage(
            error,
            fallback: l10n.diagnosticCheckRequestFailed,
          ),
        ),
        DateTime.now().difference(started).inMilliseconds,
      );
    }
  }

  String _metadataSourceItemKey(MetadataSourceDto source) =>
      'metadata-source-${source.pluginId.trim()}';

  String _metadataSourceName(MetadataSourceDto source) {
    final displayName = source.displayName.trim();
    return displayName.isEmpty ? source.pluginId.trim() : displayName;
  }

  Future<DiagnosticItemState> _probeIndexer(AppLocalizations l10n) async {
    DiagnosticItemState unhealthy(
      DiagnosticHint hint,
      String summary, {
      int? elapsedMs,
    }) => _fromHint(
      kind: DiagnosticItemKind.indexer,
      itemKey: _indexerItemKey,
      displayName: l10n.diagnosticItemIndexer,
      status: DiagnosticItemStatus.unhealthy,
      hint: hint,
      elapsedMs: elapsedMs,
      summary: summary,
    );

    final hints = indexerHints(l10n);
    try {
      final indexerApi = ref.read(indexerSettingsApiProvider);
      final settings = await indexerApi.getSettings();
      final clients = await ref.read(downloadClientsApiProvider).getClients();
      final hintKey = resolveIndexerConfigHintKey(
        settings: settings,
        existingClients: clients,
      );
      if (hintKey != null) {
        return unhealthy(
          hints[hintKey] ?? hints['torznab-request-error']!,
          _indexerSummary(hintKey, l10n),
        );
      }

      final result = await indexerApi.testConnection();
      if (result.healthy) {
        return DiagnosticItemState.healthy(
          kind: DiagnosticItemKind.indexer,
          itemKey: _indexerItemKey,
          displayName: l10n.diagnosticItemIndexer,
          elapsedMs: result.elapsedMs,
          summary: _indexerConnectionSummary(result, l10n),
        );
      }
      final connectionHintKey = resolveIndexerConnectionHintKey(
        result.error?.type,
      );
      return unhealthy(
        hints[connectionHintKey]!,
        _indexerConnectionErrorSummary(result, l10n),
        elapsedMs: result.elapsedMs,
      );
    } catch (_) {
      return unhealthy(
        hints['torznab-request-error']!,
        l10n.diagnosticIndexerConfigOrConnectionFailed,
      );
    }
  }

  Future<DiagnosticItemState> _probeJoyTag(AppLocalizations l10n) async {
    final started = DateTime.now();
    DiagnosticItemState unhealthy(
      DiagnosticHint hint,
      String summary, {
      int? elapsedMs,
    }) => _fromHint(
      kind: DiagnosticItemKind.joyTag,
      itemKey: _joyTagItemKey,
      displayName: l10n.diagnosticItemEmbeddingService,
      status: DiagnosticItemStatus.unhealthy,
      hint: hint,
      elapsedMs: elapsedMs,
      summary: summary,
    );

    final StatusImageSearchDto status;
    try {
      status = await ref.read(statusApiProvider).getImageSearchStatus();
    } catch (error) {
      return unhealthy(
        joyTagHints(l10n)['status-unavailable']!,
        _shortenError(
          ref.apiErrorMessage(
            error,
            fallback: l10n.diagnosticCheckRequestFailed,
          ),
        ),
      );
    }
    if (!status.enabled) {
      return DiagnosticItemState.disabled(
        kind: DiagnosticItemKind.joyTag,
        itemKey: _joyTagItemKey,
        displayName: l10n.diagnosticItemEmbeddingService,
        summary: l10n.diagnosticEmbeddingDisabledSummary,
      );
    }
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (status.embeddingService.healthy) {
      final spaceId = status.embeddingService.spaceId;
      final dimension = status.embeddingService.dimension;
      return DiagnosticItemState.healthy(
        kind: DiagnosticItemKind.joyTag,
        itemKey: _joyTagItemKey,
        displayName: l10n.diagnosticItemEmbeddingService,
        elapsedMs: elapsed,
        summary: spaceId == null || spaceId.isEmpty
            ? l10n.diagnosticEmbeddingHealthySummary
            : dimension == null
            ? l10n.diagnosticEmbeddingSpace(spaceId)
            : l10n.diagnosticEmbeddingSpaceWithDimension(spaceId, dimension),
      );
    }
    return unhealthy(
      joyTagHints(l10n)['unhealthy']!,
      // 后端带了失败原因，直接透出去比"模型未就绪"有用。
      _shortenError(
        status.embeddingService.error ?? l10n.diagnosticEmbeddingModelNotReady,
      ),
      elapsedMs: elapsed,
    );
  }

  // --------- 内部辅助 ---------

  DiagnosticItemState _fromHint({
    required DiagnosticItemKind kind,
    required String itemKey,
    required String displayName,
    required DiagnosticItemStatus status,
    required DiagnosticHint hint,
    int? elapsedMs,
    String? summary,
  }) {
    return DiagnosticItemState(
      kind: kind,
      itemKey: itemKey,
      displayName: displayName,
      status: status,
      elapsedMs: elapsedMs,
      summary: summary,
      cause: hint.cause,
      fixHint: hint.fixHint,
      fixTarget: hint.fixTarget,
    );
  }

  /// 在 [categoryLabel] 分类里，按 `(kind, itemKey)` 命中并替换单个 item，
  /// 其余 item 保持不变。
  void _replaceItem(String categoryLabel, DiagnosticItemState next) {
    final category = _categories.firstWhere(
      (cat) => cat.label == categoryLabel,
    );
    _replaceCategoryItems(categoryLabel, [
      for (final item in category.items)
        if (item.kind == next.kind && item.itemKey == next.itemKey)
          next
        else
          item,
    ]);
  }

  /// 整体替换 [categoryLabel] 分类的 item 列表。
  void _replaceCategoryItems(
    String categoryLabel,
    List<DiagnosticItemState> items,
  ) {
    _categories = [
      for (final cat in _categories)
        if (cat.label == categoryLabel)
          DiagnosticCategoryState(
            label: cat.label,
            icon: cat.icon,
            items: items,
          )
        else
          cat,
    ];
  }

  List<DiagnosticCategoryState> _buildInitialCategories({
    required AppLocalizations l10n,
    DiagnosticItemStatus status = DiagnosticItemStatus.notTested,
  }) {
    final specs = [
      (
        l10n.diagnosticCategoryBasicResources,
        Icons.folder_special_outlined,
        DiagnosticItemKind.mediaLibrary,
        _mediaLibraryItemKey,
        l10n.diagnosticItemMediaLibrary,
      ),
      (
        l10n.diagnosticCategoryMetadataSources,
        Icons.travel_explore_rounded,
        DiagnosticItemKind.metadataSource,
        _metadataSourcesItemKey,
        l10n.diagnosticItemMetadataSources,
      ),
      (
        l10n.diagnosticCategoryDownloadAndIndexing,
        Icons.download_outlined,
        DiagnosticItemKind.indexer,
        _indexerItemKey,
        l10n.diagnosticItemIndexer,
      ),
      (
        l10n.diagnosticCategoryIntelligence,
        Icons.psychology_outlined,
        DiagnosticItemKind.joyTag,
        _joyTagItemKey,
        l10n.diagnosticItemEmbeddingService,
      ),
    ];

    return [
      for (final (label, icon, kind, key, name) in specs)
        DiagnosticCategoryState(
          label: label,
          icon: icon,
          items: [
            DiagnosticItemState(
              kind: kind,
              itemKey: key,
              displayName: name,
              status: status,
            ),
          ],
        ),
    ];
  }

  String _mediaLibrarySummary(
    List<MediaLibraryDto> libraries,
    AppLocalizations l10n,
  ) {
    if (libraries.length == 1) {
      return l10n.diagnosticMediaLibraryOneAvailable(libraries.first.name);
    }
    return l10n.diagnosticMediaLibraryAvailable(libraries.length.toString());
  }

  String _indexerSummary(String hintKey, AppLocalizations l10n) =>
      switch (hintKey) {
        'entries-empty' => l10n.diagnosticIndexerNoneConfigured,
        'entry-url-invalid' => l10n.diagnosticIndexerInvalidUrl,
        'entry-client-missing' => l10n.diagnosticIndexerClientMissing,
        'entry-client-stale' => l10n.diagnosticIndexerClientStale,
        _ => l10n.diagnosticIndexerConfigIssue,
      };

  String _indexerConnectionSummary(
    IndexerConnectionTestResultDto result,
    AppLocalizations l10n,
  ) {
    if (result.resultCount == 0) {
      return l10n.diagnosticIndexerConnectedNoResults(
        result.indexersChecked.toString(),
      );
    }
    return l10n.diagnosticIndexerConnectedWithResults(
      result.indexersChecked.toString(),
      result.resultCount.toString(),
    );
  }

  String _indexerConnectionErrorSummary(
    IndexerConnectionTestResultDto result,
    AppLocalizations l10n,
  ) {
    final message = result.error?.message ?? '';
    if (message.trim().isNotEmpty) {
      return _shortenError(message);
    }
    return result.error?.type == 'no_indexers_configured'
        ? l10n.diagnosticIndexerNoneSaved
        : l10n.diagnosticTorznabTestFailed;
  }

  String _shortenError(String message) {
    final trimmed = message.trim();
    if (trimmed.length <= 40) return trimmed;
    return '${trimmed.substring(0, 40)}…';
  }
}
