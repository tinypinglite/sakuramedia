import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/activity/data/activity_api.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

const Object _unset = Object();

/// 单个任务的全量运行记录（历史弹层）。
@immutable
class TaskRunHistoryState {
  const TaskRunHistoryState({
    required this.paged,
    this.isRefreshing = false,
    this.refreshErrorMessage,
  });

  final PagedListState<TaskRunDto> paged;
  final bool isRefreshing;
  final String? refreshErrorMessage;

  List<TaskRunDto> get runs => paged.items;
  int get nextPage => paged.currentPage + 1;
  bool get hasMore => paged.hasMore;
  bool get isLoadingMore => paged.isLoadingMore;
  String? get loadMoreErrorMessage => paged.loadMoreErrorMessage;
  bool get canAutoLoadMore => !isRefreshing && paged.canAutoLoadMore;

  TaskRunHistoryState copyWith({
    PagedListState<TaskRunDto>? paged,
    bool? isRefreshing,
    Object? refreshErrorMessage = _unset,
  }) => TaskRunHistoryState(
    paged: paged ?? this.paged,
    isRefreshing: isRefreshing ?? this.isRefreshing,
    refreshErrorMessage: identical(refreshErrorMessage, _unset)
        ? this.refreshErrorMessage
        : refreshErrorMessage as String?,
  );
}

final taskRunHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<TaskRunHistory, TaskRunHistoryState, String>(
      TaskRunHistory.new,
      retry: kNoAsyncNotifierRetry,
    );

class TaskRunHistory extends AsyncNotifier<TaskRunHistoryState>
    with PagedAsyncNotifierMixin<TaskRunHistoryState, TaskRunDto> {
  TaskRunHistory(this.taskKey);

  final String taskKey;

  @override
  int get pageSize => 20;

  @override
  String get initialLoadErrorText =>
      ref.read(appLocalizationsProvider).errorTaskFilterRefreshFailed;

  @override
  String get loadMoreErrorText =>
      ref.read(appLocalizationsProvider).errorLoadMoreTasksFailed;

  @override
  Future<TaskRunHistoryState> build() async {
    return TaskRunHistoryState(paged: await loadInitialPage());
  }

  @override
  PagedListState<TaskRunDto> pagedOf(TaskRunHistoryState state) => state.paged;

  @override
  TaskRunHistoryState applyPaged(
    TaskRunHistoryState state,
    PagedListState<TaskRunDto> paged,
  ) => state.copyWith(paged: paged);

  @override
  Object? itemKeyOf(TaskRunDto item) => item.id;

  @override
  Future<String?> refresh() async {
    final now = state.value;
    if (now == null || now.isRefreshing || now.isLoadingMore) return null;
    state = AsyncData(
      now.copyWith(isRefreshing: true, refreshErrorMessage: null),
    );
    final errorMessage = await super.refresh();
    if (ref.mounted && state.value != null) {
      state = AsyncData(
        state.value!.copyWith(
          isRefreshing: false,
          refreshErrorMessage: errorMessage,
        ),
      );
    }
    return errorMessage;
  }

  @override
  Future<PaginatedResponseDto<TaskRunDto>> fetchPage(int page, int pageSize) =>
      ref
          .read(activityApiProvider)
          .getTaskRuns(
            page: page,
            pageSize: pageSize,
            taskKey: taskKey,
            scope: ActivityTaskRunScope.all,
            sort: 'started_at:desc',
          );
}
