import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';

void main() {
  testWidgets('heat badge follows the stats capability', (tester) async {
    await tester.pumpWidget(_wrap(statsEnabled: false));

    expect(
      find.widgetWithIcon(AppMediaBadge, Icons.local_fire_department_rounded),
      findsNothing,
    );

    await tester.pumpWidget(_wrap(statsEnabled: true));

    expect(
      find.widgetWithIcon(AppMediaBadge, Icons.local_fire_department_rounded),
      findsOneWidget,
    );
  });

  testWidgets('unfinished watch progress renders a visible fill', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        statsEnabled: false,
        watchProgress: const MovieWatchProgressDto(
          mediaId: 1,
          positionSeconds: 50,
          durationSeconds: 100,
          lastWatchedAt: null,
          finished: false,
        ),
      ),
    );

    final fill = find.descendant(
      of: find.byType(FractionallySizedBox),
      matching: find.byType(ColoredBox),
    );
    expect(fill, findsOneWidget);
    final size = tester.getSize(fill);
    expect(size.height, greaterThan(0));
    expect(size.width, greaterThan(0));
  });
}

Widget _wrap({
  required bool statsEnabled,
  MovieWatchProgressDto? watchProgress,
}) {
  return ProviderScope(
    overrides: [statsFeaturesEnabledProvider.overrideWithValue(statsEnabled)],
    child: MaterialApp(
      theme: sakuraThemeData,
      locale: const Locale('zh'),
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 220,
            height: 320,
            child: MovieSummaryCard(
              movie: MovieListItemDto(
                id: 1,
                movieNumber: 'ABC-001',
                title: 'Movie',
                coverImage: null,
                releaseDate: DateTime(2024, 1, 2),
                durationMinutes: 120,
                heat: 100,
                isSubscribed: false,
                canPlay: false,
                watchProgress: watchProgress,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
