import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/data/recent_views_api.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

@immutable
class ActorDetailState {
  const ActorDetailState({this.actor, this.errorMessage});

  final ActorDetailDto? actor;
  final String? errorMessage;
}

/// 女优详情按 id 隔离，离开详情页后自动释放。
final actorDetailProvider = AsyncNotifierProvider.autoDispose
    .family<ActorDetail, ActorDetailState, int>(
      ActorDetail.new,
      retry: kNoAsyncNotifierRetry,
    );

class ActorDetail extends AsyncNotifier<ActorDetailState> {
  ActorDetail(this.actorId);

  final int actorId;

  Future<void>? _refreshInFlight;

  @override
  Future<ActorDetailState> build() {
    ref.listen(actorSubscriptionEventsProvider, (_, next) {
      final change = next.value;
      final actor = state.value?.actor;
      if (change != null && change.actorId == actorId && actor != null) {
        state = AsyncData(
          ActorDetailState(
            actor: actor.copyWith(
              summary: actor.summary.copyWith(
                isSubscribed: change.isSubscribed,
              ),
            ),
          ),
        );
      }
    });
    return _fetch();
  }

  Future<void> reload() async {
    if (state.isLoading) {
      return;
    }
    state = const AsyncLoading<ActorDetailState>();
    state = AsyncData(await _fetch());
  }

  /// 顶栏主动刷新失败时保留当前详情并向页面抛错；并发请求共享在途 Future。
  Future<void> refresh() => _refreshInFlight ??= _refresh().whenComplete(
    () => _refreshInFlight = null,
  );

  Future<void> _refresh() async {
    final current = state.value;
    if (current?.actor == null || state.isLoading) {
      return;
    }
    final actor = await ref
        .read(actorsApiProvider)
        .getActorDetail(actorId: actorId);
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(ActorDetailState(actor: actor));
  }

  /// 页面手势刷新（下拉 / 顶栏）成功后显式调用，计入一次浏览。
  void reportView() {
    if (!ref.mounted) {
      return;
    }
    reportRecentView(
      ref,
      entityType: RecentViewEntityType.actor,
      entityId: actorId,
    );
  }

  void replaceActor(ActorDetailDto actor) {
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(ActorDetailState(actor: actor));
  }

  Future<ActorDetailState> _fetch() async {
    try {
      final actor = await ref
          .read(actorsApiProvider)
          .getActorDetail(actorId: actorId);
      reportView();
      return ActorDetailState(actor: actor);
    } catch (error) {
      return ActorDetailState(errorMessage: _messageForError(error));
    }
  }

  String _messageForError(Object error) {
    final l10n = ref.read(appLocalizationsProvider);
    if (error is ApiException &&
        (error.statusCode == 404 || error.error?.code == 'actor_not_found')) {
      return l10n.actorDetailNotFound;
    }
    return l10n.actorDetailLoadFailed;
  }
}
