import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakuramedia/app/onboarding_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'in-memory onboarding store tracks all hints independently',
    () async {
      final store = InMemoryOnboardingStore();

      expect(store.hasSeenPerformanceHint, isFalse);
      expect(store.hasSeenPlayerShortcutsHint, isFalse);
      expect(store.hasSeenMovieSubscriptionHint, isFalse);
      expect(store.hasSeenActorSubscriptionHint, isFalse);
      expect(store.hasSeenPlayerThumbnailHint, isFalse);

      await store.markPlayerShortcutsHintSeen();
      expect(store.hasSeenPerformanceHint, isFalse);
      expect(store.hasSeenPlayerShortcutsHint, isTrue);
      expect(store.hasSeenMovieSubscriptionHint, isFalse);
      expect(store.hasSeenActorSubscriptionHint, isFalse);
      expect(store.hasSeenPlayerThumbnailHint, isFalse);

      await store.markMovieSubscriptionHintSeen();
      expect(store.hasSeenMovieSubscriptionHint, isTrue);
      expect(store.hasSeenActorSubscriptionHint, isFalse);
      expect(store.hasSeenPlayerThumbnailHint, isFalse);

      await store.markActorSubscriptionHintSeen();
      expect(store.hasSeenActorSubscriptionHint, isTrue);
      expect(store.hasSeenPlayerThumbnailHint, isFalse);

      await store.markPlayerThumbnailHintSeen();
      expect(store.hasSeenPlayerThumbnailHint, isTrue);
    },
  );

  test(
    'shared preferences onboarding store persists all onboarding hints',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = SharedPreferencesOnboardingStore(preferences);

      expect(store.hasSeenPlayerShortcutsHint, isFalse);
      expect(store.hasSeenMovieSubscriptionHint, isFalse);
      expect(store.hasSeenActorSubscriptionHint, isFalse);
      expect(store.hasSeenPlayerThumbnailHint, isFalse);

      await store.markPlayerShortcutsHintSeen();
      await store.markMovieSubscriptionHintSeen();
      await store.markActorSubscriptionHintSeen();
      await store.markPlayerThumbnailHintSeen();

      expect(store.hasSeenPlayerShortcutsHint, isTrue);
      expect(store.hasSeenMovieSubscriptionHint, isTrue);
      expect(store.hasSeenActorSubscriptionHint, isTrue);
      expect(store.hasSeenPlayerThumbnailHint, isTrue);
      expect(
        preferences.getBool(
          SharedPreferencesOnboardingStore.playerShortcutsHintSeenKey,
        ),
        isTrue,
      );
      expect(
        preferences.getBool(
          SharedPreferencesOnboardingStore.movieSubscriptionHintSeenKey,
        ),
        isTrue,
      );
      expect(
        preferences.getBool(
          SharedPreferencesOnboardingStore.actorSubscriptionHintSeenKey,
        ),
        isTrue,
      );
      expect(
        preferences.getBool(
          SharedPreferencesOnboardingStore.playerThumbnailHintSeenKey,
        ),
        isTrue,
      );

      final reloaded = SharedPreferencesOnboardingStore(preferences);
      expect(reloaded.hasSeenPlayerShortcutsHint, isTrue);
      expect(reloaded.hasSeenMovieSubscriptionHint, isTrue);
      expect(reloaded.hasSeenActorSubscriptionHint, isTrue);
      expect(reloaded.hasSeenPlayerThumbnailHint, isTrue);
    },
  );
}
