import 'package:flutter/painting.dart' show BoxFit;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 播放器画面填充/比例模式。
enum PlayerVideoFitMode {
  contain('contain', BoxFit.contain),
  fitWidth('fitWidth', BoxFit.fitWidth),
  cover('cover', BoxFit.cover),
  fill('fill', BoxFit.fill);

  const PlayerVideoFitMode(this.storageValue, this.boxFit);

  final String storageValue;
  final BoxFit boxFit;

  PlayerVideoFitMode get next {
    final values = PlayerVideoFitMode.values;
    return values[(index + 1) % values.length];
  }

  static PlayerVideoFitMode fromStorage(String? raw) {
    for (final mode in PlayerVideoFitMode.values) {
      if (mode.storageValue == raw) {
        return mode;
      }
    }
    return PlayerVideoFitMode.contain;
  }
}

Duration? _noRetry(int retryCount, Object error) => null;

/// 设备级画面比例偏好；与账号无关，所有播放器共用。
final playerVideoFitPreferenceControllerProvider =
    AsyncNotifierProvider<
      PlayerVideoFitPreferenceController,
      PlayerVideoFitMode
    >(PlayerVideoFitPreferenceController.new, retry: _noRetry);

class PlayerVideoFitPreferenceController
    extends AsyncNotifier<PlayerVideoFitMode> {
  static const String _storageKey = 'player.video.fit_mode';

  @override
  Future<PlayerVideoFitMode> build() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return PlayerVideoFitMode.fromStorage(preferences.getString(_storageKey));
    } catch (_) {
      return PlayerVideoFitMode.contain;
    }
  }

  Future<void> setMode(PlayerVideoFitMode mode) async {
    final current = state.value ?? PlayerVideoFitMode.contain;
    if (current == mode) return;
    state = AsyncData(mode);
    await _persistString(_storageKey, mode.storageValue);
  }

  Future<void> cycle() async {
    final current = state.value ?? PlayerVideoFitMode.contain;
    await setMode(current.next);
  }

  Future<void> _persistString(String key, String value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(key, value);
    } catch (_) {
      // 写盘失败不影响本次生效。
    }
  }
}
