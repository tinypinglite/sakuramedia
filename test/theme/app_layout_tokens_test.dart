import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/theme.dart';

void main() {
  test('layout tokens 暴露共享断点', () {
    const tokens = AppLayoutTokens.defaults();

    expect(tokens.breakpointCompact, 420);
    expect(tokens.breakpointMedium, 520);
    expect(tokens.breakpointDesktop, 980);
  });

  test('主题默认接入 layout tokens', () {
    final theme = buildSakuraDesktopThemeData();

    expect(theme.appLayoutTokens.breakpointCompact, 420);
  });
}
