import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/theme.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets('影片排序切换字段时清空个人评分维度', (tester) async {
    final state = MovieFilterState.initial.copyWith(
      sortField: MovieSortField.myScore,
      dimensionSortId: 7,
    );
    MovieFilterState? applied;

    await _pumpSort(
      tester,
      child: Align(
        alignment: Alignment.topRight,
        child: SizedBox(
          height: 44,
          child: MovieSortMenuButton(
            filterState: state,
            onChanged: (next) => applied = next,
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('热度'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('热度'));
    await tester.pumpAndSettle();

    expect(applied, isNotNull);
    expect(applied!.sortField, MovieSortField.heat);
    expect(applied!.dimensionSortId, isNull);
  });

  testWidgets('互动数来源不可用时排序菜单不提供热度', (tester) async {
    await _pumpSort(
      tester,
      statsEnabled: false,
      child: Align(
        alignment: Alignment.topRight,
        child: SizedBox(
          height: 44,
          child: MovieSortMenuButton(
            filterState: MovieFilterState.initial,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();

    expect(find.text('热度'), findsNothing);
    expect(find.text('发行时间'), findsOneWidget);
    expect(find.text('封面吸引力'), findsOneWidget);
  });

  testWidgets('排序菜单支持切换至封面吸引力排序', (tester) async {
    MovieFilterState? applied;

    await _pumpSort(
      tester,
      child: Align(
        alignment: Alignment.topRight,
        child: SizedBox(
          height: 44,
          child: MovieSortMenuButton(
            filterState: MovieFilterState.initial,
            onChanged: (next) => applied = next,
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('封面吸引力'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('封面吸引力'));
    await tester.pumpAndSettle();

    expect(applied, isNotNull);
    expect(applied!.sortField, MovieSortField.coverAppealScore);
    expect(applied!.sortExpression, 'cover_appeal_score:desc');
  });

  testWidgets('移动端排序抽屉连续切换方向保留个人评分维度', (tester) async {
    final emitted = <MovieFilterState>[];
    final initialState = MovieFilterState.initial.copyWith(
      sortField: MovieSortField.myScore,
      sortDirection: SortDirection.desc,
      dimensionSortId: 7,
    );

    await _pumpSort(
      tester,
      mobile: true,
      child: Center(
        child: _MobileMovieSortHarness(
          initialState: initialState,
          onEmitted: emitted.add,
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('升序'));
    await tester.pumpAndSettle();
    expect(emitted.last.sortField, MovieSortField.myScore);
    expect(emitted.last.sortDirection, SortDirection.asc);
    expect(emitted.last.dimensionSortId, 7);

    await tester.tap(find.text('降序'));
    await tester.pumpAndSettle();
    expect(emitted.last.sortField, MovieSortField.myScore);
    expect(emitted.last.sortDirection, SortDirection.desc);
    expect(emitted.last.dimensionSortId, 7);
  });

  testWidgets('移动端排序抽屉切换字段后调整方向不会恢复个人评分维度', (tester) async {
    final emitted = <MovieFilterState>[];
    final initialState = MovieFilterState.initial.copyWith(
      sortField: MovieSortField.myScore,
      sortDirection: SortDirection.desc,
      dimensionSortId: 7,
    );

    await _pumpSort(
      tester,
      mobile: true,
      child: Center(
        child: _MobileMovieSortHarness(
          initialState: initialState,
          onEmitted: emitted.add,
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('热度'));
    await tester.pumpAndSettle();
    expect(emitted.last.sortField, MovieSortField.heat);
    expect(emitted.last.sortDirection, SortDirection.desc);
    expect(emitted.last.dimensionSortId, isNull);

    await tester.tap(find.text('升序'));
    await tester.pumpAndSettle();
    expect(emitted.last.sortField, MovieSortField.heat);
    expect(emitted.last.sortDirection, SortDirection.asc);
    expect(emitted.last.dimensionSortId, isNull);
  });

  testWidgets('桌面与移动端排序面板均完整展示全部 6 个影片排序选项', (tester) async {
    const labels = <String>['发行时间', '最近入库', '订阅时间', '热度', '封面吸引力', '我的评分'];

    await _pumpSort(
      tester,
      child: Align(
        alignment: Alignment.topRight,
        child: SizedBox(
          height: 44,
          child: MovieSortMenuButton(
            filterState: MovieFilterState.initial,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();

    for (final label in labels) {
      final finder = find.text(label);
      expect(finder, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(finder).didExceedMaxLines,
        isFalse,
      );
    }

    await _pumpSort(
      tester,
      mobile: true,
      child: Center(
        child: MovieSortMenuButton(
          filterState: MovieFilterState.initial,
          useDrawer: true,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();

    for (final label in labels) {
      final finder = find.text(label);
      expect(finder, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(finder).didExceedMaxLines,
        isFalse,
      );
    }
  });
}

Future<void> _pumpSort(
  WidgetTester tester, {
  required Widget child,
  bool statsEnabled = true,
  bool mobile = false,
}) {
  return pumpWithProviders(
    tester,
    overrides: [statsFeaturesEnabledProvider.overrideWithValue(statsEnabled)],
    theme: mobile ? sakuraMobileThemeData : sakuraThemeData,
    wrapInOkToast: false,
    home: Scaffold(body: child),
  );
}

class _MobileMovieSortHarness extends StatefulWidget {
  const _MobileMovieSortHarness({
    required this.initialState,
    required this.onEmitted,
  });

  final MovieFilterState initialState;
  final ValueChanged<MovieFilterState> onEmitted;

  @override
  State<_MobileMovieSortHarness> createState() =>
      _MobileMovieSortHarnessState();
}

class _MobileMovieSortHarnessState extends State<_MobileMovieSortHarness> {
  late MovieFilterState _state = widget.initialState;

  @override
  Widget build(BuildContext context) {
    return MovieSortMenuButton(
      filterState: _state,
      useDrawer: true,
      onChanged: (next) {
        setState(() => _state = next);
        widget.onEmitted(next);
      },
    );
  }
}
