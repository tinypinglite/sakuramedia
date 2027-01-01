import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_inspector_panel.dart';
import 'package:sakuramedia/features/playlists/providers/playlists_overview_provider.dart';
import 'package:sakuramedia/features/playlists/widgets/movie_playlist_pickers.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/shared/widgets/movie_number_copy_button.dart';
import 'package:sakuramedia/features/downloads/widgets/subscription_feedback.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

enum _MovieCollectionFeatureMenuAction {
  enterSelection,
  toggleSubscription,
  managePlaylists,
  toggleWatchState,
  openMagnetSearch,
  copyMovieNumber,
  toggleCollectionType,
  addCollectionPrefix,
  blacklist,
  unblacklist,
}

typedef _MovieCollectionStatusLookupResult = ({
  MovieCollectionStatusDto? status,
  String? errorMessage,
});

/// 列表页右键/长按菜单的便捷入口。
///
/// [isSubscribed] 为 null 时菜单不显示"订阅/取消订阅"项;
/// 传入布尔值时按当前状态显示"订阅影片" / "取消订阅"。
void requestMovieCollectionMenu(
  BuildContext context,
  String movieNumber,
  Offset globalPosition, {
  bool? isSubscribed,
  bool isBlacklisted = false,
  bool? isWatched,
  String? movieTitle,
  String? movieCoverUrl,
  bool? mobile,
  VoidCallback? onEnterSelection,
  VoidCallback? onBlacklisted,
  VoidCallback? onUnblacklisted,
}) {
  showMovieCollectionFeatureActionMenu(
    context: context,
    movieNumber: movieNumber,
    globalPosition: globalPosition,
    isSubscribed: isSubscribed,
    isBlacklisted: isBlacklisted,
    isWatched: isWatched,
    movieTitle: movieTitle,
    movieCoverUrl: movieCoverUrl,
    mobile: mobile,
    onEnterSelection: onEnterSelection,
    onBlacklisted: onBlacklisted,
    onUnblacklisted: onUnblacklisted,
  );
}

/// [onEnterSelection] 非空时菜单首项为「选择」——移动端多选入口从此挂在卡片长按
/// 上，列表顶栏不再常驻「选择」按钮。桌面端不传，多选入口仍在顶栏。
///
/// 传了它还会**跳过合集状态预查**：长按是即时交互，不该先等一个网络请求才弹菜单，
/// 代价是合集项文案退化为中性的「标记为合集/单体」，真正点下去时才查。
Future<void> showMovieCollectionFeatureActionMenu({
  required BuildContext context,
  required String movieNumber,
  required Offset globalPosition,
  bool? isSubscribed,
  bool isBlacklisted = false,
  bool? isWatched,
  String? movieTitle,
  String? movieCoverUrl,
  bool? mobile,
  VoidCallback? onEnterSelection,
  VoidCallback? onBlacklisted,
  VoidCallback? onUnblacklisted,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final moviesApi = container.read(moviesApiProvider);
  final l10n = AppLocalizations.of(context);
  final isMobile =
      mobile ?? (AppPlatformScope.maybeOf(context) == AppPlatform.mobile);
  final deferLookup = onEnterSelection != null;
  final suggestedPrefix = extractMovieCollectionPrefix(movieNumber);

  _MovieCollectionStatusLookupResult? statusResult;
  if (!deferLookup) {
    statusResult = await _lookupCollectionStatus(
      moviesApi: moviesApi,
      movieNumber: movieNumber,
      l10n: l10n,
    );
    if (!context.mounted) {
      return;
    }
  }

  final action = await _showMovieCollectionFeatureMenu(
    context: context,
    isCollection: statusResult?.status?.isCollection,
    suggestedPrefix: suggestedPrefix,
    isSubscribed: isSubscribed,
    isBlacklisted: isBlacklisted,
    isWatched: isWatched,
    globalPosition: globalPosition,
    canEnterSelection: onEnterSelection != null,
  );
  if (action == null || !context.mounted) {
    return;
  }

  switch (action) {
    case _MovieCollectionFeatureMenuAction.enterSelection:
      onEnterSelection?.call();
      return;
    case _MovieCollectionFeatureMenuAction.toggleSubscription:
      if (isSubscribed == null) {
        return;
      }
      await _handleToggleSubscriptionAction(
        context: context,
        movieNumber: movieNumber,
        isSubscribed: isSubscribed,
      );
      return;
    case _MovieCollectionFeatureMenuAction.managePlaylists:
      await showMoviePlaylistPickerDialog(
        context,
        movieNumber: movieNumber,
        presentation: isMobile
            ? AppAdaptiveModalVariant.drawer
            : AppAdaptiveModalVariant.dialog,
      );
      if (context.mounted) {
        final targetContainer = ProviderScope.containerOf(
          context,
          listen: false,
        );
        targetContainer.invalidate(movieDetailProvider(movieNumber));
        targetContainer.invalidate(playlistsOverviewProvider);
      }
      return;
    case _MovieCollectionFeatureMenuAction.toggleWatchState:
      if (isWatched == null) {
        return;
      }
      final targetWatched = !isWatched;
      try {
        await moviesApi.setMovieWatchState(
          movieNumber: movieNumber,
          state: targetWatched
              ? MovieWatchStatusFilter.watched
              : MovieWatchStatusFilter.unwatched,
        );
        if (!context.mounted) {
          return;
        }
        final targetContainer = ProviderScope.containerOf(
          context,
          listen: false,
        );
        targetContainer
            .read(movieWatchStateEventsProvider.notifier)
            .reportChange(movieNumber: movieNumber, isWatched: targetWatched);
        targetContainer.invalidate(movieDetailProvider(movieNumber));
        showToast(
          targetWatched
              ? l10n.movieWatchStateMarkedWatched
              : l10n.movieWatchStateMarkedUnwatched,
          tone: AppToastTone.success,
        );
      } catch (error) {
        if (!context.mounted) {
          return;
        }
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.movieWatchStateUpdateFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
      return;
    case _MovieCollectionFeatureMenuAction.openMagnetSearch:
      await showMovieDetailInspector(
        context: context,
        movieNumber: movieNumber,
        selectedMedia: null,
        pane: MovieDetailInspectorPane.magnetSearch,
        mobile: isMobile,
        movieTitle: movieTitle,
        movieCoverUrl: movieCoverUrl,
      );
      return;
    case _MovieCollectionFeatureMenuAction.copyMovieNumber:
      await copyMovieNumber(context, movieNumber);
      return;
    case _MovieCollectionFeatureMenuAction.toggleCollectionType:
      // 菜单打开时已预查过状态（长按场景除外），这里复用，避免重复请求。
      final resolved =
          statusResult ??
          await _lookupCollectionStatus(
            moviesApi: moviesApi,
            movieNumber: movieNumber,
            l10n: l10n,
          );
      if (!context.mounted) {
        return;
      }
      await _handleCollectionTypeToggleAction(
        context: context,
        movieNumber: movieNumber,
        statusResult: resolved,
        moviesApi: moviesApi,
      );
      return;
    case _MovieCollectionFeatureMenuAction.addCollectionPrefix:
      if (suggestedPrefix == null) {
        return;
      }
      await confirmAndAddMovieCollectionPrefix(
        context: context,
        prefix: suggestedPrefix,
        mobile: isMobile,
      );
      return;
    case _MovieCollectionFeatureMenuAction.blacklist:
      await blacklistMovie(
        context: context,
        movieNumber: movieNumber,
        onBlacklisted: onBlacklisted,
      );
      return;
    case _MovieCollectionFeatureMenuAction.unblacklist:
      await unblacklistMovie(
        context: context,
        movieNumber: movieNumber,
        onUnblacklisted: onUnblacklisted,
      );
      return;
  }
}

/// 切换影片「合集 / 单体」标记：先查当前状态再切换，成功后广播并 toast。
/// 右键菜单与卡片悬停动作行共用这一入口。
Future<void> toggleMovieCollectionType({
  required BuildContext context,
  required String movieNumber,
}) async {
  final moviesApi = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(moviesApiProvider);
  final statusResult = await _lookupCollectionStatus(
    moviesApi: moviesApi,
    movieNumber: movieNumber,
    l10n: AppLocalizations.of(context),
  );
  if (!context.mounted) {
    return;
  }
  await _handleCollectionTypeToggleAction(
    context: context,
    movieNumber: movieNumber,
    statusResult: statusResult,
    moviesApi: moviesApi,
  );
}

/// 屏蔽影片（确认后隐藏出正常列表与推荐）。右键菜单与卡片悬停动作行共用。
Future<void> blacklistMovie({
  required BuildContext context,
  required String movieNumber,
  VoidCallback? onBlacklisted,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final moviesApi = container.read(moviesApiProvider);
  final l10n = AppLocalizations.of(context);
  final confirmed = await showAppConfirmDialog(
    context,
    title: l10n.movieActionBlacklistMovie,
    message: l10n.movieActionBlacklistMovieMessage,
    confirmLabel: l10n.movieActionBlacklistConfirm,
    cancelLabel: l10n.commonCancel,
    danger: true,
    failureFallback: l10n.movieActionBlacklistMovieFailed,
    onConfirm: () => moviesApi.setMoviesBlacklisted(
      movieNumbers: <String>[movieNumber],
      isBlacklisted: true,
    ),
  );
  if (confirmed && context.mounted) {
    container
        .read(movieBlacklistEventsProvider.notifier)
        .reportChange(movieNumber: movieNumber, isBlacklisted: true);
    onBlacklisted?.call();
    showToast(l10n.movieActionMovieBlacklisted, tone: AppToastTone.success);
  }
}

/// 取消屏蔽影片（直接解除黑名单并广播状态同步）。右键菜单与卡片悬停动作行共用。
Future<void> unblacklistMovie({
  required BuildContext context,
  required String movieNumber,
  VoidCallback? onUnblacklisted,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final moviesApi = container.read(moviesApiProvider);
  final l10n = AppLocalizations.of(context);
  try {
    await moviesApi.setMoviesBlacklisted(
      movieNumbers: <String>[movieNumber],
      isBlacklisted: false,
    );
    container
        .read(movieBlacklistEventsProvider.notifier)
        .reportChange(movieNumber: movieNumber, isBlacklisted: false);
    if (!context.mounted) {
      return;
    }
    onUnblacklisted?.call();
    showToast(l10n.moviePageUnblacklisted, tone: AppToastTone.success);
  } catch (error) {
    if (!context.mounted) {
      return;
    }
    showToast(
      apiErrorMessage(
        error,
        fallback: l10n.moviePageUnblacklistFailed,
        l10n: l10n,
      ),
      tone: AppToastTone.error,
    );
  }
}

/// 轻量确认弹窗：先拉取命中预览，确认后立即加入规则、标记存量影片并广播刷新列表。
Future<void> confirmAndAddMovieCollectionPrefix({
  required BuildContext context,
  required String prefix,
  required bool mobile,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final api = container.read(moviesApiProvider);
  final l10n = AppLocalizations.of(context);
  final MovieCollectionPrefixPreviewDto preview;
  try {
    preview = await api.previewMovieCollectionPrefix(prefix);
  } catch (error) {
    if (context.mounted) {
      showToast(
        apiErrorMessage(error, fallback: l10n.baseActionFailed, l10n: l10n),
        tone: AppToastTone.error,
      );
    }
    return;
  }
  if (!context.mounted) return;
  if (preview.alreadyExists && preview.willMarkCount == 0) {
    showToast(l10n.collectionPrefixAlreadyApplied(preview.prefix));
    return;
  }
  MovieCollectionPrefixAddResultDto? addedResult;
  final confirmed = await showAppConfirmDialog(
    context,
    dialogKey: const Key('collection-prefix-confirm-dialog'),
    title: l10n.movieActionAddCollectionPrefix(preview.prefix),
    message: l10n.collectionPrefixPreview(
      preview.matchedTotal,
      preview.willMarkCount,
      preview.alreadyCollectionCount,
      preview.skippedOwnedCount,
    ),
    confirmLabel: l10n.collectionPrefixConfirm,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    onConfirm: () async {
      final result = await api.addMovieCollectionPrefix(preview.prefix);
      addedResult = result;
      container.invalidate(movieCollectionRulesProvider);
      if (result.updatedMovieNumbers.isNotEmpty) {
        container.read(movieCollectionTypeEventsProvider.notifier).reportBatch([
          for (final movieNumber in result.updatedMovieNumbers)
            MovieCollectionTypeChange(
              movieNumber: movieNumber,
              targetType: MovieCollectionType.collection,
            ),
        ]);
      }
    },
  );
  if (confirmed && addedResult != null && context.mounted) {
    showToast(
      l10n.collectionPrefixAdded(
        addedResult!.prefix,
        addedResult!.updatedMovieNumbers.length,
      ),
      tone: AppToastTone.success,
    );
  }
}

Future<void> _handleToggleSubscriptionAction({
  required BuildContext context,
  required String movieNumber,
  required bool isSubscribed,
}) async {
  final result = await ProviderScope.containerOf(context, listen: false)
      .read(movieSubscriptionToggleProvider.notifier)
      .toggle(movieNumber: movieNumber, isSubscribed: isSubscribed);
  if (!context.mounted) return;
  showMovieSubscriptionFeedback(result, l10n: AppLocalizations.of(context));
}

Future<void> _handleCollectionTypeToggleAction({
  required BuildContext context,
  required String movieNumber,
  required _MovieCollectionStatusLookupResult statusResult,
  required MoviesApi moviesApi,
}) async {
  final status = statusResult.status;
  final l10n = AppLocalizations.of(context);
  if (status == null) {
    showToast(
      statusResult.errorMessage ?? l10n.movieActionCollectionStatusLoadFailed,
      tone: AppToastTone.error,
    );
    return;
  }

  final targetCollectionType = status.isCollection
      ? MovieCollectionType.single
      : MovieCollectionType.collection;
  final normalizedMovieNumber = status.movieNumber.trim();
  final displayMovieNumber = normalizedMovieNumber.isNotEmpty
      ? normalizedMovieNumber
      : movieNumber.trim().toUpperCase();

  try {
    final result = await moviesApi.updateMovieCollectionType(
      movieNumbers: <String>[displayMovieNumber],
      collectionType: targetCollectionType,
    );
    if (!context.mounted) {
      return;
    }
    if (result.updatedCount <= 0) {
      showToast(
        l10n.movieActionCollectionStatusUnmatched,
        tone: AppToastTone.warning,
      );
      return;
    }
    ProviderScope.containerOf(context, listen: false)
        .read(movieCollectionTypeEventsProvider.notifier)
        .reportChange(
          movieNumber: displayMovieNumber,
          targetType: targetCollectionType,
        );
    showToast(
      targetCollectionType == MovieCollectionType.collection
          ? l10n.movieActionMovieMarkedAsCollection(displayMovieNumber)
          : l10n.movieActionMovieMarkedAsSingle(displayMovieNumber),
      tone: AppToastTone.success,
    );
  } catch (error) {
    if (!context.mounted) {
      return;
    }
    showToast(
      apiErrorMessage(
        error,
        fallback: l10n.movieActionCollectionStatusUpdateFailed,
        l10n: l10n,
      ),
      tone: AppToastTone.error,
    );
  }
}

Future<_MovieCollectionStatusLookupResult> _lookupCollectionStatus({
  required MoviesApi moviesApi,
  required String movieNumber,
  required AppLocalizations l10n,
}) async {
  try {
    final status = await moviesApi.getMovieCollectionStatus(
      movieNumber: movieNumber,
    );
    return (status: status, errorMessage: null);
  } catch (error) {
    return (
      status: null,
      errorMessage: apiErrorMessage(
        error,
        fallback: l10n.movieActionCollectionStatusLoadFailed,
        l10n: l10n,
      ),
    );
  }
}

Future<_MovieCollectionFeatureMenuAction?> _showMovieCollectionFeatureMenu({
  required BuildContext context,
  required bool? isCollection,
  required String? suggestedPrefix,
  required bool? isSubscribed,
  required bool isBlacklisted,
  required bool? isWatched,
  required Offset globalPosition,
  required bool canEnterSelection,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppActionMenu<_MovieCollectionFeatureMenuAction>(
    context: context,
    globalPosition: globalPosition,
    items: <AppMenuItem<_MovieCollectionFeatureMenuAction>>[
      if (canEnterSelection)
        AppMenuItem(
          value: _MovieCollectionFeatureMenuAction.enterSelection,
          label: l10n.movieActionSelect,
          icon: Icons.check_circle_outline,
        ),
      if (isSubscribed != null)
        AppMenuItem(
          value: _MovieCollectionFeatureMenuAction.toggleSubscription,
          label: isSubscribed
              ? l10n.movieActionUnsubscribeMovie
              : l10n.movieActionSubscribeMovie,
          icon: isSubscribed
              ? Icons.favorite_border_rounded
              : Icons.favorite_rounded,
          tone: isSubscribed ? AppTextTone.error : AppTextTone.primary,
        ),
      AppMenuItem(
        value: _MovieCollectionFeatureMenuAction.managePlaylists,
        label: l10n.moviePagePlaylistAddAction,
        icon: Icons.playlist_add_rounded,
      ),
      if (isWatched != null)
        AppMenuItem(
          value: _MovieCollectionFeatureMenuAction.toggleWatchState,
          label: isWatched
              ? l10n.movieActionMarkUnwatched
              : l10n.movieActionMarkWatched,
          icon: isWatched ? Icons.remove_done_rounded : Icons.done_all_rounded,
        ),
      AppMenuItem(
        value: _MovieCollectionFeatureMenuAction.openMagnetSearch,
        label: l10n.widgetMovieMagnetSearchResources,
        icon: Icons.search_rounded,
      ),
      AppMenuItem(
        value: _MovieCollectionFeatureMenuAction.copyMovieNumber,
        label: l10n.commonCopyMovieNumber,
        icon: Icons.copy_rounded,
      ),
      AppMenuItem(
        value: _MovieCollectionFeatureMenuAction.toggleCollectionType,
        label: isCollection == null
            ? l10n.movieActionMarkAsCollectionOrSingle
            : (isCollection
                  ? l10n.movieActionMarkAsSingle
                  : l10n.movieActionMarkAsCollection),
        icon: Icons.category_outlined,
        showDividerBefore: true,
      ),
      if (suggestedPrefix != null)
        AppMenuItem(
          value: _MovieCollectionFeatureMenuAction.addCollectionPrefix,
          label: l10n.movieActionAddCollectionPrefix(suggestedPrefix),
          icon: Icons.library_add_outlined,
        ),
      if (isBlacklisted)
        AppMenuItem(
          value: _MovieCollectionFeatureMenuAction.unblacklist,
          label: l10n.moviePageUnblacklistAction,
          icon: Icons.undo_rounded,
          tone: AppTextTone.primary,
          showDividerBefore: true,
        )
      else if (isSubscribed != true)
        AppMenuItem(
          value: _MovieCollectionFeatureMenuAction.blacklist,
          label: l10n.movieActionBlacklistMovie,
          icon: Icons.block_rounded,
          tone: AppTextTone.error,
          showDividerBefore: true,
        ),
    ],
  );
}
