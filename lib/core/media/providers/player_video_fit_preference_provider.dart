import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 播放器画面填充模式：适应 → 填充 → 拉伸。
enum PlayerVideoFitMode {
  contain,
  cover,
  fill;

  PlayerVideoFitMode get next =>
      PlayerVideoFitMode.values[(index + 1) % PlayerVideoFitMode.values.length];

  static PlayerVideoFitMode fromStorage(String? raw) {
    for (final mode in PlayerVideoFitMode.values) {
      if (mode.name == raw) {
        return mode;
      }
    }
    return PlayerVideoFitMode.contain;
  }
}

Duration? _noRetry(int retryCount, Object error) => null;

/// 设备级画面填充偏好；与账号无关，所有播放器共用。
final playerVideoFitPreferenceControllerProvider =
    AsyncNotifierProvider<
      PlayerVideoFitPreferenceController,
      PlayerVideoFitMode
    >(PlayerVideoFitPreferenceController.new, retry: _noRetry);

class PlayerVideoFitPreferenceController
    extends AsyncNotifier<PlayerVideoFitMode> {
  static const String _storageKey = 'player.video.fit_mode';

  bool _hasUserOverride = false;

  @override
  Future<PlayerVideoFitMode> build() async {
    _hasUserOverride = false;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (_hasUserOverride) {
        return state.value ?? PlayerVideoFitMode.contain;
      }
      return PlayerVideoFitMode.fromStorage(preferences.getString(_storageKey));
    } catch (_) {
      if (_hasUserOverride) {
        return state.value ?? PlayerVideoFitMode.contain;
      }
      return PlayerVideoFitMode.contain;
    }
  }

  Future<void> setMode(PlayerVideoFitMode mode) async {
    if (state.hasValue && state.value == mode) return;
    _hasUserOverride = true;
    state = AsyncData(mode);
    await _persist(mode.name);
  }

  Future<void> cycle() {
    final current = state.value ?? PlayerVideoFitMode.contain;
    return setMode(current.next);
  }

  Future<void> _persist(String value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_storageKey, value);
    } catch (_) {
      // 写盘失败不影响本次生效。
    }
  }
}
