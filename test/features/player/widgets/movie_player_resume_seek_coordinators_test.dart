import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';
import 'package:sakuramedia/widgets/base/media/video/playback_resume_prompt.dart';

void main() {
  group('PlaybackResumePromptCoordinator', () {
    late DateTime now;

    PlaybackResumePromptCoordinator build() {
      now = DateTime(2026, 1, 1);
      return PlaybackResumePromptCoordinator(now: () => now);
    }

    test('beginSession 有历史位置时进入待询问,无则视为已解决', () {
      final coordinator = build();
      coordinator.beginSession(hasResumePosition: true);
      expect(coordinator.isResolved, isFalse);
      expect(coordinator.isVisible, isFalse);

      coordinator.beginSession(hasResumePosition: false);
      expect(coordinator.isResolved, isTrue);
      coordinator.dispose();
    });

    test('show 弹出提示;resolve 收起且幂等返回状态变化', () {
      final coordinator = build();
      coordinator.beginSession(hasResumePosition: true);
      coordinator.show(Duration.zero);
      expect(coordinator.isVisible, isTrue);

      expect(coordinator.resolve(), isTrue);
      expect(coordinator.isVisible, isFalse);
      expect(coordinator.isResolved, isTrue);

      expect(coordinator.resolve(), isFalse);
      coordinator.dispose();
    });

    test('cancel 静默收起并标记已解决', () {
      final coordinator = build();
      coordinator.beginSession(hasResumePosition: true);
      coordinator.show(Duration.zero);

      coordinator.cancel();
      expect(coordinator.isVisible, isFalse);
      expect(coordinator.isResolved, isTrue);
      coordinator.dispose();
    });

    test('rearm 在 surface ready 时立即弹出,否则等待', () {
      final coordinator = build();
      coordinator.rearm(surfaceReady: false, currentPosition: Duration.zero);
      expect(coordinator.isResolved, isFalse);
      expect(coordinator.isVisible, isFalse);

      coordinator.rearm(surfaceReady: true, currentPosition: Duration.zero);
      expect(coordinator.isVisible, isTrue);
      coordinator.dispose();
    });

    test('onPosition 正常推进不收起;前跳超出容差自动 resolve', () {
      final coordinator = build();
      coordinator.beginSession(hasResumePosition: true);
      coordinator.show(const Duration(seconds: 10));

      expect(coordinator.onPosition(const Duration(seconds: 11)), isFalse);
      expect(coordinator.isVisible, isTrue);

      expect(coordinator.onPosition(const Duration(seconds: 20)), isTrue);
      expect(coordinator.isVisible, isFalse);
      expect(coordinator.isResolved, isTrue);
      coordinator.dispose();
    });

    test('onPosition 回退超 2s 自动 resolve', () {
      final coordinator = build();
      coordinator.beginSession(hasResumePosition: true);
      coordinator.show(const Duration(seconds: 30));

      expect(coordinator.onPosition(const Duration(seconds: 27)), isTrue);
      expect(coordinator.isVisible, isFalse);
      expect(coordinator.isResolved, isTrue);
      coordinator.dispose();
    });

    test('markResumed 收起并标记已解决', () {
      final coordinator = build();
      coordinator.beginSession(hasResumePosition: true);
      coordinator.show(Duration.zero);

      coordinator.markResumed();
      expect(coordinator.isVisible, isFalse);
      expect(coordinator.isResolved, isTrue);
      coordinator.dispose();
    });
  });

  group('MoviePlayerStartupSeekCoordinator', () {
    test('无目标 / 目标为 0 时探针不工作', () {
      final coordinator = MoviePlayerStartupSeekCoordinator();

      coordinator.begin(null);
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        isNull,
      );
      coordinator.begin(Duration.zero);
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        isNull,
      );

      expect(coordinator.target, isNull);
    });

    test('连续两个近目标样本后 settle,不再补 seek', () {
      var now = DateTime(2026, 1, 1);
      final coordinator = MoviePlayerStartupSeekCoordinator(now: () => now);

      coordinator.begin(const Duration(seconds: 60));
      expect(coordinator.target, const Duration(seconds: 60));

      expect(
        coordinator.onPosition(
          const Duration(seconds: 59),
          isSurfaceReady: true,
        ),
        isNull,
      );
      expect(
        coordinator.onPosition(
          const Duration(seconds: 60),
          isSurfaceReady: true,
        ),
        isNull,
      );

      now = now.add(const Duration(seconds: 2));
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        isNull,
      );
    });

    test('冷却期过后位置仍远离目标则补 seek,最多 maxRetries 次', () {
      var now = DateTime(2026, 1, 1);
      final coordinator = MoviePlayerStartupSeekCoordinator(now: () => now);
      const target = Duration(seconds: 60);

      coordinator.begin(target);
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        isNull,
      );

      now = now.add(const Duration(milliseconds: 900));
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        target,
      );

      now = now.add(const Duration(milliseconds: 900));
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        target,
      );

      now = now.add(const Duration(milliseconds: 900));
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        isNull,
      );
    });

    test('窗口耗尽后放弃守卫', () {
      var now = DateTime(2026, 1, 1);
      final coordinator = MoviePlayerStartupSeekCoordinator(now: () => now);

      coordinator.begin(const Duration(seconds: 60));
      now = now.add(const Duration(milliseconds: 8100));
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        isNull,
      );

      now = now.add(const Duration(milliseconds: 900));
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        isNull,
      );
    });

    test('surface 未 ready 时探针挂起,不计样本也不重试', () {
      var now = DateTime(2026, 1, 1);
      final coordinator = MoviePlayerStartupSeekCoordinator(now: () => now);
      const target = Duration(seconds: 60);

      coordinator.begin(target);
      now = now.add(const Duration(milliseconds: 900));
      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: false),
        isNull,
      );

      expect(
        coordinator.onPosition(Duration.zero, isSurfaceReady: true),
        target,
      );
    });
  });
}
