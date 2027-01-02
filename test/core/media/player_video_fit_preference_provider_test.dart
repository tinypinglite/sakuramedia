import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/media/providers/player_video_fit_preference_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    container = ProviderContainer(retry: (_, _) => null);
  });

  tearDown(() {
    container.dispose();
  });

  test('默认画面填充模式为 contain', () async {
    final mode = await container.read(
      playerVideoFitPreferenceControllerProvider.future,
    );
    expect(mode, PlayerVideoFitMode.contain);
  });

  test('cycle 按 contain -> cover -> fill -> contain 循环并持久化', () async {
    await container.read(playerVideoFitPreferenceControllerProvider.future);
    final notifier = container.read(
      playerVideoFitPreferenceControllerProvider.notifier,
    );

    for (final expected in const <PlayerVideoFitMode>[
      PlayerVideoFitMode.cover,
      PlayerVideoFitMode.fill,
      PlayerVideoFitMode.contain,
    ]) {
      await notifier.cycle();
      expect(
        container.read(playerVideoFitPreferenceControllerProvider).requireValue,
        expected,
      );

      final reloaded = ProviderContainer(retry: (_, _) => null);
      try {
        expect(
          await reloaded.read(
            playerVideoFitPreferenceControllerProvider.future,
          ),
          expected,
        );
      } finally {
        reloaded.dispose();
      }
    }
  });

  test('磁盘存有未知或历史值时安全回退 contain', () async {
    for (final raw in const <String>['fitWidth', 'unknown', '']) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'player.video.fit_mode': raw,
      });
      final fresh = ProviderContainer(retry: (_, _) => null);
      try {
        expect(
          await fresh.read(playerVideoFitPreferenceControllerProvider.future),
          PlayerVideoFitMode.contain,
        );
      } finally {
        fresh.dispose();
      }
    }
  });

  test('build 完成前显式 setMode 不会被晚到的旧磁盘值覆写', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'player.video.fit_mode': 'cover',
    });

    // 触发 build() 但不 await，紧接着以默认态下的用户动作覆写为 contain。
    final initialFuture = container.read(
      playerVideoFitPreferenceControllerProvider.future,
    );
    await container
        .read(playerVideoFitPreferenceControllerProvider.notifier)
        .setMode(PlayerVideoFitMode.contain);
    await initialFuture;

    expect(
      container.read(playerVideoFitPreferenceControllerProvider).requireValue,
      PlayerVideoFitMode.contain,
    );

    final reloaded = ProviderContainer(retry: (_, _) => null);
    addTearDown(reloaded.dispose);
    expect(
      await reloaded.read(playerVideoFitPreferenceControllerProvider.future),
      PlayerVideoFitMode.contain,
    );
  });
}
