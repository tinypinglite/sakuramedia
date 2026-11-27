import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_rail.dart';

import '../../../../support/pump_with_providers.dart';

void main() {
  for (final brightness in <Brightness>[Brightness.light, Brightness.dark]) {
    testWidgets(
      'AppSettingsRail highlights selected item with primary color in ${brightness.name} mode',
      (tester) async {
        final theme = buildSakuraDesktopThemeData(brightness: brightness);
        final selectedIndices = <int>[];

        await pumpWithProviders(
          tester,
          theme: theme,
          home: Scaffold(
            body: AppSettingsRail(
              selectedIndex: 0,
              onSelected: selectedIndices.add,
              items: const <AppSettingsRailItem>[
                AppSettingsRailItem(
                  itemKey: Key('rail-item-0'),
                  label: '外观',
                  icon: Icons.palette_outlined,
                ),
                AppSettingsRailItem(
                  itemKey: Key('rail-item-1'),
                  label: '媒体库',
                  icon: Icons.folder_open_outlined,
                ),
              ],
            ),
          ),
        );

        final selectedText = tester.widget<Text>(find.text('外观'));
        final unselectedText = tester.widget<Text>(find.text('媒体库'));
        final selectedIcon = tester.widget<Icon>(
          find.byIcon(Icons.palette_outlined),
        );
        final unselectedIcon = tester.widget<Icon>(
          find.byIcon(Icons.folder_open_outlined),
        );

        expect(selectedText.style?.color, theme.colorScheme.primary);
        expect(selectedText.style?.fontWeight, FontWeight.w500);
        expect(selectedIcon.color, theme.colorScheme.primary);

        expect(unselectedText.style?.color, theme.appTextPalette.secondary);
        expect(unselectedText.style?.fontWeight, FontWeight.w400);
        expect(unselectedIcon.color, theme.appTextPalette.muted);

        await tester.tap(find.text('媒体库'));
        await tester.pump();
        expect(selectedIndices, <int>[1]);
      },
    );
  }
}
