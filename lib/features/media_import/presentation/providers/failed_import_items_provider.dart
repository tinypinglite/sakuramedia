import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/media_import/data/import_failed_item_dto.dart';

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
