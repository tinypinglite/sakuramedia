import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/data/storage_connections_api.dart';
import 'package:sakuramedia/features/settings/providers/plugin_market_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 配置与插件页加载态占位数据：真实 DTO + [BoneMock] 文案，供 `AppSkeletonizer`
/// 渲染与真实内容同形的静态骨架。

List<StorageConnectionDto> storageConnectionPlaceholders({int count = 3}) {
  return List<StorageConnectionDto>.generate(
    count,
    (index) => StorageConnectionDto(
      id: -1 - index,
      name: BoneMock.words(2),
      providerKey: 'provider',
      providerDisplayName: BoneMock.words(1),
      libraryCount: 0,
    ),
  );
}

List<MediaLibraryDto> mediaLibraryPlaceholders({int count = 4}) {
  return List<MediaLibraryDto>.generate(
    count,
    (index) => MediaLibraryDto(
      id: -1 - index,
      name: BoneMock.words(2),
      providerKey: 'provider',
      createdAt: null,
      updatedAt: null,
    ),
  );
}

/// 占位 Provider：同时声明下载配置字段，让下载器页渲染「可新建」的真实形态。
List<MediaProviderDto> mediaProviderPlaceholders({int count = 1}) {
  return List<MediaProviderDto>.generate(
    count,
    (index) => const MediaProviderDto(
      providerKey: 'provider',
      displayName: 'Provider',
      libraryConfigFields: <ProviderConfigFieldDto>[],
      downloadConfigFields: <ProviderConfigFieldDto>[],
    ),
  );
}

List<DownloadClientDto> downloadClientPlaceholders({int count = 3}) {
  return List<DownloadClientDto>.generate(
    count,
    (index) => DownloadClientDto(
      id: -1 - index,
      name: BoneMock.words(2),
      libraryId: -1 - index,
    ),
  );
}

List<IndexerEntryDto> indexerPlaceholders({int count = 3}) {
  return List<IndexerEntryDto>.generate(
    count,
    (index) => IndexerEntryDto(
      id: -1 - index,
      name: BoneMock.words(2),
      url: 'https://indexer.example.com',
      kind: 'torznab',
      downloadClients: const <IndexerBoundClientDto>[],
    ),
  );
}

/// 插件页加载态占位状态：真实 [PluginsState] + [BoneMock] 文案，
/// 供 `AppSkeletonizer` 渲染与真实插件行同形的静态骨架。
PluginsState pluginsPlaceholderState({int count = 3}) {
  return PluginsState(
    plugins: List<PluginSummaryDto>.generate(
      count,
      (index) => PluginSummaryDto(
        pluginId: 'plugin-$index',
        displayName: BoneMock.words(2),
        version: '1.0.0',
        hostApiVersion: 1,
        enabled: true,
        loadStatus: 'ok',
      ),
    ),
  );
}

/// 插件市场加载态占位状态：真实 [PluginMarketState] + [BoneMock] 文案，
/// 供 `AppSkeletonizer` 渲染与真实市场行同形的静态骨架。
PluginMarketState pluginMarketPlaceholderState({int count = 3}) {
  return PluginMarketState(
    catalog: PluginMarketCatalogDto(
      schemaVersion: 1,
      plugins: List<PluginMarketItemDto>.generate(
        count,
        (index) => PluginMarketItemDto(
          pluginId: 'plugin-$index',
          displayName: BoneMock.words(2),
          description: BoneMock.words(10),
          author: BoneMock.words(1),
          repo: 'example/plugin-$index',
          official: true,
          latest: PluginMarketReleaseDto(
            version: '1.0.0',
            hostApiVersion: 1,
            downloadUrl: 'https://example.com/plugin-$index.zip',
          ),
        ),
      ),
    ),
  );
}
