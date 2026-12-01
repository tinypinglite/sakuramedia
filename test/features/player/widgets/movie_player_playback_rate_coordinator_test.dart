import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';

void main() {
  group('MoviePlayerPlaybackRateCoordinator', () {
    late List<double> setRateCalls;
    late bool nextSetRateFails;
    late int notifyCount;

    MoviePlayerPlaybackRateCoordinator build({double initialRate = 1.0}) {
      setRateCalls = <double>[];
      nextSetRateFails = false;
      notifyCount = 0;
      final coord = MoviePlayerPlaybackRateCoordinator(
        setRate: (rate) async {
          setRateCalls.add(rate);
          if (nextSetRateFails) {
            nextSetRateFails = false;
            throw StateError('setRate fail');
          }
        },
        initialRate: initialRate,
      );
      coord.addListener(() => notifyCount++);
      return coord;
    }

    test('初始状态: currentRate = initialRate, 无 explicit, value 同步', () {
      final coord = build(initialRate: 1.25);
      expect(coord.currentRate, 1.25);
      expect(coord.hasExplicitSelection, isFalse);
      expect(coord.value.rate, 1.25);
      expect(coord.value.hasExplicitSelection, isFalse);
      coord.dispose();
    });

    test('select 成功: 乐观置值 + setRate + 清 pending, 触发 notify', () async {
      final coord = build();
      await coord.select(1.5);

      expect(setRateCalls, [1.5]);
      expect(coord.currentRate, 1.5);
      expect(coord.hasExplicitSelection, isTrue);
      // 至少一次 notify(select 开头乐观置值)
      expect(notifyCount, greaterThanOrEqualTo(1));
      coord.dispose();
    });

    test('select 失败: 回滚 currentRate 与 hasExplicitSelection', () async {
      final coord = build(initialRate: 1.0);
      nextSetRateFails = true;
      await coord.select(2.0);

      expect(setRateCalls, [2.0]);
      expect(coord.currentRate, 1.0);
      expect(coord.hasExplicitSelection, isFalse);
      coord.dispose();
    });

    test('onRateStreamEvent: 与 pending 匹配 → 清 pending 并同步 current', () async {
      final coord = build(initialRate: 1.0);
      final future = coord.select(1.5);
      coord.onRateStreamEvent(1.5);
      await future;
      expect(coord.currentRate, 1.5);
      coord.dispose();
    });

    test('onRateStreamEvent: 与 pending 不匹配 → 忽略, 保留 pending', () async {
      final coord = build(initialRate: 1.0);
      final future = coord.select(2.0);
      coord.onRateStreamEvent(1.0);
      expect(coord.currentRate, 2.0);
      await future;
      coord.dispose();
    });

    test('onRateStreamEvent: 无 pending 且与 current 相差 ≥0.001 → 同步 + notify', () {
      final coord = build(initialRate: 1.0);
      final before = notifyCount;
      coord.onRateStreamEvent(1.5);
      expect(coord.currentRate, 1.5);
      expect(coord.value.rate, 1.5);
      expect(notifyCount, greaterThan(before));
      coord.dispose();
    });

    test('onRateStreamEvent: 与 current 相差 <0.001 → 幂等, 不 notify', () {
      final coord = build(initialRate: 1.0);
      final before = notifyCount;
      coord.onRateStreamEvent(1.0);
      expect(notifyCount, before);
      coord.dispose();
    });

    test('resetForNewMedia: 复位到新初始速率并清 hasExplicit', () async {
      final coord = build(initialRate: 1.0);
      await coord.select(1.5);
      expect(coord.hasExplicitSelection, isTrue);

      coord.resetForNewMedia(1.0);
      expect(coord.currentRate, 1.0);
      expect(coord.hasExplicitSelection, isFalse);
      coord.dispose();
    });
  });
}
