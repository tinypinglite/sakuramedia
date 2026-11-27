import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/actors/data/dto/actor_list_item_dto.dart';
import 'package:sakuramedia/features/actors/presentation/actor_subscription_toggle_result.dart';
import 'package:sakuramedia/features/actors/presentation/controllers/listing/actor_filter_state.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_mutation_events_provider.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_removal_events_provider.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_subscription_events_provider.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_summary_scope.dart';
import 'package:sakuramedia/features/actors/presentation/providers/actor_summary_state.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/paged_async_notifier.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';

/// 缓存页（桌面 / 移动演员列表）共用的 autoDispose family。
///
/// provider 默认随无监听者释放；页面在 `initState` 通过
/// [cacheLink] 交给 `RiverpodPageCache`，从而精确复刻旧的「LRU 24 + 登出
/// 清空」寿命，而不是把列表无限常驻在 ProviderScope 里。
final actorSummaryProvider = AsyncNotifierProvider.autoDispose
    .family<ActorSummary, ActorSummaryState, ActorSummaryScope>(
      ActorSummary.new,
      retry: kNoAsyncNotifierRetry,
    );

class ActorSummary extends AsyncNotifier<ActorSummaryState>
    with
        PagedAsyncNotifierMixin<ActorSummaryState, ActorListItemDto>,
        FilterablePagedAsyncNotifierMixin<
          ActorSummaryState,
          ActorListItemDto,
          ActorFilterState
        > {
  ActorSummary(this.scope);

  final ActorSummaryScope scope;

  KeepAliveLink? _cacheLink;

  /// 仅供页面缓存收集。build 在首个 await 前同步赋值，故页面初始化期间可读。
  KeepAliveLink? get cacheLink => _cacheLink;

  @override
  int get pageSize => 24;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorActorListLoadFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreFailed;

  @override
  ActorFilterState get initialFilter => ActorFilterState.initial;

  @override
  PagedListState<ActorListItemDto> pagedOf(ActorSummaryState state) =>
      state.paged;

  @override
  ActorSummaryState applyPaged(
    ActorSummaryState state,
    PagedListState<ActorListItemDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  ActorSummaryState applyFilterToState(
    ActorSummaryState state,
    ActorFilterState filter,
  ) => state.copyWith(filter: filter);

  @override
  Future<ActorSummaryState> build() async {
    // `reload()` 在初始 AsyncError 时会 `invalidateSelf()`；同一个缓存实例重跑
    // build 时必须复用首个 link，不能每次 retry 新建一个而让 LRU 只持有旧 link。
    _cacheLink ??= ref.keepAlive();
    attachDisposeGuard();
    ref.listen(actorMutationEventsProvider, (_, next) {
      final actor = next.value;
      if (actor != null) {
        _patchActor(actor);
      }
    });
    ref.listen(actorRemovalEventsProvider, (_, next) {
      final actorIds = next.value;
      if (actorIds != null && actorIds.isNotEmpty) {
        _removeActors(actorIds);
      }
    });
    ref.listen(actorSubscriptionEventsProvider, (_, next) {
      final change = next.value;
      if (change == null) return;
      final current = state.value;
      final actorLoaded =
          current?.paged.items.any((actor) => actor.id == change.actorId) ??
          false;
      if (!actorLoaded &&
          change.isSubscribed &&
          current?.filter.subscriptionStatus ==
              ActorSubscriptionStatus.subscribed) {
        // 收藏了一个当前列表里没有的女优（本地女优最常见）：就地翻态无法插入
        // 新行，重拉第一页把她带进来。
        unawaited(refresh());
        return;
      }
      // 订阅翻转保留行、就地翻态：状态筛选视图等刷新/重进自然收敛，
      // 误触可原地点回来。
      _patchSubscription(change.actorId, change.isSubscribed);
    });
    final paged = await loadInitialPage();
    return ActorSummaryState(paged: paged, filter: activeFilter);
  }

  @override
  Future<PaginatedResponseDto<ActorListItemDto>> fetchPage(
    int page,
    int pageSize,
  ) {
    final filter = activeFilter;
    final query = filter.query;
    final useRelevanceSort =
        query != null &&
        query.isNotEmpty &&
        filter.sortField == ActorSortField.subscribedAt;
    return ref
        .read(actorsApiProvider)
        .getActors(
          page: page,
          pageSize: pageSize,
          subscriptionStatus: filter.subscriptionStatus,
          gender: filter.gender,
          hasPlayableMovies: filter.hasPlayableMovies,
          query: query,
          ageMin: filter.ageMin,
          ageMax: filter.ageMax,
          heightMin: filter.heightMin,
          heightMax: filter.heightMax,
          cups: filter.cups,
          sort: useRelevanceSort ? null : filter.sortExpression,
        );
  }

  Future<void> applyFilter(ActorFilterState filter) {
    return applyFilterState(filter);
  }

  /// 先将这一行置 busy，服务端成功后才写回订阅态，保留旧控制器的交互时序。
  Future<ActorSubscriptionToggleResult> toggleSubscription(int actorId) async {
    final current = state.value;
    final actor = current?.paged.items
        .where((item) => item.id == actorId)
        .firstOrNull;
    if (actor == null || current!.isSubscriptionUpdating(actorId)) {
      return const ActorSubscriptionToggleResult.ignored();
    }

    _setSubscriptionUpdating(actorId, true);
    final result = await toggleActorSubscription(
      actorId: actorId,
      isSubscribed: actor.isSubscribed,
      subscribeActor: ref.read(actorsApiProvider).subscribeActor,
      unsubscribeActor: ref.read(actorsApiProvider).unsubscribeActor,
      l10n: ref.read(appLocalizationsProvider),
    );
    if (isDisposed) {
      return const ActorSubscriptionToggleResult.ignored();
    }
    if (result.status == ActorSubscriptionToggleStatus.subscribed ||
        result.status == ActorSubscriptionToggleStatus.unsubscribed) {
      final isSubscribed =
          result.status == ActorSubscriptionToggleStatus.subscribed;
      _patchSubscription(actorId, isSubscribed);
      ref
          .read(actorSubscriptionEventsProvider.notifier)
          .reportChange(actorId: actorId, isSubscribed: isSubscribed);
    }
    _setSubscriptionUpdating(actorId, false);
    return result;
  }

  void _patchSubscription(int actorId, bool isSubscribed) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final paged = current.paged.patchWhere(
      (actor) => actor.id == actorId,
      (actor) => actor.copyWith(isSubscribed: isSubscribed),
    );
    if (identical(paged, current.paged)) {
      return;
    }
    state = AsyncData(current.copyWith(paged: paged));
  }

  void _setSubscriptionUpdating(int actorId, bool updating) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final next = Set<int>.of(current.subscriptionUpdatingActorIds);
    final changed = updating ? next.add(actorId) : next.remove(actorId);
    if (!changed) {
      return;
    }
    state = AsyncData(current.copyWith(subscriptionUpdatingActorIds: next));
  }

  void _patchActor(ActorListItemDto updated) {
    final current = state.value;
    if (current == null) return;
    final paged = current.paged.patchWhere(
      (actor) => actor.id == updated.id,
      (actor) => ActorListItemDto(
        id: actor.id,
        name: actor.name,
        aliasName: actor.aliasName,
        profileImage: updated.profileImage,
        isSubscribed: actor.isSubscribed,
        apiDisplayName: updated.displayName,
        movieCount: updated.movieCount,
        age: updated.age,
        birthday: updated.birthday,
        heightCm: updated.heightCm,
        bustCm: updated.bustCm,
        waistCm: updated.waistCm,
        hipsCm: updated.hipsCm,
        cup: updated.cup,
      ),
    );
    if (identical(paged, current.paged)) return;
    state = AsyncData(current.copyWith(paged: paged));
  }

  void _removeActors(List<int> actorIds) {
    final current = state.value;
    if (current == null) return;
    final removed = actorIds.toSet();
    final items = current.paged.items
        .where((actor) => !removed.contains(actor.id))
        .toList(growable: false);
    final removedCount = current.paged.items.length - items.length;
    if (removedCount == 0) return;
    final total = current.paged.total - removedCount;
    state = AsyncData(
      current.copyWith(
        paged: current.paged.copyWith(
          items: items,
          total: total < 0 ? 0 : total,
        ),
      ),
    );
  }
}
