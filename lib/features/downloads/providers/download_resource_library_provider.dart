import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/downloads/data/download_dto.dart';
import 'package:sakuramedia/features/downloads/data/download_resource_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_task_center_provider.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

const Object _sentinel = Object();

/// 下载器下拉选项与重投目标：合并下载器配置和所属媒体库名称。
@immutable
class DownloadResourceClientTarget {
  const DownloadResourceClientTarget({
    required this.id,
    required this.name,
    required this.libraryId,
    required this.libraryName,
    required this.supportedSourceKinds,
    this.quotaExhaustedUntil,
    this.quotaExhaustedReason,
  });

  final int id;
  final String name;
  final int libraryId;
  final String libraryName;
  final Set<String> supportedSourceKinds;
  final DateTime? quotaExhaustedUntil;
  final String? quotaExhaustedReason;

  bool get isQuotaExhausted =>
      quotaExhaustedUntil != null &&
      quotaExhaustedUntil!.isAfter(DateTime.now().toUtc());

  bool supportsSourceKind(String sourceKind) =>
      supportedSourceKinds.contains(sourceKind);

  String displayLabel(AppLocalizations l10n) => libraryName.isEmpty
      ? name
      : l10n.downloadResourceClientWithLibrary(name, libraryName);
}

/// 下载器筛选条件：显式区分「全部」「指定下载器」「已删除下载器」。
@immutable
class DownloadResourceClientFilter {
  const DownloadResourceClientFilter.all()
    : clientId = null,
      deletedOnly = false;

  const DownloadResourceClientFilter.client(int id)
    : clientId = id,
      deletedOnly = false;

  const DownloadResourceClientFilter.deletedOnly()
    : clientId = null,
      deletedOnly = true;

  final int? clientId;
  final bool deletedOnly;

  bool get isAll => clientId == null && !deletedOnly;

  @override
  bool operator ==(Object other) =>
      other is DownloadResourceClientFilter &&
      other.clientId == clientId &&
      other.deletedOnly == deletedOnly;

  @override
  int get hashCode => Object.hash(clientId, deletedOnly);
}

@immutable
class DownloadResourceFilterState {
  const DownloadResourceFilterState({
    this.protocols = const <DownloadResourceProtocol>{},
    this.clientFilter = const DownloadResourceClientFilter.all(),
    this.indexerName,
    this.availability,
    this.search = '',
    this.includeBlacklisted = false,
    this.includeFailedOnly = false,
  });

  static const DownloadResourceFilterState initial =
      DownloadResourceFilterState();

  final Set<DownloadResourceProtocol> protocols;
  final DownloadResourceClientFilter clientFilter;
  final String? indexerName;
  final DownloadResourceAvailability? availability;
  final String search;
  final bool includeBlacklisted;
  final bool includeFailedOnly;

  String get normalizedSearch => search.trim();

  bool get isDefault =>
      protocols.isEmpty &&
      clientFilter.isAll &&
      indexerName == null &&
      availability == null &&
      normalizedSearch.isEmpty &&
      !includeBlacklisted &&
      !includeFailedOnly;

  DownloadResourceFilterState copyWith({
    Set<DownloadResourceProtocol>? protocols,
    DownloadResourceClientFilter? clientFilter,
    Object? indexerName = _sentinel,
    Object? availability = _sentinel,
    String? search,
    bool? includeBlacklisted,
    bool? includeFailedOnly,
  }) {
    return DownloadResourceFilterState(
      protocols: protocols ?? this.protocols,
      clientFilter: clientFilter ?? this.clientFilter,
      indexerName: identical(indexerName, _sentinel)
          ? this.indexerName
          : indexerName as String?,
      availability: identical(availability, _sentinel)
          ? this.availability
          : availability as DownloadResourceAvailability?,
      search: search ?? this.search,
      includeBlacklisted: includeBlacklisted ?? this.includeBlacklisted,
      includeFailedOnly: includeFailedOnly ?? this.includeFailedOnly,
    );
  }

  DownloadResourceFilterState toggleProtocol(
    DownloadResourceProtocol protocol,
  ) {
    final next = Set<DownloadResourceProtocol>.of(protocols);
    if (!next.remove(protocol)) {
      next.add(protocol);
    }
    return copyWith(protocols: next);
  }

  @override
  bool operator ==(Object other) =>
      other is DownloadResourceFilterState &&
      setEquals(other.protocols, protocols) &&
      other.clientFilter == clientFilter &&
      other.indexerName == indexerName &&
      other.availability == availability &&
      other.search == search &&
      other.includeBlacklisted == includeBlacklisted &&
      other.includeFailedOnly == includeFailedOnly;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(protocols),
    clientFilter,
    indexerName,
    availability,
    search,
    includeBlacklisted,
    includeFailedOnly,
  );
}

typedef _ResourcePageMeta = ({
  DownloadResourceProtocolCountsDto protocolCounts,
  List<String> availableIndexers,
  bool hasDeletedClients,
});

@immutable
class DownloadResourceLibraryState {
  const DownloadResourceLibraryState({
    required this.paged,
    required this.filter,
    this.protocolCounts = const DownloadResourceProtocolCountsDto(),
    this.availableIndexers = const <String>[],
    this.hasDeletedClients = false,
    this.clients = const <DownloadResourceClientTarget>[],
    this.pendingRecordIds = const <int>{},
  });

  final PagedListState<DownloadResourceItemDto> paged;
  final DownloadResourceFilterState filter;
  final DownloadResourceProtocolCountsDto protocolCounts;
  final List<String> availableIndexers;
  final bool hasDeletedClients;
  final List<DownloadResourceClientTarget> clients;
  final Set<int> pendingRecordIds;

  bool isRecordPending(int recordId) => pendingRecordIds.contains(recordId);

  DownloadResourceLibraryState copyWith({
    PagedListState<DownloadResourceItemDto>? paged,
    DownloadResourceFilterState? filter,
    DownloadResourceProtocolCountsDto? protocolCounts,
    List<String>? availableIndexers,
    bool? hasDeletedClients,
    List<DownloadResourceClientTarget>? clients,
    Set<int>? pendingRecordIds,
  }) {
    return DownloadResourceLibraryState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
      protocolCounts: protocolCounts ?? this.protocolCounts,
      availableIndexers: availableIndexers ?? this.availableIndexers,
      hasDeletedClients: hasDeletedClients ?? this.hasDeletedClients,
      clients: clients ?? this.clients,
      pendingRecordIds: pendingRecordIds ?? this.pendingRecordIds,
    );
  }
}

final downloadResourceLibraryProvider =
    AsyncNotifierProvider<
      DownloadResourceLibraryNotifier,
      DownloadResourceLibraryState
    >(DownloadResourceLibraryNotifier.new, retry: kNoAsyncNotifierRetry);

class DownloadResourceLibraryNotifier
    extends AsyncNotifier<DownloadResourceLibraryState>
    with
        PagedAsyncNotifierMixin<
          DownloadResourceLibraryState,
          DownloadResourceItemDto
        >,
        FilterablePagedAsyncNotifierMixin<
          DownloadResourceLibraryState,
          DownloadResourceItemDto,
          DownloadResourceFilterState
        > {
  static const int _pageSize = 20;

  _ResourcePageMeta? _latestMeta;
  int _fetchToken = 0;
  int _appliedMetaToken = 0;
  int _buildToken = 0;
  bool _isBuilding = false;
  List<DownloadResourceClientTarget>? _pendingClients;

  @override
  int get pageSize => _pageSize;

  @override
  int get loadAllPageSize => 100;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).downloadResourceLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreFailed;

  @override
  DownloadResourceFilterState get initialFilter =>
      DownloadResourceFilterState.initial;

  @override
  DownloadResourceLibraryState applyFilterToState(
    DownloadResourceLibraryState state,
    DownloadResourceFilterState filter,
  ) => state.copyWith(filter: filter);

  @override
  PagedListState<DownloadResourceItemDto> pagedOf(
    DownloadResourceLibraryState s,
  ) => s.paged;

  @override
  DownloadResourceLibraryState applyPaged(
    DownloadResourceLibraryState s,
    PagedListState<DownloadResourceItemDto> paged,
  ) {
    final meta = _latestMeta;
    return s.copyWith(
      paged: paged,
      protocolCounts: meta?.protocolCounts,
      availableIndexers: meta?.availableIndexers,
      hasDeletedClients: meta?.hasDeletedClients,
    );
  }

  @override
  Object? itemKeyOf(DownloadResourceItemDto item) => item.recordId;

  @override
  Future<PaginatedResponseDto<DownloadResourceItemDto>> fetchPage(
    int page,
    int pageSize,
  ) async {
    final filter = activeFilter;
    final fetchToken = ++_fetchToken;
    final response = await ref
        .read(downloadsApiProvider)
        .getDownloadResources(
          page: page,
          pageSize: pageSize,
          protocols: filter.protocols.isEmpty
              ? null
              : [for (final item in filter.protocols) item.apiValue],
          clientId: filter.clientFilter.clientId,
          deletedClientOnly: filter.clientFilter.deletedOnly,
          indexerName: filter.indexerName,
          availability: filter.availability?.apiValue,
          search: filter.normalizedSearch.isEmpty
              ? null
              : filter.normalizedSearch,
          includeBlacklisted: filter.includeBlacklisted,
          includeFailedOnly: filter.includeFailedOnly,
        );
    // 乱序返回的旧筛选/旧页响应不得覆写当前筛选对应的协议计数与索引器元数据。
    if (filter == activeFilter && fetchToken >= _appliedMetaToken) {
      _appliedMetaToken = fetchToken;
      _latestMeta = (
        protocolCounts: response.protocolCounts,
        availableIndexers: response.availableIndexers,
        hasDeletedClients: response.hasDeletedClients,
      );
    }
    return response.page;
  }

  @override
  Future<DownloadResourceLibraryState> build() async {
    invalidateOnSessionChange(ref);
    final previousClients =
        state.value?.clients ?? const <DownloadResourceClientTarget>[];
    final buildToken = ++_buildToken;
    _isBuilding = true;
    _pendingClients = null;
    _latestMeta = null;
    _appliedMetaToken = _fetchToken;
    _loadClientsInBackground(buildToken: buildToken);
    try {
      final paged = await loadInitialPage();
      final meta = _latestMeta;
      final clients = _pendingClients ?? previousClients;
      _pendingClients = null;
      return DownloadResourceLibraryState(
        paged: paged,
        filter: activeFilter,
        protocolCounts:
            meta?.protocolCounts ?? const DownloadResourceProtocolCountsDto(),
        availableIndexers: meta?.availableIndexers ?? const <String>[],
        hasDeletedClients: meta?.hasDeletedClients ?? false,
        clients: clients,
      );
    } finally {
      if (_buildToken == buildToken) {
        _isBuilding = false;
      }
    }
  }

  Future<void> applyFilter(DownloadResourceFilterState next) =>
      applyFilterState(next);

  @override
  Future<String?> refresh() async {
    final results = await Future.wait<Object?>(<Future<Object?>>[
      super.refresh(),
      _refreshClients(),
    ]);
    return results[0] as String?;
  }

  List<DownloadResourceItemDto> loadedResourcesByIds(Set<int> recordIds) {
    final items = state.value?.paged.items;
    if (items == null || recordIds.isEmpty) {
      return const <DownloadResourceItemDto>[];
    }
    return [
      for (final item in items)
        if (recordIds.contains(item.recordId)) item,
    ];
  }

  Future<DownloadRequestResponseDto> redownloadSingle({
    required int recordId,
    required int clientId,
  }) async {
    _setPending(recordId, true);
    try {
      final response = await ref
          .read(downloadsApiProvider)
          .redownloadResource(recordId: recordId, clientId: clientId);
      if (ref.mounted) {
        ref.invalidate(downloadTaskCenterProvider);
        await refresh();
      }
      return response;
    } finally {
      _setPending(recordId, false);
    }
  }

  Future<DownloadResourceBatchRedownloadResultDto> redownloadBatch({
    required List<int> recordIds,
    required int clientId,
    required int submitIntervalSeconds,
    required bool skipExistingMedia,
  }) async {
    final result = await ref
        .read(downloadsApiProvider)
        .batchRedownloadResources(
          recordIds: recordIds,
          clientId: clientId,
          submitIntervalSeconds: submitIntervalSeconds,
          skipExistingMedia: skipExistingMedia,
        );
    if (ref.mounted) {
      ref.invalidate(downloadTaskCenterProvider);
    }
    return result;
  }

  void _setPending(int recordId, bool pending) {
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return;
    final next = Set<int>.of(current.pendingRecordIds);
    final changed = pending ? next.add(recordId) : next.remove(recordId);
    if (changed) {
      state = AsyncData(current.copyWith(pendingRecordIds: next));
    }
  }

  void _loadClientsInBackground({int? buildToken}) {
    _refreshClients(buildToken: buildToken);
  }

  Future<void> _refreshClients({int? buildToken}) async {
    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        ref.read(downloadClientsApiProvider).getClients(),
        ref.read(mediaLibrariesApiProvider).getLibraries(),
      ]);
      if (!ref.mounted) return;
      final clients = results[0] as List<DownloadClientDto>;
      final libraries = results[1] as List<MediaLibraryDto>;
      final libraryNames = <int, String>{
        for (final lib in libraries) lib.id: lib.name,
      };
      final targets = <DownloadResourceClientTarget>[
        for (final client in clients)
          DownloadResourceClientTarget(
            id: client.id,
            name: client.name,
            libraryId: client.libraryId,
            libraryName: libraryNames[client.libraryId] ?? '',
            supportedSourceKinds: client.supportedSourceKinds,
            quotaExhaustedUntil: client.quotaExhaustedUntil,
            quotaExhaustedReason: client.quotaExhaustedReason,
          ),
      ];
      // invalidate 重建期间 state.value 仍保留旧值，必须用 _isBuilding 判断是否暂存到 _pendingClients，
      // 避免把旧数据写回后又被 build() 返回时覆写成空列表。
      if (_isBuilding && (buildToken == null || buildToken == _buildToken)) {
        _pendingClients = targets;
        return;
      }
      final current = state.value;
      if (current == null) {
        _pendingClients = targets;
      } else {
        state = AsyncData(current.copyWith(clients: targets));
      }
    } catch (_) {
      // 下载器/媒体库元数据加载失败时静默降级，不阻断资源库主列表展示。
    }
  }
}

extension DownloadResourceProtocolLabel on DownloadResourceProtocol {
  String label(AppLocalizations l10n) => switch (this) {
    DownloadResourceProtocol.ed2k => l10n.downloadResourceProtocolEd2k,
    DownloadResourceProtocol.magnet => l10n.downloadResourceProtocolMagnet,
    DownloadResourceProtocol.torrentMagnet =>
      l10n.downloadResourceProtocolTorrentMagnet,
    DownloadResourceProtocol.http => l10n.downloadResourceProtocolHttp,
  };
}

extension DownloadResourceAvailabilityLabel on DownloadResourceAvailability {
  String label(AppLocalizations l10n) => switch (this) {
    DownloadResourceAvailability.missing =>
      l10n.downloadResourceAvailabilityMissing,
    DownloadResourceAvailability.available =>
      l10n.downloadResourceAvailabilityAvailable,
    DownloadResourceAvailability.downloading =>
      l10n.downloadResourceAvailabilityDownloading,
  };
}

String downloadResourceIndexerLabel(String indexerName, AppLocalizations l10n) {
  if (indexerName == 'manual') {
    return l10n.downloadResourceFilterManualIndexer;
  }
  return indexerName;
}
