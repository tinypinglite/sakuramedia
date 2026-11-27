import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_collection_type_dto.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/notifiers/movie_collection_type_change.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/notifiers/movie_subscription_change.dart';
import 'package:sakuramedia/features/shared/presentation/providers/broadcast_event_notifier.dart';

export 'package:sakuramedia/features/movies/presentation/controllers/notifiers/movie_collection_type_change.dart';
export 'package:sakuramedia/features/movies/presentation/controllers/notifiers/movie_subscription_change.dart';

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
    emit(List<MovieSubscriptionChange>.unmodifiable(changes));
  }
}

/// 跨页合集类型（单体/合集）变更广播。
final movieCollectionTypeEventsProvider =
    StreamNotifierProvider<
      MovieCollectionTypeEvents,
      MovieCollectionTypeChange
    >(MovieCollectionTypeEvents.new);

class MovieCollectionTypeEvents
    extends BroadcastEventNotifier<MovieCollectionTypeChange> {
  void reportChange({
    required String movieNumber,
    required MovieCollectionType targetType,
  }) {
    emit(
      MovieCollectionTypeChange(
        movieNumber: movieNumber,
        targetType: targetType,
      ),
    );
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
