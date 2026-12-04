import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakuramedia/app/onboarding_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'in-memory onboarding store tracks player shortcuts hint independently',
    () async {
      final store = InMemoryOnboardingStore();

      expect(store.hasSeenPerformanceHint, isFalse);
      expect(store.hasSeenPlayerShortcutsHint, isFalse);

      await store.markPlayerShortcutsHintSeen();
      expect(store.hasSeenPerformanceHint, isFalse);
      expect(store.hasSeenPlayerShortcutsHint, isTrue);
    },
  );

  test(
    'shared preferences onboarding store persists player shortcuts hint',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = SharedPreferencesOnboardingStore(preferences);

      expect(store.hasSeenPlayerShortcutsHint, isFalse);
      await store.markPlayerShortcutsHintSeen();
      expect(store.hasSeenPlayerShortcutsHint, isTrue);
      expect(
        preferences.getBool(
          SharedPreferencesOnboardingStore.playerShortcutsHintSeenKey,
        ),
        isTrue,
      );

      final reloaded = SharedPreferencesOnboardingStore(preferences);
      expect(reloaded.hasSeenPlayerShortcutsHint, isTrue);
    },
  );
}
