import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/media/providers/media_library_browse_provider.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/providers/storage_connections_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 跨桌面 configuration tab 与移动设置页共享的媒体库列表。
final mediaLibrariesProvider =
    AsyncNotifierProvider<MediaLibraries, List<MediaLibraryDto>>(
      MediaLibraries.new,
      retry: kNoAsyncNotifierRetry,
    );

class MediaLibraries extends AsyncNotifier<List<MediaLibraryDto>> {
  MediaLibrariesApi get _api => ref.read(mediaLibrariesApiProvider);

  @override
  Future<List<MediaLibraryDto>> build() async {
    invalidateOnSessionChange(ref);
    return _api.getLibraries();
  }

  Future<void> reload() async {
    state = const AsyncLoading<List<MediaLibraryDto>>();
    final next = await AsyncValue.guard(_api.getLibraries);
    if (ref.mounted) state = next;
  }

  /// 下拉刷新保留已呈现的列表；失败由调用方显示轻提示。
  Future<String?> refresh() async {
    final fallback = ref
        .read(appLocalizationsProvider)
        .errorMediaLibraryLoadFailed;
    if (state.value == null) {
      await reload();
      return state.hasError
          ? ref.apiErrorMessage(state.error!, fallback: fallback)
          : null;
    }
    try {
      final next = await _api.getLibraries();
      if (ref.mounted) state = AsyncData(next);
      return null;
    } catch (error) {
      return ref.apiErrorMessage(error, fallback: fallback);
    }
  }

  Future<MediaLibraryDto> create(CreateMediaLibraryPayload payload) async {
    final created = await _api.createLibrary(payload);
    upsert(created);
    if (ref.mounted) {
      ref.invalidate(storageConnectionsProvider);
      ref.invalidate(mediaLibraryOverviewListProvider);
    }
    return created;
  }

  Future<MediaLibraryDto> updateLibrary({
    required int libraryId,
    required UpdateMediaLibraryPayload payload,
  }) async {
    final updated = await _api.updateLibrary(
      libraryId: libraryId,
      payload: payload,
    );
    upsert(updated);
    if (ref.mounted) {
      ref.invalidate(mediaLibraryOverviewListProvider);
      ref.invalidate(mediaLibraryDetailProvider(libraryId));
    }
    return updated;
  }

  Future<void> delete(int libraryId, {bool purgeIndex = false}) async {
    await _api.deleteLibrary(libraryId, purgeIndex: purgeIndex);
    if (!ref.mounted) return;
    ref.invalidate(storageConnectionsProvider);
    ref.invalidate(mediaLibraryOverviewListProvider);
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.where((library) => library.id != libraryId).toList(),
    );
  }

  Future<MediaLibraryScanAcceptedDto> triggerScan(
    int libraryId, {
    bool allowEmptyRoot = false,
  }) async {
    final accepted = await _api.triggerScan(
      libraryId,
      allowEmptyRoot: allowEmptyRoot,
    );
    if (ref.mounted) {
      await refresh();
    }
    return accepted;
  }

  void upsert(MediaLibraryDto library) {
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return;
    final index = current.indexWhere((item) => item.id == library.id);
    final next = List<MediaLibraryDto>.from(current);
    if (index < 0) {
      next.insert(0, library);
    } else {
      next[index] = library;
    }
    state = AsyncData(next);
  }
}
