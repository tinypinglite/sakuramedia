import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/shell/app_sidebar_account_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_with_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'shared account card renders version slot, logout, and theme menu',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      var logoutCount = 0;
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 304,
              child: AppSidebarAccountCard(
                onLogout: () => logoutCount += 1,
                versionFooter: const Text(
                  'v1.0.0',
                  key: Key('custom-version-footer'),
                ),
              ),
            ),
          ),
        ),
        physicalSize: const Size(360, 480),
        theme: buildSakuraMobileThemeData(),
      );
      await tester.pump();

      expect(find.byKey(const Key('custom-version-footer')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sidebar-logout-button')));
      await tester.pump();
      expect(logoutCount, 1);

      await tester.tap(find.byKey(const Key('sidebar-theme-color-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key('sidebar-theme-color-${AppThemeColor.values.first.id}')),
        findsOneWidget,
      );
    },
  );
}
