import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 一次性上手提示状态。生产在应用组合根注入 SharedPreferences 实现。
final onboardingStoreProvider = Provider<OnboardingStore>(
  (ref) => InMemoryOnboardingStore(),
);

/// 一次性上手提示的本地状态。
abstract class OnboardingStore {
  bool get hasSeenPerformanceHint;

  bool get hasSeenPlayerShortcutsHint;

  bool get hasSeenMovieSubscriptionHint;

  bool get hasSeenActorSubscriptionHint;

  bool get hasSeenPlayerThumbnailHint;

  Future<void> markPerformanceHintSeen();

  Future<void> markPlayerShortcutsHintSeen();

  Future<void> markMovieSubscriptionHintSeen();

  Future<void> markActorSubscriptionHintSeen();

  Future<void> markPlayerThumbnailHintSeen();
}

class SharedPreferencesOnboardingStore implements OnboardingStore {
  SharedPreferencesOnboardingStore(this._preferences);

  static const String performanceHintSeenKey =
      'onboarding.performance_hint_seen';
  static const String playerShortcutsHintSeenKey =
      'onboarding.player_shortcuts_hint_seen';
  static const String movieSubscriptionHintSeenKey =
      'onboarding.movie_subscription_hint_seen';
  static const String actorSubscriptionHintSeenKey =
      'onboarding.actor_subscription_hint_seen';
  static const String playerThumbnailHintSeenKey =
      'onboarding.player_thumbnail_hint_seen';

  final SharedPreferences _preferences;

  static Future<OnboardingStore> create() async {
    final preferences = await SharedPreferences.getInstance();
    return SharedPreferencesOnboardingStore(preferences);
  }

  @override
  bool get hasSeenPerformanceHint =>
      _preferences.getBool(performanceHintSeenKey) ?? false;

  @override
  bool get hasSeenPlayerShortcutsHint =>
      _preferences.getBool(playerShortcutsHintSeenKey) ?? false;

  @override
  bool get hasSeenMovieSubscriptionHint =>
      _preferences.getBool(movieSubscriptionHintSeenKey) ?? false;

  @override
  bool get hasSeenActorSubscriptionHint =>
      _preferences.getBool(actorSubscriptionHintSeenKey) ?? false;

  @override
  bool get hasSeenPlayerThumbnailHint =>
      _preferences.getBool(playerThumbnailHintSeenKey) ?? false;

  Future<void> _markSeen(String key) async {
    try {
      await _preferences.setBool(key, true);
    } catch (_) {
      // 持久化失败不阻塞提示展示；最坏情况下下次进入再提示一次。
    }
  }

  @override
  Future<void> markPerformanceHintSeen() => _markSeen(performanceHintSeenKey);

  @override
  Future<void> markPlayerShortcutsHintSeen() =>
      _markSeen(playerShortcutsHintSeenKey);

  @override
  Future<void> markMovieSubscriptionHintSeen() =>
      _markSeen(movieSubscriptionHintSeenKey);

  @override
  Future<void> markActorSubscriptionHintSeen() =>
      _markSeen(actorSubscriptionHintSeenKey);

  @override
  Future<void> markPlayerThumbnailHintSeen() =>
      _markSeen(playerThumbnailHintSeenKey);
}

class InMemoryOnboardingStore implements OnboardingStore {
  InMemoryOnboardingStore([
    this._hasSeenPerformanceHint = false,
    bool hasSeenPlayerShortcutsHint = false,
    bool hasSeenMovieSubscriptionHint = false,
    bool hasSeenActorSubscriptionHint = false,
    bool hasSeenPlayerThumbnailHint = false,
  ]) : _hasSeenPlayerShortcutsHint = hasSeenPlayerShortcutsHint,
       _hasSeenMovieSubscriptionHint = hasSeenMovieSubscriptionHint,
       _hasSeenActorSubscriptionHint = hasSeenActorSubscriptionHint,
       _hasSeenPlayerThumbnailHint = hasSeenPlayerThumbnailHint;

  bool _hasSeenPerformanceHint;
  bool _hasSeenPlayerShortcutsHint;
  bool _hasSeenMovieSubscriptionHint;
  bool _hasSeenActorSubscriptionHint;
  bool _hasSeenPlayerThumbnailHint;

  @override
  bool get hasSeenPerformanceHint => _hasSeenPerformanceHint;

  @override
  bool get hasSeenPlayerShortcutsHint => _hasSeenPlayerShortcutsHint;

  @override
  bool get hasSeenMovieSubscriptionHint => _hasSeenMovieSubscriptionHint;

  @override
  bool get hasSeenActorSubscriptionHint => _hasSeenActorSubscriptionHint;

  @override
  bool get hasSeenPlayerThumbnailHint => _hasSeenPlayerThumbnailHint;

  @override
  Future<void> markPerformanceHintSeen() async {
    _hasSeenPerformanceHint = true;
  }

  @override
  Future<void> markPlayerShortcutsHintSeen() async {
    _hasSeenPlayerShortcutsHint = true;
  }

  @override
  Future<void> markMovieSubscriptionHintSeen() async {
    _hasSeenMovieSubscriptionHint = true;
  }

  @override
  Future<void> markActorSubscriptionHintSeen() async {
    _hasSeenActorSubscriptionHint = true;
  }

  @override
  Future<void> markPlayerThumbnailHintSeen() async {
    _hasSeenPlayerThumbnailHint = true;
  }
}
