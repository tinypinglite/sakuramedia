import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/features/activity/data/activity_notification_dto.dart';
import 'package:sakuramedia/features/activity/data/task_run_dto.dart';

class ActivityBootstrapDto {
  const ActivityBootstrapDto({
    required this.notifications,
    required this.unreadCount,
    required this.activeTaskRuns,
    required this.taskRuns,
  });

  final PaginatedResponseDto<ActivityNotificationDto> notifications;
  final int unreadCount;
  final List<TaskRunDto> activeTaskRuns;
  final PaginatedResponseDto<TaskRunDto> taskRuns;

  factory ActivityBootstrapDto.fromJson(Map<String, dynamic> json) {
    return ActivityBootstrapDto(
      notifications: PaginatedResponseDto<ActivityNotificationDto>.fromJson(
        asMap(json['notifications']),
        ActivityNotificationDto.fromJson,
      ),
      unreadCount: asInt(json['unread_count']),
      activeTaskRuns: asObjectList(
        json['active_task_runs'],
        TaskRunDto.fromJson,
      ),
      taskRuns: PaginatedResponseDto<TaskRunDto>.fromJson(
        asMap(json['task_runs']),
        TaskRunDto.fromJson,
      ),
    );
  }
}
