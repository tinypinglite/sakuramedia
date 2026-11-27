import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/features/actors/data/actor_dto.dart'
    show
        ActorGender,
        ActorGenderApi,
        ActorSortField,
        ActorSortFieldApi,
        ActorSubscriptionStatus,
        ActorSubscriptionStatusApi;

extension ActorSubscriptionStatusX on ActorSubscriptionStatus {
  String label(AppLocalizations l10n) => switch (this) {
    ActorSubscriptionStatus.all => l10n.actorSubscriptionStatusAll,
    ActorSubscriptionStatus.subscribed =>
      l10n.actorSubscriptionStatusSubscribed,
    ActorSubscriptionStatus.unsubscribed =>
      l10n.actorSubscriptionStatusUnsubscribed,
  };
}

extension ActorGenderX on ActorGender {
  String label(AppLocalizations l10n) => switch (this) {
    ActorGender.all => l10n.actorGenderAll,
    ActorGender.female => l10n.actorGenderFemale,
    ActorGender.male => l10n.actorGenderMale,
  };
}

extension ActorSortFieldX on ActorSortField {
  String label(AppLocalizations l10n) => switch (this) {
    ActorSortField.subscribedAt => l10n.actorSortFieldSubscribedAt,
    ActorSortField.name => l10n.actorSortFieldName,
    ActorSortField.movieCount => l10n.actorSortFieldMovieCount,
    ActorSortField.playableMovieCount => l10n.actorSortFieldPlayableMovieCount,
    ActorSortField.age => l10n.actorSortFieldAge,
    ActorSortField.heightCm => l10n.actorSortFieldHeight,
    ActorSortField.bustCm => l10n.actorSortFieldBust,
    ActorSortField.waistCm => l10n.actorSortFieldWaist,
    ActorSortField.hipsCm => l10n.actorSortFieldHips,
    ActorSortField.waistHipRatio => l10n.actorSortFieldWaistHipRatio,
    ActorSortField.cup => l10n.actorSortFieldCup,
  };
}

@immutable
class ActorFilterState {
  const ActorFilterState({
    this.subscriptionStatus = ActorSubscriptionStatus.subscribed,
    this.gender = ActorGender.all,
    this.hasPlayableMovies = false,
    this.query,
    this.sortField = ActorSortField.subscribedAt,
    this.sortDirection = SortDirection.desc,
    this.ageMin,
    this.ageMax,
    this.heightMin,
    this.heightMax,
    this.cups = const <String>[],
  });

  final ActorSubscriptionStatus subscriptionStatus;
  final ActorGender gender;

  /// 只看存在可播放影片的女优；接口参数 `has_playable_movies`。
  final bool hasPlayableMovies;

  /// 关键词搜索；`null` 表示不搜索。调用方保证已去空白。
  final String? query;
  final ActorSortField sortField;
  final SortDirection sortDirection;
  final int? ageMin;
  final int? ageMax;
  final int? heightMin;
  final int? heightMax;
  final List<String> cups;

  static const ActorFilterState initial = ActorFilterState();

  /// 是否存在生效的筛选条件（不含排序）。
  bool get hasActiveFilters =>
      subscriptionStatus != ActorSubscriptionStatus.subscribed ||
      gender != ActorGender.all ||
      hasPlayableMovies ||
      query != null ||
      ageMin != null ||
      ageMax != null ||
      heightMin != null ||
      heightMax != null ||
      cups.isNotEmpty;

  bool get isSearching => query != null;

  /// 搜索且仍使用默认字段时，后端按相关度排序。
  bool get usesRelevanceSort =>
      isSearching && sortField == ActorSortField.subscribedAt;

  /// 重置筛选条件但保留当前排序。
  ActorFilterState resetFilters() => ActorFilterState.initial.copyWith(
    sortField: sortField,
    sortDirection: sortDirection,
  );

  String get sortExpression =>
      '${sortField.apiValue}:${sortDirection.apiValue}';

  String triggerLabel(AppLocalizations l10n) => subscriptionStatus.label(l10n);

  /// 从无关键词开始搜索时把默认的「已订阅」放宽为「全部」，避免搜不到未订阅女优。
  ActorFilterState withSearchQuery(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return copyWith(query: null);
    }
    final isStartingSearch = (query ?? '').isEmpty;
    return copyWith(
      query: trimmed,
      subscriptionStatus:
          isStartingSearch &&
              subscriptionStatus == ActorSubscriptionStatus.subscribed
          ? ActorSubscriptionStatus.all
          : subscriptionStatus,
    );
  }

  ActorFilterState copyWith({
    ActorSubscriptionStatus? subscriptionStatus,
    ActorGender? gender,
    bool? hasPlayableMovies,
    Object? query = _unset,
    ActorSortField? sortField,
    SortDirection? sortDirection,
    Object? ageMin = _unset,
    Object? ageMax = _unset,
    Object? heightMin = _unset,
    Object? heightMax = _unset,
    List<String>? cups,
  }) {
    return ActorFilterState(
      subscriptionStatus: subscriptionStatus ?? this.subscriptionStatus,
      gender: gender ?? this.gender,
      hasPlayableMovies: hasPlayableMovies ?? this.hasPlayableMovies,
      query: identical(query, _unset) ? this.query : query as String?,
      sortField: sortField ?? this.sortField,
      sortDirection: sortDirection ?? this.sortDirection,
      ageMin: identical(ageMin, _unset) ? this.ageMin : ageMin as int?,
      ageMax: identical(ageMax, _unset) ? this.ageMax : ageMax as int?,
      heightMin: identical(heightMin, _unset)
          ? this.heightMin
          : heightMin as int?,
      heightMax: identical(heightMax, _unset)
          ? this.heightMax
          : heightMax as int?,
      cups: cups ?? this.cups,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ActorFilterState &&
        other.subscriptionStatus == subscriptionStatus &&
        other.gender == gender &&
        other.hasPlayableMovies == hasPlayableMovies &&
        other.query == query &&
        other.sortField == sortField &&
        other.sortDirection == sortDirection &&
        other.ageMin == ageMin &&
        other.ageMax == ageMax &&
        other.heightMin == heightMin &&
        other.heightMax == heightMax &&
        listEquals(other.cups, cups);
  }

  @override
  int get hashCode => Object.hash(
    subscriptionStatus,
    gender,
    hasPlayableMovies,
    query,
    sortField,
    sortDirection,
    ageMin,
    ageMax,
    heightMin,
    heightMax,
    Object.hashAll(cups),
  );
}

const Object _unset = Object();

/// 演员列表页的 family 身份，隔离桌面与移动各自的筛选、分页状态。
@immutable
class ActorSummaryScope {
  const ActorSummaryScope._(this._key);

  const ActorSummaryScope.desktop() : this._('desktop:actors:list');
  const ActorSummaryScope.mobile() : this._('mobile:actors:list');

  final String _key;

  @override
  bool operator ==(Object other) =>
      other is ActorSummaryScope && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

@immutable
class ActorSummaryState {
  const ActorSummaryState({
    required this.paged,
    required this.filter,
    this.subscriptionUpdatingActorIds = const <int>{},
  });

  final PagedListState<ActorListItemDto> paged;
  final ActorFilterState filter;
  final Set<int> subscriptionUpdatingActorIds;

  bool isSubscriptionUpdating(int actorId) =>
      subscriptionUpdatingActorIds.contains(actorId);

  ActorSummaryState copyWith({
    PagedListState<ActorListItemDto>? paged,
    ActorFilterState? filter,
    Set<int>? subscriptionUpdatingActorIds,
  }) {
    return ActorSummaryState(
      paged: paged ?? this.paged,
      filter: filter ?? this.filter,
      subscriptionUpdatingActorIds: Set<int>.unmodifiable(
        subscriptionUpdatingActorIds ?? this.subscriptionUpdatingActorIds,
      ),
    );
  }
}

@immutable
class ActorFilterOptionsScope {
  const ActorFilterOptionsScope({
    required this.subscriptionStatus,
    required this.gender,
  });

  final ActorSubscriptionStatus subscriptionStatus;
  final ActorGender gender;

  @override
  bool operator ==(Object other) =>
      other is ActorFilterOptionsScope &&
      other.subscriptionStatus == subscriptionStatus &&
      other.gender == gender;

  @override
  int get hashCode => Object.hash(subscriptionStatus, gender);
}

final actorFilterOptionsProvider = FutureProvider.autoDispose
    .family<ActorFilterOptionsDto, ActorFilterOptionsScope>((ref, scope) {
      return ref
          .watch(actorsApiProvider)
          .getActorFilterOptions(
            subscriptionStatus: scope.subscriptionStatus,
            gender: scope.gender,
          );
    });

/// 桌面与移动演员列表共用的 autoDispose family。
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
    attachDisposeGuard();
    ref.listen(actorMutationEventsProvider, (_, next) {
      if (next.value case final actor?) {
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
        // 收藏了一个当前列表里没有的女优：重拉第一页把她带进来。
        unawaited(refresh());
        return;
      }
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

  Future<void> applyFilter(ActorFilterState filter) => applyFilterState(filter);

  /// 先将这一行置 busy，服务端成功后才写回订阅态。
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
    if (current == null) return;
    final paged = current.paged.patchWhere(
      (actor) => actor.id == actorId,
      (actor) => actor.copyWith(isSubscribed: isSubscribed),
    );
    if (!identical(paged, current.paged)) {
      state = AsyncData(current.copyWith(paged: paged));
    }
  }

  void _setSubscriptionUpdating(int actorId, bool updating) {
    final current = state.value;
    if (current == null) return;
    final next = Set<int>.of(current.subscriptionUpdatingActorIds);
    final changed = updating ? next.add(actorId) : next.remove(actorId);
    if (changed) {
      state = AsyncData(current.copyWith(subscriptionUpdatingActorIds: next));
    }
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
    if (!identical(paged, current.paged)) {
      state = AsyncData(current.copyWith(paged: paged));
    }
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
