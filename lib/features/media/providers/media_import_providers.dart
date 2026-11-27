import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';
import 'package:sakuramedia/features/media/data/media_import_dto.dart';

/// 导入页「最近一次导入」状态卡的数据源。
///
/// 任务活跃期间每 3 秒拉一次单条任务运行；到达终态后流结束，页面不再轮询。
/// 离开页面时 provider autoDispose，流随之取消。
final importTaskRunProvider = StreamProvider.autoDispose
    .family<TaskRunDto, int>((ref, taskRunId) async* {
      final api = ref.read(activityApiProvider);
      while (true) {
        final run = await api.getTaskRun(taskRunId);
        yield run;
        if (!run.isActive) return;
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    });

/// 某个导入任务运行记录的失败文件列表。
///
/// 弹层打开期间由承载组件按 3 秒节奏 invalidate，用于把「重试中」条目推进到
/// 已解决/待处理。
final failedImportItemsProvider = FutureProvider.autoDispose
    .family<List<ImportFailedItemDto>, int>((ref, taskRunId) {
      return ref
          .read(mediaImportApiProvider)
          .getFailedItems(taskRunId: taskRunId);
    });

@immutable
class ImportMetadataMatchState {
  const ImportMetadataMatchState({
    this.isLoading = false,
    this.hasSearched = false,
    this.response,
    this.errorMessage,
  });

  final bool isLoading;
  final bool hasSearched;
  final ImportMetadataSearchResponseDto? response;
  final String? errorMessage;
}

typedef ImportMetadataMatchKey = ({int taskRunId, String itemId});

/// 单个失败文件的人工元数据搜索状态；结果按 (任务运行, 失败项) 隔离。
final importMetadataMatchProvider = NotifierProvider.autoDispose
    .family<
      ImportMetadataMatch,
      ImportMetadataMatchState,
      ImportMetadataMatchKey
    >(ImportMetadataMatch.new);

class ImportMetadataMatch extends Notifier<ImportMetadataMatchState> {
  ImportMetadataMatch(this.key);

  final ImportMetadataMatchKey key;
  bool _isDisposed = false;

  @override
  ImportMetadataMatchState build() {
    ref.onDispose(() => _isDisposed = true);
    return const ImportMetadataMatchState();
  }

  Future<void> search(String movieNumber) async {
    final number = movieNumber.trim();
    if (_isDisposed || state.isLoading || number.isEmpty) return;
    state = const ImportMetadataMatchState(isLoading: true, hasSearched: true);
    ImportMetadataSearchResponseDto? response;
    String? errorMessage;
    try {
      response = await ref
          .read(mediaImportApiProvider)
          .searchMetadataCandidates(
            taskRunId: key.taskRunId,
            itemId: key.itemId,
            movieNumber: number,
          );
    } catch (_) {
      errorMessage = ref
          .read(appLocalizationsProvider)
          .mediaImportMetadataSearchFailed;
    }
    if (_isDisposed) return;
    state = ImportMetadataMatchState(
      hasSearched: true,
      response: response,
      errorMessage: errorMessage,
    );
  }
}
