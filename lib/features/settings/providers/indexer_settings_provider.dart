import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

@immutable
class IndexerSettingsState {
  const IndexerSettingsState({
    required this.saved,
    required this.draft,
    this.isSaving = false,
  });

  factory IndexerSettingsState.fromDto(IndexerSettingsDto value) =>
      IndexerSettingsState(saved: value, draft: value);

  final IndexerSettingsDto saved;
  final IndexerSettingsDto draft;
  final bool isSaving;

  bool get isDirty => !listEquals(saved.indexers, draft.indexers);

  IndexerSettingsState copyWith({IndexerSettingsDto? draft, bool? isSaving}) {
    return IndexerSettingsState(
      saved: saved,
      draft: draft ?? this.draft,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}

/// 索引器设置的共享远端快照与草稿。
///
/// 下载器列表由 [downloadClientsProvider] 独立提供，避免下载器更新时重建并丢弃
/// 尚未保存的索引器草稿。
final indexerSettingsProvider =
    AsyncNotifierProvider<IndexerSettings, IndexerSettingsState>(
      IndexerSettings.new,
      retry: kNoAsyncNotifierRetry,
    );

class IndexerSettings extends AsyncNotifier<IndexerSettingsState> {
  IndexerSettingsApi get _api => ref.read(indexerSettingsApiProvider);

  @override
  Future<IndexerSettingsState> build() async {
    invalidateOnSessionChange(ref);
    return IndexerSettingsState.fromDto(await _api.getSettings());
  }

  Future<void> reload() async {
    state = const AsyncLoading<IndexerSettingsState>();
    final next = await AsyncValue.guard(
      () async => IndexerSettingsState.fromDto(await _api.getSettings()),
    );
    if (ref.mounted) state = next;
  }

  /// 刷新失败时保留当前草稿，避免下拉刷新打断用户正在编辑的内容。
  Future<String?> refresh() async {
    final fallback = ref.read(appLocalizationsProvider).errorIndexerLoadFailed;
    if (state.value == null) {
      await reload();
      return state.hasError
          ? ref.apiErrorMessage(state.error!, fallback: fallback)
          : null;
    }
    try {
      final settings = await _api.getSettings();
      if (ref.mounted) {
        state = AsyncData(IndexerSettingsState.fromDto(settings));
      }
      return null;
    } catch (error) {
      return ref.apiErrorMessage(error, fallback: fallback);
    }
  }

  void updateDraft({List<IndexerEntryDto>? indexers}) {
    final current = state.value;
    if (current == null || current.isSaving) return;
    state = AsyncData(
      current.copyWith(
        draft: IndexerSettingsDto(indexers: indexers ?? current.draft.indexers),
      ),
    );
  }

  Future<IndexerSettingsDto> _saveIndexers(
    List<IndexerEntryDto> indexers,
  ) async {
    final current = state.value;
    if (current == null || current.isSaving) {
      return current?.saved ??
          const IndexerSettingsDto(indexers: <IndexerEntryDto>[]);
    }
    state = AsyncData(current.copyWith(isSaving: true));
    try {
      final saved = await _api.updateSettings(
        UpdateIndexerSettingsPayload(indexers: indexers),
      );
      if (ref.mounted) {
        state = AsyncData(IndexerSettingsState.fromDto(saved));
      }
      return saved;
    } catch (_) {
      if (ref.mounted) state = AsyncData(current.copyWith(isSaving: false));
      rethrow;
    }
  }

  Future<IndexerSettingsDto> save() async {
    final current = state.value;
    if (current == null || current.isSaving) {
      return current?.saved ??
          const IndexerSettingsDto(indexers: <IndexerEntryDto>[]);
    }
    return _saveIndexers(current.draft.indexers);
  }

  /// 提交完整 settings，仅在成功后回写 saved/draft。
  Future<IndexerSettingsDto> saveDraft({
    required List<IndexerEntryDto> indexers,
  }) {
    return _saveIndexers(indexers);
  }
}

@immutable
class IndexerConnectionTestState {
  const IndexerConnectionTestState({
    this.isTesting = false,
    this.result,
    this.requestError,
    this.configurationVersion = 0,
  });

  final bool isTesting;
  final IndexerConnectionTestResultDto? result;
  final String? requestError;
  final int configurationVersion;

  IndexerConnectionTestState copyWith({
    bool? isTesting,
    IndexerConnectionTestResultDto? result,
    bool clearResult = false,
    String? requestError,
    bool clearRequestError = false,
  }) {
    return IndexerConnectionTestState(
      isTesting: isTesting ?? this.isTesting,
      result: clearResult ? null : result ?? this.result,
      requestError: clearRequestError
          ? null
          : requestError ?? this.requestError,
      configurationVersion: configurationVersion,
    );
  }
}

/// 以组件 identity 隔离的 Torznab 测试状态，请求由调用方传入以支持草稿测试。
final indexerConnectionTestProvider = NotifierProvider.autoDispose
    .family<IndexerConnectionTest, IndexerConnectionTestState, Object>(
      IndexerConnectionTest.new,
    );

class IndexerConnectionTest extends Notifier<IndexerConnectionTestState> {
  IndexerConnectionTest(this.scope);

  final Object scope;

  @override
  IndexerConnectionTestState build() => const IndexerConnectionTestState();

  void invalidate() {
    state = IndexerConnectionTestState(
      configurationVersion: state.configurationVersion + 1,
    );
  }

  Future<IndexerConnectionTestResultDto?> testConnection(
    Future<IndexerConnectionTestResultDto> Function() runTest,
  ) async {
    if (state.isTesting) return null;
    final requestVersion = state.configurationVersion;
    state = state.copyWith(
      isTesting: true,
      clearResult: true,
      clearRequestError: true,
    );
    try {
      final result = await runTest();
      if (!ref.mounted || requestVersion != state.configurationVersion) {
        return null;
      }
      state = state.copyWith(result: result);
      return result;
    } catch (error) {
      if (ref.mounted && requestVersion == state.configurationVersion) {
        state = state.copyWith(
          requestError: ref.apiErrorMessage(
            error,
            fallback: ref
                .read(appLocalizationsProvider)
                .errorTorznabConnectionTestFailed,
          ),
        );
      }
      return null;
    } finally {
      if (ref.mounted) state = state.copyWith(isTesting: false);
    }
  }
}
