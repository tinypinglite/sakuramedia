import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/first_subscription_hint.dart';
import 'package:sakuramedia/app/onboarding_store.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

void main() {
  Future<({GlobalKey<ScaffoldState> scaffoldKey, WidgetRef ref})> pumpHost(
    WidgetTester tester, {
    required InMemoryOnboardingStore store,
    required VoidCallback onOpenPolicy,
  }) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    final scaffoldKey = GlobalKey<ScaffoldState>();
    late WidgetRef capturedRef;

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: AppSurfaceRuntime.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          child: AppPlatformScope(
            platform: AppPlatform.desktop,
            child: FirstSubscriptionHintHost(
              onboardingStore: store,
              platform: AppPlatform.desktop,
              navigatorKey: navigatorKey,
              onOpenDownloadSelectionPolicy: onOpenPolicy,
              child: MaterialApp(
                navigatorKey: navigatorKey,
                theme: sakuraDesktopThemeData,
                locale: const Locale('zh'),
                localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
                home: Scaffold(
                  key: scaffoldKey,
                  body: Consumer(
                    builder: (_, ref, _) {
                      capturedRef = ref;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (scaffoldKey: scaffoldKey, ref: capturedRef);
  }

  testWidgets(
    'shows movie subscription hint once, persists flag, and invokes policy callback',
    (tester) async {
      final store = InMemoryOnboardingStore();
      var policyOpens = 0;
      final host = await pumpHost(
        tester,
        store: store,
        onOpenPolicy: () => policyOpens += 1,
      );

      host.ref
          .read(movieSubscriptionEventsProvider.notifier)
          .reportChange(movieNumber: 'ABC-001', isSubscribed: true);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('first-movie-subscription-hint')),
        findsOneWidget,
      );
      expect(store.hasSeenMovieSubscriptionHint, isTrue);

      await tester.tap(
        find.byKey(const Key('first-movie-subscription-hint-policy')),
      );
      await tester.pumpAndSettle();

      expect(policyOpens, 1);
      expect(
        find.byKey(const Key('first-movie-subscription-hint')),
        findsNothing,
      );

      host.ref
          .read(movieSubscriptionEventsProvider.notifier)
          .reportChange(movieNumber: 'ABC-002', isSubscribed: true);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('first-movie-subscription-hint')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'shows actor subscription hint once and dismisses cleanly without reopening',
    (tester) async {
      final store = InMemoryOnboardingStore();
      final host = await pumpHost(
        tester,
        store: store,
        onOpenPolicy: () {},
      );

      host.ref
          .read(actorSubscriptionEventsProvider.notifier)
          .reportChange(actorId: 42, isSubscribed: true);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('first-actor-subscription-hint')),
        findsOneWidget,
      );
      expect(store.hasSeenActorSubscriptionHint, isTrue);

      await tester.tap(
        find.byKey(const Key('first-actor-subscription-hint-dismiss')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('first-actor-subscription-hint')),
        findsNothing,
      );

      host.ref
          .read(actorSubscriptionEventsProvider.notifier)
          .reportChange(actorId: 43, isSubscribed: true);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('first-actor-subscription-hint')),
        findsNothing,
      );
    },
  );

  testWidgets('ignores unsubscribe events and marks neither flag', (
    tester,
  ) async {
    final store = InMemoryOnboardingStore();
    final host = await pumpHost(
      tester,
      store: store,
      onOpenPolicy: () {},
    );

    host.ref
        .read(movieSubscriptionEventsProvider.notifier)
        .reportChange(movieNumber: 'ABC-001', isSubscribed: false);
    host.ref
        .read(actorSubscriptionEventsProvider.notifier)
        .reportChange(actorId: 42, isSubscribed: false);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('first-movie-subscription-hint')), findsNothing);
    expect(find.byKey(const Key('first-actor-subscription-hint')), findsNothing);
    expect(store.hasSeenMovieSubscriptionHint, isFalse);
    expect(store.hasSeenActorSubscriptionHint, isFalse);
  });
}
