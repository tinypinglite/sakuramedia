import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_drawer.dart';

void main() {
  testWidgets('影片排序切换字段时清空个人评分维度', (tester) async {
    final state = MovieFilterState.initial.copyWith(
      sortField: MovieSortField.myScore,
      dimensionSortId: 7,
    );
    MovieFilterState? applied;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [statsFeaturesEnabledProvider.overrideWithValue(true)],
        child: MaterialApp(
          theme: sakuraThemeData,
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: Align(
              alignment: Alignment.topRight,
              child: SizedBox(
                height: 44,
                child: MovieSortMenuButton(
                  filterState: state,
                  onChanged: (next) => applied = next,
                ),
              ),
            ),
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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [statsFeaturesEnabledProvider.overrideWithValue(false)],
        child: MaterialApp(
          theme: sakuraThemeData,
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: Align(
              alignment: Alignment.topRight,
              child: SizedBox(
                height: 44,
                child: MovieSortMenuButton(
                  filterState: MovieFilterState.initial,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    await tester.pumpAndSettle();

    expect(find.text('热度'), findsNothing);
    expect(find.text('发行时间'), findsOneWidget);
  });

  testWidgets('移动端排序抽屉连续切换方向保留个人评分维度', (tester) async {
    final emitted = <MovieFilterState>[];
    final initialState = MovieFilterState.initial.copyWith(
      sortField: MovieSortField.myScore,
      sortDirection: SortDirection.desc,
      dimensionSortId: 7,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [statsFeaturesEnabledProvider.overrideWithValue(true)],
        child: MaterialApp(
          theme: sakuraMobileThemeData,
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: Center(
              child: _MobileMovieSortHarness(
                initialState: initialState,
                onEmitted: emitted.add,
              ),
            ),
          ),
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [statsFeaturesEnabledProvider.overrideWithValue(true)],
        child: MaterialApp(
          theme: sakuraMobileThemeData,
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: Scaffold(
            body: Center(
              child: _MobileMovieSortHarness(
                initialState: initialState,
                onEmitted: emitted.add,
              ),
            ),
          ),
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
}

class _MobileMovieSortHarness extends StatefulWidget {
  const _MobileMovieSortHarness({
    required this.initialState,
    required this.onEmitted,
  });

  final MovieFilterState initialState;
  final ValueChanged<MovieFilterState> onEmitted;

  @override
  State<_MobileMovieSortHarness> createState() => _MobileMovieSortHarnessState();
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
