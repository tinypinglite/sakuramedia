import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_action_menu.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

String _labelOf(
  List<MovieDetailActionDescriptor> actions,
  MovieDetailActionType type,
) {
  return actions.firstWhere((action) => action.type == type).label;
}

List<MovieDetailActionDescriptor> _descriptors({
  bool isSubscribed = false,
  bool isCollection = false,
  bool isBlacklisted = false,
  bool isWatched = false,
  bool canCast = false,
  bool canUseExternalPlayer = false,
  bool canMergePlayback = false,
  String? castSessionLabel,
}) {
  return buildMovieDetailActionDescriptors(
    l10n: AppLocalizationsZh(),
    isSubscribed: isSubscribed,
    isCollection: isCollection,
    isBlacklisted: isBlacklisted,
    isWatched: isWatched,
    canCast: canCast,
    canUseExternalPlayer: canUseExternalPlayer,
    canMergePlayback: canMergePlayback,
    castSessionLabel: castSessionLabel,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('keeps default action order and switches state-dependent actions', () {
    final defaults = _descriptors();
    expect(defaults.map((action) => action.type), <MovieDetailActionType>[
      MovieDetailActionType.toggleSubscription,
      MovieDetailActionType.openMagnetSearch,
      MovieDetailActionType.toggleCollectionType,
      MovieDetailActionType.markWatched,
      MovieDetailActionType.toggleBlacklist,
      MovieDetailActionType.refreshMetadata,
      MovieDetailActionType.manualScrape,
      MovieDetailActionType.translateText,
    ]);

    final toggled = _descriptors(
      isCollection: true,
      isBlacklisted: true,
      isWatched: true,
    );
    expect(
      toggled.map((action) => action.type),
      containsAll(<MovieDetailActionType>[
        MovieDetailActionType.toggleSubscription,
        MovieDetailActionType.markUnwatched,
      ]),
    );
    expect(
      _labelOf(toggled, MovieDetailActionType.toggleCollectionType),
      isNot(_labelOf(defaults, MovieDetailActionType.toggleCollectionType)),
    );
    expect(
      _labelOf(toggled, MovieDetailActionType.toggleBlacklist),
      isNot(_labelOf(defaults, MovieDetailActionType.toggleBlacklist)),
    );
    expect(
      _labelOf(toggled, MovieDetailActionType.markUnwatched),
      isNot(_labelOf(defaults, MovieDetailActionType.markWatched)),
    );
  });

  test(
    'prepends player group in order and prefers active cast session label',
    () {
      final fullPlayers = _descriptors(
        canCast: true,
        canUseExternalPlayer: true,
        canMergePlayback: true,
      );
      expect(
        fullPlayers.take(3).map((action) => action.type),
        <MovieDetailActionType>[
          MovieDetailActionType.castToDevice,
          MovieDetailActionType.openExternalPlayer,
          MovieDetailActionType.mergePlayback,
        ],
      );
      expect(
        _labelOf(fullPlayers, MovieDetailActionType.mergePlayback),
        '合并播放',
      );

      final activeCast = _descriptors(castSessionLabel: 'Living room TV');
      expect(activeCast.first.type, MovieDetailActionType.castToDevice);
      expect(activeCast.first.label, 'Living room TV');
    },
  );

  test('inserts addCollectionPrefix after toggleCollectionType', () {
    final items = buildMovieDetailActionDescriptors(
      l10n: AppLocalizationsZh(),
      isSubscribed: false,
      isCollection: false,
      isBlacklisted: false,
      collectionPrefix: 'OFJE',
    );
    final i = items.indexWhere(
      (a) => a.type == MovieDetailActionType.toggleCollectionType,
    );
    expect(items[i + 1].type, MovieDetailActionType.addCollectionPrefix);
    expect(items[i + 1].label, '将前缀 OFJE 加入合集规则');
  });
}
