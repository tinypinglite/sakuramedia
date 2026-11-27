import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/downloads/data/download_request_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';

final movieDownloadTasksProvider = FutureProvider.autoDispose
    .family<List<DownloadTaskDto>, String>((ref, movieNumber) async {
      final api = ref.watch(downloadsApiProvider);
      final tasks = <DownloadTaskDto>[];
      for (var page = 1; ; page++) {
        final response = await api.getDownloadTasks(
          movieNumber: movieNumber,
          page: page,
          pageSize: 100,
        );
        tasks.addAll(
          response.items.where((task) => task.movieNumber == movieNumber),
        );
        if (page * response.pageSize >= response.total ||
            response.items.isEmpty) {
          return tasks;
        }
      }
    }, retry: kNoAsyncNotifierRetry);
