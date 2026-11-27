import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「默认外部播放器」偏好（keepAlive AsyncNotifier）。
///
/// **刻意语义（勿改为强一致）**：写入走「先改内存、再写盘、写盘失败静默」——
/// 内存态与磁盘态允许不一致，保持选择立即可用；读盘失败也归为未选择。
final externalPlayerPreferenceProvider =
    AsyncNotifierProvider<ExternalPlayerPreference, ExternalPlayerSelection>(
      ExternalPlayerPreference.new,
      retry: kNoAsyncNotifierRetry,
    );

class ExternalPlayerPreference extends AsyncNotifier<ExternalPlayerSelection>
    with AsyncNotifierDisposeGuardMixin<ExternalPlayerSelection> {
  static String get _playerIdKey => switch (defaultTargetPlatform) {
    // 保留 Android 已发布版本的键，已有选择升级后无需重选。
    TargetPlatform.android => 'android.external_player.package_name',
    TargetPlatform.macOS => 'macos.external_player.application_path',
    TargetPlatform.windows => 'windows.external_player.application_path',
    _ => 'external_player.player_id',
  };

  static String get _labelKey => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android.external_player.label',
    TargetPlatform.macOS => 'macos.external_player.label',
    TargetPlatform.windows => 'windows.external_player.label',
    _ => 'external_player.label',
  };

  static const _playbackModeKey = 'external_player.playback_mode';

  @override
  Future<ExternalPlayerSelection> build() async {
    attachDisposeGuard();
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedPlayerId = preferences.getString(_playerIdKey);
      final playerId = storedPlayerId != null && storedPlayerId.isNotEmpty
          ? storedPlayerId
          : null;
      return ExternalPlayerSelection(
        playerId: playerId,
        label: playerId == null ? null : preferences.getString(_labelKey),
        playbackMode: ExternalPlaybackMode.values.firstWhere(
          (mode) => mode.name == preferences.getString(_playbackModeKey),
          orElse: () => ExternalPlaybackMode.followBackend,
        ),
      );
    } catch (_) {
      return const ExternalPlayerSelection();
    }
  }

  Future<void> selectExternalPlayer({
    required String playerId,
    required String label,
  }) async {
    final current = state.value ?? const ExternalPlayerSelection();
    if (current.playerId == playerId && current.label == label) {
      return;
    }
    state = AsyncData(
      ExternalPlayerSelection(
        playerId: playerId,
        label: label,
        playbackMode: current.playbackMode,
      ),
    );
    await _persist((preferences) async {
      await preferences.setString(_playerIdKey, playerId);
      await preferences.setString(_labelKey, label);
    });
  }

  Future<void> selectPlaybackMode(ExternalPlaybackMode mode) async {
    final current = state.value ?? const ExternalPlayerSelection();
    if (current.playbackMode == mode) return;
    state = AsyncData(
      ExternalPlayerSelection(
        playerId: current.playerId,
        label: current.label,
        playbackMode: mode,
      ),
    );
    await _persist((preferences) async {
      await preferences.setString(_playbackModeKey, mode.name);
    });
  }

  Future<void> useInAppPlayer() async {
    final current = state.value;
    if (current == null || !current.hasExternalPlayer) {
      return;
    }
    state = AsyncData(
      ExternalPlayerSelection(playbackMode: current.playbackMode),
    );
    await _persist((preferences) async {
      await preferences.remove(_playerIdKey);
      await preferences.remove(_labelKey);
    });
  }

  Future<void> _persist(
    Future<void> Function(SharedPreferences preferences) write,
  ) async {
    try {
      await write(await SharedPreferences.getInstance());
    } catch (_) {
      // 忽略持久化失败，保持内存态可用。
    }
  }
}
