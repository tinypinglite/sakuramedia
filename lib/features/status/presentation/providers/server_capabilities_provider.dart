import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/shared/presentation/providers/async_notifier_dispose_guard.dart';
import 'package:sakuramedia/features/shared/presentation/providers/session_scoped_invalidation.dart';
import 'package:sakuramedia/features/status/data/server_capabilities.dart';

final serverCapabilitiesProvider = FutureProvider<ServerCapabilities>((
  ref,
) async {
  invalidateOnSessionChange(ref);
  final session = ref.watch(sessionStoreProvider);
  if (!session.hasSession) {
    return const ServerCapabilities(imageSearch: false, movieSimilarity: false);
  }
  try {
    return await ref.watch(statusApiProvider).getCapabilities();
  } on ApiException catch (error) {
    // 旧后端没有此接口，沿用其全部能力；网络错误不能被解释为已启用。
    if (error.statusCode == 404) return const ServerCapabilities();
    rethrow;
  }
}, retry: kNoAsyncNotifierRetry);

final imageSearchEnabledProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(serverCapabilitiesProvider).value?.imageSearch ?? false,
);

final movieSimilarityEnabledProvider = Provider.autoDispose<bool>(
  (ref) =>
      ref.watch(serverCapabilitiesProvider).value?.movieSimilarity ?? false,
);
