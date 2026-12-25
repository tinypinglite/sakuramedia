import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 一次跨页合集类型变更事件的载荷。
@immutable
class MovieCollectionTypeChange {
  const MovieCollectionTypeChange({
    required this.movieNumber,
    required this.targetType,
  });

  final String movieNumber;
  final MovieCollectionType targetType;
}

/// 一次跨页订阅变更事件的载荷。
@immutable
class MovieSubscriptionChange {
  const MovieSubscriptionChange({
    required this.movieNumber,
    required this.isSubscribed,
    this.fromBatch = false,
  });

  final String movieNumber;
  final bool isSubscribed;

  /// 是否来自显式批量操作（多选批量 / 强制取消流程）。状态筛选视图据此决定
  /// 是否即时移出已翻转的行；单条心形切换一律保留行、就地翻态。
  final bool fromBatch;
}

/// 跨页影片订阅变更广播：单条 / 批量均统一为列表广播一次，消费方就地补丁。
final movieSubscriptionEventsProvider =
    StreamNotifierProvider<
      MovieSubscriptionEvents,
      List<MovieSubscriptionChange>
    >(MovieSubscriptionEvents.new);

class MovieSubscriptionEvents
    extends BroadcastEventNotifier<List<MovieSubscriptionChange>> {
  void reportChange({required String movieNumber, required bool isSubscribed}) {
    emit(<MovieSubscriptionChange>[
      MovieSubscriptionChange(
        movieNumber: movieNumber,
        isSubscribed: isSubscribed,
      ),
    ]);
  }

  /// 批量变更一次广播；空列表 no-op。
  void reportBatch(List<MovieSubscriptionChange> changes) {
    if (changes.isEmpty) return;
    emit(changes);
  }
}

/// 跨页合集类型（单体/合集）变更广播：单条切换与规则前缀批量标记统一为列表广播。
final movieCollectionTypeEventsProvider =
    StreamNotifierProvider<
      MovieCollectionTypeEvents,
      List<MovieCollectionTypeChange>
    >(MovieCollectionTypeEvents.new);

class MovieCollectionTypeEvents
    extends BroadcastEventNotifier<List<MovieCollectionTypeChange>> {
  void reportChange({
    required String movieNumber,
    required MovieCollectionType targetType,
  }) {
    emit(<MovieCollectionTypeChange>[
      MovieCollectionTypeChange(
        movieNumber: movieNumber,
        targetType: targetType,
      ),
    ]);
  }

  /// 批量变更一次广播；空列表 no-op。
  void reportBatch(List<MovieCollectionTypeChange> changes) {
    if (changes.isEmpty) return;
    emit(changes);
  }
}

/// 删除资源后从服务端取得的影片状态，供已加载列表就地同步。
class MovieMediaChange {
  const MovieMediaChange({
    required this.movieNumber,
    required this.canPlay,
    required this.isSubscribed,
  });

  final String movieNumber;
  final bool canPlay;
  final bool isSubscribed;
}

final movieMediaEventsProvider =
    StreamNotifierProvider<MovieMediaEvents, MovieMediaChange>(
      MovieMediaEvents.new,
    );

class MovieMediaEvents extends BroadcastEventNotifier<MovieMediaChange> {
  void reportChange(MovieMediaChange change) => emit(change);
}

/// 一次跨页影片屏蔽状态变更事件的载荷。
@immutable
class MovieBlacklistChange {
  const MovieBlacklistChange({
    required this.movieNumber,
    required this.isBlacklisted,
  });

  final String movieNumber;
  final bool isBlacklisted;
}

/// 跨页影片屏蔽状态变更广播，供普通列表、屏蔽列表、搜索结果与详情页就地同步。
final movieBlacklistEventsProvider =
    StreamNotifierProvider<MovieBlacklistEvents, List<MovieBlacklistChange>>(
      MovieBlacklistEvents.new,
    );

class MovieBlacklistEvents
    extends BroadcastEventNotifier<List<MovieBlacklistChange>> {
  void reportChange({
    required String movieNumber,
    required bool isBlacklisted,
  }) {
    emit(<MovieBlacklistChange>[
      MovieBlacklistChange(
        movieNumber: movieNumber,
        isBlacklisted: isBlacklisted,
      ),
    ]);
  }

  void reportBatch(List<MovieBlacklistChange> changes) {
    if (changes.isEmpty) return;
    emit(changes);
  }
}

/// 一次跨页影片观看状态（已看 / 未看）变更事件的载荷。
@immutable
class MovieWatchStateChange {
  const MovieWatchStateChange({
    required this.movieNumber,
    required this.isWatched,
  });

  final String movieNumber;
  final bool isWatched;
}

/// 跨页影片观看状态变更广播，供影片列表、搜索结果与详情页就地同步。
final movieWatchStateEventsProvider =
    StreamNotifierProvider<MovieWatchStateEvents, MovieWatchStateChange>(
      MovieWatchStateEvents.new,
    );

class MovieWatchStateEvents
    extends BroadcastEventNotifier<MovieWatchStateChange> {
  void reportChange({required String movieNumber, required bool isWatched}) {
    emit(MovieWatchStateChange(movieNumber: movieNumber, isWatched: isWatched));
  }
}
