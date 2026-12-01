import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets(
    'desktop sort closes after field, direction, and default option changes',
    (tester) async {
      int? selectedField = 1;
      SortDirection? selectedDirection;
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: _SortHarness(
              initialField: 1,
              useDrawer: false,
              onEvent: (event) {
                selectedField = event.$1;
                selectedDirection = event.$2;
              },
            ),
          ),
        ),
        theme: buildSakuraDesktopThemeData(),
        physicalSize: const Size(1100, 700),
      );

      await tester.tap(find.byType(AppGlassHeaderButton));
      await tester.pumpAndSettle();
      expect(find.byType(AppGlassSortSection<int>), findsOneWidget);
      await tester.tap(_sectionText('标题'));
      await tester.pumpAndSettle();
      expect(selectedField, 2);
      expect(find.byType(AppGlassSortSection<int>), findsNothing);

      await tester.tap(find.byType(AppGlassHeaderButton));
      await tester.pumpAndSettle();
      await tester.tap(_sectionText('升序'));
      await tester.pumpAndSettle();
      expect(selectedDirection, SortDirection.asc);
      expect(find.byType(AppGlassSortSection<int>), findsNothing);

      await tester.tap(find.byType(AppGlassHeaderButton));
      await tester.pumpAndSettle();
      await tester.tap(_sectionText('手动'));
      await tester.pumpAndSettle();
      expect(selectedField, isNull);
      expect(find.byType(AppGlassSortSection<int>), findsNothing);
    },
  );

  testWidgets(
    'mobile drawer syncs latest config across rebuilds and reports fieldChanged',
    (tester) async {
      final events = <(int?, SortDirection, bool, int)>[];
      final harnessKey = GlobalKey<_SortHarnessState>();
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: _SortHarness(
              key: harnessKey,
              useDrawer: true,
              onEvent: events.add,
            ),
          ),
        ),
        theme: sakuraMobileThemeData,
        physicalSize: const Size(390, 844),
      );

      await tester.tap(
        find.widgetWithIcon(AppGlassIconButton, Icons.swap_vert_rounded),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppGlassSortSection<int>), findsOneWidget);
      expect(find.byType(AppSegmentedControl<SortDirection>), findsNothing);

      await tester.tap(find.text('入库时间'));
      await tester.pumpAndSettle();
      expect(events, <(int?, SortDirection, bool, int)>[
        (1, SortDirection.desc, true, 0),
      ]);
      expect(find.byType(AppSegmentedControl<SortDirection>), findsOneWidget);

      await tester.tap(find.text('升序'));
      await tester.pumpAndSettle();
      expect(events, <(int?, SortDirection, bool, int)>[
        (1, SortDirection.desc, true, 0),
        (1, SortDirection.asc, false, 1),
      ]);

      harnessKey.currentState!.setExternalSort(2, SortDirection.desc);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AppSegmentedControl<int?>>(
              find.byType(AppSegmentedControl<int?>),
            )
            .selected,
        2,
      );
      expect(
        tester
            .widget<AppSegmentedControl<SortDirection>>(
              find.byType(AppSegmentedControl<SortDirection>),
            )
            .selected,
        SortDirection.desc,
      );
    },
  );

  testWidgets(
    'disposing AppSortMenuButton while mobile drawer is open does not throw when drawer closes',
    (tester) async {
      var showButton = true;
      late StateSetter setHostState;
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Center(
                child: showButton
                    ? AppSortMenuButton<int>(
                        fields: const <int>[1, 2],
                        selectedField: 1,
                        fieldLabelBuilder: (field) => field == 1 ? '入库时间' : '标题',
                        selectedDirection: SortDirection.desc,
                        onSortChanged: (_, _, _) {},
                        useDrawer: true,
                        tooltip: '排序',
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
        ),
        theme: sakuraMobileThemeData,
        physicalSize: const Size(390, 844),
      );

      await tester.tap(
        find.widgetWithIcon(AppGlassIconButton, Icons.swap_vert_rounded),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppGlassSortSection<int>), findsOneWidget);

      setHostState(() => showButton = false);
      await tester.pumpAndSettle();

      final drawerContext = tester.element(find.byType(AppGlassSortSection<int>));
      Navigator.of(drawerContext).pop();
      await tester.pumpAndSettle();

      expect(find.byType(AppGlassSortSection<int>), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Finder _sectionText(String text) {
  return find.descendant(
    of: find.byType(AppGlassSortSection<int>),
    matching: find.text(text),
  );
}

class _SortHarness extends StatefulWidget {
  const _SortHarness({
    super.key,
    required this.useDrawer,
    required this.onEvent,
    this.initialField,
  });

  final bool useDrawer;
  final int? initialField;
  final void Function((int?, SortDirection, bool, int) event) onEvent;

  @override
  State<_SortHarness> createState() => _SortHarnessState();
}

class _SortHarnessState extends State<_SortHarness> {
  late int? _field = widget.initialField;
  SortDirection _direction = SortDirection.desc;
  int _generation = 0;

  void setExternalSort(int? field, SortDirection direction) {
    setState(() {
      _field = field;
      _direction = direction;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentGeneration = _generation;
    return AppSortMenuButton<int>(
      fields: const <int>[1, 2],
      selectedField: _field,
      fieldLabelBuilder: (field) => field == 1 ? '入库时间' : '标题',
      selectedDirection: _direction,
      onSortChanged: (field, direction, fieldChanged) {
        widget.onEvent((field, direction, fieldChanged, currentGeneration));
        setState(() {
          _field = field;
          _direction = direction;
          _generation++;
        });
      },
      defaultOptionLabel: '手动',
      directionVisibleWhen: (field) => field != null,
      useDrawer: widget.useDrawer,
      tooltip: '排序',
    );
  }
}
