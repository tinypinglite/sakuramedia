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
  testWidgets('desktop sort closes after field and direction changes', (
    tester,
  ) async {
    int? selectedField;
    SortDirection? selectedDirection;
    await pumpWithProviders(
      tester,
      home: Scaffold(
        body: Center(
          child: _DesktopSortHarness(
            onSortChanged: (field, direction, _) {
              selectedField = field;
              selectedDirection = direction;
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
    expect(find.byType(AppSegmentedControl<int?>), findsOneWidget);
    expect(find.byType(AppSegmentedControl<SortDirection>), findsOneWidget);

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
  });

  testWidgets('desktop sort can select the default option', (tester) async {
    int? selectedField = 1;
    await pumpWithProviders(
      tester,
      home: Scaffold(
        body: Center(
          child: _DesktopSortHarness(
            onSortChanged: (field, _, _) => selectedField = field,
          ),
        ),
      ),
      theme: buildSakuraDesktopThemeData(),
      physicalSize: const Size(1100, 700),
    );

    await tester.tap(find.byType(AppGlassHeaderButton));
    await tester.pumpAndSettle();
    await tester.tap(_sectionText('手动'));
    await tester.pumpAndSettle();

    expect(selectedField, isNull);
    expect(find.byType(AppGlassSortSection<int>), findsNothing);
  });

  testWidgets('icon-only mobile trigger opens glass sort drawer', (
    tester,
  ) async {
    int? selectedField;
    (int?, SortDirection)? directionChange;
    await pumpWithProviders(
      tester,
      home: Scaffold(
        body: Center(
          child: _SortHarness(
            onSortChanged: (field, direction, _) {
              selectedField = field;
              directionChange = (field, direction);
            },
          ),
        ),
      ),
      theme: sakuraMobileThemeData,
      physicalSize: const Size(390, 844),
    );

    await tester.tap(find.widgetWithIcon(AppGlassIconButton, Icons.swap_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(AppGlassSortSection<int>), findsOneWidget);
    expect(find.byType(AppSegmentedControl<SortDirection>), findsNothing);

    await tester.tap(find.text('入库时间'));
    await tester.pumpAndSettle();
    expect(selectedField, 1);
    expect(find.byType(AppGlassSortSection<int>), findsOneWidget);
    expect(find.byType(AppSegmentedControl<int?>), findsOneWidget);
    expect(
      tester
          .widget<AppSegmentedControl<int?>>(
            find.byType(AppSegmentedControl<int?>),
          )
          .selected,
      1,
    );
    expect(find.byType(AppSegmentedControl<SortDirection>), findsOneWidget);

    await tester.tap(find.text('升序'));
    await tester.pumpAndSettle();
    expect(directionChange, (1, SortDirection.asc));
    expect(find.byType(AppGlassSortSection<int>), findsOneWidget);
    expect(
      tester
          .widget<AppSegmentedControl<SortDirection>>(
            find.byType(AppSegmentedControl<SortDirection>),
          )
          .selected,
      SortDirection.asc,
    );
  });

  testWidgets(
    'mobile drawer syncs latest config across rebuilds and reports fieldChanged',
    (tester) async {
      final events = <(int?, SortDirection, bool, int)>[];
      final harnessKey = GlobalKey<_SyncDrawerHarnessState>();
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Center(
            child: _SyncDrawerHarness(
              key: harnessKey,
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

      await tester.tap(find.text('入库时间'));
      await tester.pumpAndSettle();
      expect(events, <(int?, SortDirection, bool, int)>[
        (1, SortDirection.desc, true, 0),
      ]);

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
  const _SortHarness({required this.onSortChanged});

  final void Function(int? field, SortDirection direction, bool fieldChanged)
  onSortChanged;

  @override
  State<_SortHarness> createState() => _SortHarnessState();
}

class _SortHarnessState extends State<_SortHarness> {
  int? _field;
  SortDirection _direction = SortDirection.desc;

  @override
  Widget build(BuildContext context) {
    return AppSortMenuButton<int>(
      fields: const <int>[1, 2],
      selectedField: _field,
      fieldLabelBuilder: (field) => field == 1 ? '入库时间' : '标题',
      selectedDirection: _direction,
      onSortChanged: (field, direction, fieldChanged) {
        setState(() {
          _field = field;
          _direction = direction;
        });
        widget.onSortChanged(field, direction, fieldChanged);
      },
      defaultOptionLabel: '手动',
      directionVisibleWhen: (field) => field != null,
      useDrawer: true,
      tooltip: '排序',
    );
  }
}

class _SyncDrawerHarness extends StatefulWidget {
  const _SyncDrawerHarness({super.key, required this.onEvent});

  final void Function((int?, SortDirection, bool, int) event) onEvent;

  @override
  State<_SyncDrawerHarness> createState() => _SyncDrawerHarnessState();
}

class _SyncDrawerHarnessState extends State<_SyncDrawerHarness> {
  int? _field;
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
      useDrawer: true,
      tooltip: '排序',
    );
  }
}

class _DesktopSortHarness extends StatefulWidget {
  const _DesktopSortHarness({required this.onSortChanged});

  final void Function(int? field, SortDirection direction, bool fieldChanged)
  onSortChanged;

  @override
  State<_DesktopSortHarness> createState() => _DesktopSortHarnessState();
}

class _DesktopSortHarnessState extends State<_DesktopSortHarness> {
  int? _field = 1;
  SortDirection _direction = SortDirection.desc;

  @override
  Widget build(BuildContext context) {
    return AppSortMenuButton<int>(
      fields: const <int>[1, 2],
      selectedField: _field,
      fieldLabelBuilder: (field) => field == 1 ? '入库时间' : '标题',
      selectedDirection: _direction,
      onSortChanged: (field, direction, fieldChanged) {
        setState(() {
          _field = field;
          _direction = direction;
        });
        widget.onSortChanged(field, direction, fieldChanged);
      },
      defaultOptionLabel: '手动',
      directionVisibleWhen: (field) => field != null,
      tooltip: '排序',
    );
  }
}
