import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_detail_action_menu.dart';
import 'package:sakuramedia/l10n/app_localizations_en.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

/// 中日韩统一表意文字，用于判定「英文界面漏出中文」。
final RegExp _cjk = RegExp(r'[\u4e00-\u9fff]');

String _labelOf(
  List<MovieDetailActionDescriptor> actions,
  MovieDetailActionType type,
) {
  return actions.firstWhere((action) => action.type == type).label;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'buildMovieDetailActionDescriptors keeps action order and prerequisites',
    () {
      final actions = buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: false,
        isCollection: false,
        isBlacklisted: false,
      );

      expect(actions.map((action) => action.type), <MovieDetailActionType>[
        MovieDetailActionType.toggleSubscription,
        MovieDetailActionType.openMagnetSearch,
        MovieDetailActionType.toggleCollectionType,
        MovieDetailActionType.markWatched,
        MovieDetailActionType.toggleBlacklist,
        MovieDetailActionType.refreshMetadata,
      ]);
      expect(
        actions
            .firstWhere(
              (action) =>
                  action.type == MovieDetailActionType.toggleCollectionType,
            )
            .label,
        isNotEmpty,
      );

      final blacklistedActions = buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: false,
        isCollection: true,
        isBlacklisted: true,
      );
      expect(
        blacklistedActions.map((action) => action.type),
        isNot(contains(MovieDetailActionType.toggleSubscription)),
      );
      // 合集 / 单体、屏蔽 / 取消屏蔽是两种不同意图，文案必须能区分。
      expect(
        _labelOf(
          blacklistedActions,
          MovieDetailActionType.toggleCollectionType,
        ),
        isNot(_labelOf(actions, MovieDetailActionType.toggleCollectionType)),
      );
      expect(
        _labelOf(blacklistedActions, MovieDetailActionType.toggleBlacklist),
        isNot(_labelOf(actions, MovieDetailActionType.toggleBlacklist)),
      );
    },
  );

  test(
    'buildMovieDetailActionDescriptors switches mark action by watch state',
    () {
      final unwatched = buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: false,
        isCollection: false,
        isBlacklisted: false,
        isWatched: false,
      );
      final watched = buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: false,
        isCollection: false,
        isBlacklisted: false,
        isWatched: true,
      );

      expect(
        unwatched.map((action) => action.type),
        contains(MovieDetailActionType.markWatched),
      );
      expect(
        watched.map((action) => action.type),
        contains(MovieDetailActionType.markUnwatched),
      );
      expect(
        _labelOf(watched, MovieDetailActionType.markUnwatched),
        isNot(_labelOf(unwatched, MovieDetailActionType.markWatched)),
      );
    },
  );

  test('buildMovieDetailActionDescriptors follows the caller locale', () {
    final en = buildMovieDetailActionDescriptors(
      l10n: AppLocalizationsEn(),
      isSubscribed: false,
      isCollection: false,
      isBlacklisted: false,
      canCast: true,
      canMergePlayback: true,
    );
    final zh = buildMovieDetailActionDescriptors(
      l10n: AppLocalizationsZh(),
      isSubscribed: false,
      isCollection: false,
      isBlacklisted: false,
      canCast: true,
      canMergePlayback: true,
    );

    // 英文界面不得出现中文：操作菜单曾经整段硬编码中文。
    for (final action in en) {
      expect(_cjk.hasMatch(action.label), isFalse);
    }
    expect(
      en.map((action) => action.label),
      isNot(zh.map((action) => action.label)),
    );
  });

  test(
    'buildMovieDetailActionDescriptors prepends cast action when enabled',
    () {
      final actions = buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: false,
        isCollection: false,
        isBlacklisted: false,
        canCast: true,
      );

      expect(actions.first.type, MovieDetailActionType.castToDevice);
      expect(actions.first.label, isNotEmpty);
    },
  );

  test(
    'buildMovieDetailActionDescriptors offers external playback when supported',
    () {
      final actions = buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: false,
        isCollection: false,
        isBlacklisted: false,
        canCast: true,
        canUseExternalPlayer: true,
      );

      expect(
        actions.take(2).map((action) => action.type),
        <MovieDetailActionType>[
          MovieDetailActionType.castToDevice,
          MovieDetailActionType.openExternalPlayer,
        ],
      );
      expect(
        _labelOf(actions, MovieDetailActionType.openExternalPlayer),
        isNotEmpty,
      );
    },
  );

  test(
    'buildMovieDetailActionDescriptors groups merged playback with players',
    () {
      final actions = buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: false,
        isCollection: false,
        isBlacklisted: false,
        canCast: true,
        canUseExternalPlayer: true,
        canMergePlayback: true,
      );

      expect(
        actions.take(3).map((action) => action.type),
        <MovieDetailActionType>[
          MovieDetailActionType.castToDevice,
          MovieDetailActionType.openExternalPlayer,
          MovieDetailActionType.mergePlayback,
        ],
      );
      expect(_labelOf(actions, MovieDetailActionType.mergePlayback), '合并播放');
    },
  );

  test('buildMovieDetailActionDescriptors shows casting label when active', () {
    final actions = buildMovieDetailActionDescriptors(
      l10n: AppLocalizationsZh(),
      isSubscribed: false,
      isCollection: false,
      isBlacklisted: false,
      castSessionLabel: 'Living room TV',
    );

    expect(actions.first.type, MovieDetailActionType.castToDevice);
    // 正在投屏时优先显示调用方给的会话名，而不是通用「投屏到电视」。
    expect(actions.first.label, 'Living room TV');
  });

  test('buildMovieDetailActionMenuItems marks semantic groups', () {
    final actions = buildMovieDetailActionDescriptors(
      l10n: AppLocalizationsZh(),
      isSubscribed: false,
      isCollection: false,
      isBlacklisted: false,
      canCast: true,
    );
    final items = buildMovieDetailActionMenuItems(actions);

    expect(
      items
          .firstWhere(
            (item) => item.value == MovieDetailActionType.toggleSubscription,
          )
          .showDividerBefore,
      isTrue,
    );
    expect(
      items
          .firstWhere(
            (item) => item.value == MovieDetailActionType.toggleBlacklist,
          )
          .showDividerBefore,
      isTrue,
    );
    expect(
      items
          .firstWhere(
            (item) => item.value == MovieDetailActionType.refreshMetadata,
          )
          .showDividerBefore,
      isFalse,
    );

    final subscribedItems = buildMovieDetailActionMenuItems(
      buildMovieDetailActionDescriptors(
        l10n: AppLocalizationsZh(),
        isSubscribed: true,
        isCollection: false,
        isBlacklisted: false,
        canCast: true,
      ),
    );
    expect(
      subscribedItems
          .firstWhere(
            (item) => item.value == MovieDetailActionType.refreshMetadata,
          )
          .showDividerBefore,
      isTrue,
    );
  });
}
