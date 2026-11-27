import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/language_store.dart';

/// 语言偏好存储；生产在 `MyApp` 组合根注入 SharedPreferences 实现。
final appLanguageStoreProvider = Provider<AppLanguageStore>(
  (ref) => InMemoryLanguageStore(),
);

/// 当前界面语言。默认 zh-CN；登录成功后可用后端 user.language 覆盖。
final appLanguageControllerProvider =
    NotifierProvider<AppLanguageController, AppLanguage>(
      AppLanguageController.new,
    );

class AppLanguageController extends Notifier<AppLanguage> {
  @override
  AppLanguage build() {
    return ref.watch(appLanguageStoreProvider).read() ?? AppLanguage.zhCN;
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (state == language) {
      return;
    }
    state = language;
    await ref.read(appLanguageStoreProvider).save(language);
  }

  Future<void> applyServerLanguage(String? tag) async {
    final language = AppLanguage.tryFromTag(tag);
    if (language == null || state == language) {
      return;
    }
    state = language;
    await ref.read(appLanguageStoreProvider).save(language);
  }
}
