import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_subscription_events_provider.dart';
import 'package:sakuramedia/features/movies/data/recent_views_api.dart';
import 'package:sakuramedia/features/movies/presentation/providers/mutation_events_provider.dart';

/// 最近浏览列表（最新在前，一次拉后端保留上限）。
///
/// - 单实例：概览区块只展示前若干条、更多页列全，共享同一份数据；
///   打开更多页不额外请求，刷新只发一次。
/// - 订阅变更广播到达时就地补丁订阅心状态，不整页重拉（浏览历史不因订阅状态变化而增删）。
final recentViewsProvider =
    AsyncNotifierProvider.autoDispose<RecentViews, List<RecentViewEntryDto>>(
      RecentViews.new,
    );

class RecentViews extends AsyncNotifier<List<RecentViewEntryDto>> {
  @override
  Future<List<RecentViewEntryDto>> build() async {
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes != null && changes.isNotEmpty) {
        _applyMovieSubscriptionChanges(changes);
      }
    });
    ref.listen(actorSubscriptionEventsProvider, (_, next) {
      final change = next.value;
      if (change != null) {
        _applyActorSubscriptionChange(change);
      }
    });
    return ref.watch(recentViewsApiProvider).list();
  }

  void _applyMovieSubscriptionChanges(List<MovieSubscriptionChange> changes) {
    final byNumber = <String, bool>{
      for (final change in changes) change.movieNumber: change.isSubscribed,
    };
    _patchEntries((entry) {
      final movie = entry.movie;
      final isSubscribed = movie == null ? null : byNumber[movie.movieNumber];
      if (movie == null ||
          isSubscribed == null ||
          movie.isSubscribed == isSubscribed) {
        return entry;
      }
      return entry.copyWith(movie: movie.copyWith(isSubscribed: isSubscribed));
    });
  }

  void _applyActorSubscriptionChange(ActorSubscriptionChange change) {
    _patchEntries((entry) {
      final actor = entry.actor;
      if (actor == null ||
          actor.id != change.actorId ||
          actor.isSubscribed == change.isSubscribed) {
        return entry;
      }
      return entry.copyWith(
        actor: actor.copyWith(isSubscribed: change.isSubscribed),
      );
    });
  }

  void _patchEntries(
    RecentViewEntryDto Function(RecentViewEntryDto entry) update,
  ) {
    final current = state.value;
    if (current == null) {
      return;
    }
    var changed = false;
    final next = <RecentViewEntryDto>[];
    for (final entry in current) {
      final updated = update(entry);
      if (!identical(updated, entry)) {
        changed = true;
      }
      next.add(updated);
    }
    if (changed) {
      state = AsyncData(List.unmodifiable(next));
    }
  }
}

/// 详情页浏览上报：fire-and-forget，失败静默。
///
/// 浏览记录不是关键路径，只由页面驱动的详情加载 / 手势刷新成功路径触发；
/// 播放器、检查器、订阅切换等不经过详情页的路径不触发。
///
/// 上报成功后 invalidate 列表：概览 rail 所在的页面常驻，不主动刷新的话
/// 跨页浏览后「最近浏览」会一直停留在旧快照。列表无人监听时 invalidate
/// 只是让下次创建时重新拉取，不产生额外请求。
void reportRecentView(
  Ref ref, {
  required RecentViewEntityType entityType,
  required int entityId,
}) {
  if (entityId <= 0) {
    return;
  }
  unawaited(_recordAndInvalidate(ref, entityType, entityId));
}

Future<void> _recordAndInvalidate(
  Ref ref,
  RecentViewEntityType entityType,
  int entityId,
) async {
  try {
    await ref
        .read(recentViewsApiProvider)
        .record(entityType: entityType, entityId: entityId);
  } catch (_) {
    return;
  }
  if (ref.mounted) {
    ref.invalidate(recentViewsProvider);
  }
}
