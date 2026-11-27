import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';

/// 后端批量写接口的统一单次条数上限。
const int maxBatchItems = 1000;

/// 后端批量操作任务的操作类型；`wireValue` 与后端 `BatchOperationType` 枚举一致。
enum BatchOperationType {
  mediaDelete('media_delete'),
  clipDelete('clip_delete'),
  mediaPointDelete('media_point_delete'),
  videoDelete('video_delete'),
  clipCollectionAdd('clip_collection_add'),
  clipCollectionRemove('clip_collection_remove'),
  momentCollectionAdd('moment_collection_add'),
  momentCollectionRemove('moment_collection_remove'),
  videoCollectionAdd('video_collection_add'),
  videoCollectionRemove('video_collection_remove'),
  downloadTaskDelete('download_task_delete');

  const BatchOperationType(this.wireValue);

  final String wireValue;
}

/// `POST /batch-operations` 的受理结果：任务已进入后端队列。
class BatchOperationAcceptedDto {
  const BatchOperationAcceptedDto({required this.taskRunId});

  final int taskRunId;

  factory BatchOperationAcceptedDto.fromJson(Map<String, dynamic> json) {
    return BatchOperationAcceptedDto(taskRunId: asInt(json['task_run_id']));
  }
}

/// 批量操作任务提交入口：一次 POST 把整批操作交给后端任务队列执行。
class BatchOperationsApi {
  const BatchOperationsApi({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<BatchOperationAcceptedDto> submit({
    required BatchOperationType operation,
    required List<int> ids,
    int? targetCollectionId,
    bool deleteFiles = false,
  }) async {
    final response = await _apiClient.post(
      '/batch-operations',
      data: <String, dynamic>{
        'operation': operation.wireValue,
        'ids': ids,
        if (targetCollectionId != null)
          'target_collection_id': targetCollectionId,
        'delete_files': deleteFiles,
      },
    );
    return BatchOperationAcceptedDto.fromJson(response);
  }
}
