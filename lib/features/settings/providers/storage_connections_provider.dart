import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/settings/data/storage_connections_api.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

final storageProviderCatalogProvider =
    AsyncNotifierProvider<StorageProviderCatalog, List<StorageProviderCatalogDto>>(
      StorageProviderCatalog.new,
      retry: kNoAsyncNotifierRetry,
    );

class StorageProviderCatalog
    extends AsyncNotifier<List<StorageProviderCatalogDto>> {
  StorageConnectionsApi get _api => ref.read(storageConnectionsApiProvider);

  @override
  Future<List<StorageProviderCatalogDto>> build() {
    invalidateOnSessionChange(ref);
    return _api.getProviders();
  }

  Future<void> reload() async {
    state = const AsyncLoading<List<StorageProviderCatalogDto>>();
    final next = await AsyncValue.guard(_api.getProviders);
    if (ref.mounted) state = next;
  }
}

final storageConnectionsProvider =
    AsyncNotifierProvider<StorageConnections, List<StorageConnectionDto>>(
      StorageConnections.new,
      retry: kNoAsyncNotifierRetry,
    );

class StorageConnections extends AsyncNotifier<List<StorageConnectionDto>> {
  StorageConnectionsApi get _api => ref.read(storageConnectionsApiProvider);

  @override
  Future<List<StorageConnectionDto>> build() {
    invalidateOnSessionChange(ref);
    return _api.getConnections();
  }

  Future<void> reload() async {
    state = const AsyncLoading<List<StorageConnectionDto>>();
    final next = await AsyncValue.guard(_api.getConnections);
    if (ref.mounted) state = next;
  }

  Future<String?> refresh() async {
    final fallback = ref
        .read(appLocalizationsProvider)
        .storageConnectionLoadFailed;
    try {
      final next = await _api.getConnections();
      if (ref.mounted) state = AsyncData(next);
      return null;
    } catch (error) {
      return ref.apiErrorMessage(error, fallback: fallback);
    }
  }

  Future<StorageConnectionDto> create(
    CreateStorageConnectionPayload payload,
  ) async {
    final created = await _api.createConnection(payload);
    if (ref.mounted) {
      final current = state.value;
      if (current != null) {
        state = AsyncData(<StorageConnectionDto>[created, ...current]);
      }
    }
    return created;
  }

  Future<StorageConnectionDto> updateConnection({
    required int connectionId,
    required UpdateStorageConnectionPayload payload,
  }) async {
    final updated = await _api.updateConnection(
      connectionId: connectionId,
      payload: payload,
    );
    if (ref.mounted) {
      final current = state.value;
      if (current != null) {
        final next = List<StorageConnectionDto>.from(current);
        final idx = next.indexWhere((c) => c.id == updated.id);
        if (idx >= 0) {
          final previous = next[idx];
          next[idx] =
              (updated.spaceUsage == null && previous.spaceUsage != null)
              ? StorageConnectionDto(
                  id: updated.id,
                  name: updated.name,
                  providerKey: updated.providerKey,
                  providerDisplayName: updated.providerDisplayName,
                  connectionConfig: updated.connectionConfig,
                  accountKey: updated.accountKey,
                  libraryCount: updated.libraryCount,
                  supportsExternalScan: updated.supportsExternalScan,
                  supportsExternalScanSidecars:
                      updated.supportsExternalScanSidecars,
                  supportsConnectionBrowse: updated.supportsConnectionBrowse,
                  spaceUsage: previous.spaceUsage,
                  createdAt: updated.createdAt,
                  updatedAt: updated.updatedAt,
                )
              : updated;
        } else {
          next.insert(0, updated);
        }
        state = AsyncData(next);
      }
    }
    return updated;
  }

  Future<void> delete(int connectionId) async {
    await _api.deleteConnection(connectionId);
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.where((c) => c.id != connectionId).toList());
  }
}
