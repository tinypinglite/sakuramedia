import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/plugins/data/dto/plugin_binding_dto.dart';
import 'package:sakuramedia/features/shared/presentation/providers/session_scoped_invalidation.dart';

/// 当前互动数/评论来源绑定与可绑定插件。
final pluginBindingsProvider = FutureProvider<PluginBindingsDto>((ref) {
  // 插件名与互动数字段文案由后端按请求语言解析，语言切换后需重新拉取。
  ref.watch(appLanguageControllerProvider);
  invalidateOnSessionChange(ref);
  return ref.watch(pluginsApiProvider).getBindings();
});
