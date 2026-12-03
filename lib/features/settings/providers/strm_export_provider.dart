import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/settings/data/strm_export_api.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// STRM 导出设置快照、保存与签名密钥轮换状态。
final strmExportSettingsProvider =
    AsyncNotifierProvider.autoDispose<
      StrmExportSettings,
      StrmExportSettingsDto
    >(StrmExportSettings.new, retry: kNoAsyncNotifierRetry);

class StrmExportSettings extends AsyncNotifier<StrmExportSettingsDto> {
  StrmExportApi get _api => ref.read(strmExportApiProvider);

  @override
  Future<StrmExportSettingsDto> build() {
    invalidateOnSessionChange(ref);
    return _api.getSettings();
  }

  /// 重新拉取配置与最近同步状态；已有快照时保留现有界面，避免触发同步后整页闪烁。
  Future<void> reload() async {
    if (!state.hasValue) {
      state = const AsyncLoading<StrmExportSettingsDto>();
    }
    final next = await AsyncValue.guard(_api.getSettings);
    if (!ref.mounted) return;
    if (next.hasValue || !state.hasValue) {
      state = next;
    }
  }

  /// 下拉刷新保留已有快照；失败返回错误文案供调用方轻提示，不覆盖现有草稿。
  Future<String?> refresh() async {
    final fallback = ref
        .read(appLocalizationsProvider)
        .strmExportLoadFailedFallback;
    if (!state.hasValue) {
      await reload();
      return state.hasError
          ? ref.apiErrorMessage(state.error!, fallback: fallback)
          : null;
    }
    try {
      final next = await _api.getSettings();
      if (ref.mounted) state = AsyncData(next);
      return null;
    } catch (error) {
      return ref.apiErrorMessage(error, fallback: fallback);
    }
  }

  Future<StrmExportSettingsDto> save(Map<String, dynamic> payload) async {
    final updated = await _api.updateSettings(payload);
    if (ref.mounted) state = AsyncData(updated);
    return updated;
  }

  Future<StrmExportSettingsDto> resetSecret() async {
    final updated = await _api.resetSecret();
    if (ref.mounted) state = AsyncData(updated);
    return updated;
  }
}
