import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/settings/data/agent_connect_api.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';

/// 「去修复」等入口请求配置页选中某个分类的一次性信号。
///
/// 配置页是主路由分支里的常驻页面，普通跳转不会重建它；用这个信号让它在收到
/// 请求时切换分类，并在应用后立即清空，避免后续进入配置页时被旧请求带偏。
class ConfigurationTabRequest extends Notifier<String?> {
  @override
  String? build() => null;

  void request(String tabKey) => state = tabKey;

  void clear() {
    if (state != null) {
      state = null;
    }
  }
}

final configurationTabRequestProvider =
    NotifierProvider<ConfigurationTabRequest, String?>(
      ConfigurationTabRequest.new,
    );

/// 当前账号可用的媒体 Provider Bundle 目录。
final mediaProviderCatalogProvider =
    AsyncNotifierProvider<MediaProviderCatalog, List<MediaProviderDto>>(
      MediaProviderCatalog.new,
      retry: kNoAsyncNotifierRetry,
    );

class MediaProviderCatalog extends AsyncNotifier<List<MediaProviderDto>>
    with AsyncNotifierDisposeGuardMixin<List<MediaProviderDto>> {
  MediaProviderCatalogApi get _api => ref.read(mediaProviderCatalogApiProvider);

  @override
  Future<List<MediaProviderDto>> build() async {
    // 目录里的 display_name / 配置字段 label 由后端按请求语言解析（读时文案），
    // 语言一变这份快照就过期，必须跟着重拉。
    ref.watch(appLanguageControllerProvider);
    invalidateOnSessionChange(ref);
    attachDisposeGuard();
    return _api.getProviders();
  }

  Future<void> reload() async {
    state = const AsyncLoading<List<MediaProviderDto>>();
    final next = await AsyncValue.guard(_api.getProviders);
    if (!isDisposed) {
      state = next;
    }
  }
}

final agentSkillsApiProvider = Provider<AgentSkillsApi>((ref) {
  return AgentSkillsApi(ref.watch(apiClientProvider));
});

final agentSkillsCatalogProvider =
    FutureProvider.autoDispose<AgentSkillsCatalogDto>((ref) {
      return ref.watch(agentSkillsApiProvider).getCatalog();
    });
