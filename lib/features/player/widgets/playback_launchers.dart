import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/playback_resume_policy.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/dto/detail/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_merge_playback_models.dart';
import 'package:sakuramedia/features/player/data/external_player_channel.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/providers/external_player_preference_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';

const ExternalPlayerChannel _externalPlayerChannel = ExternalPlayerChannel();

enum MoviePlaybackTarget { auto, inApp, external }

/// 当前配置是否可选择外部播放器。
bool isExternalPlayerAvailable(ExternalPlayerSelection selection) {
  return selection.hasExternalPlayer && _externalPlayerChannel.isSupported;
}

/// 等待偏好加载完成；树上没有 [ProviderScope] 的局部上下文（部分 widget 测试）
/// 或读盘失败时返回 null（降级为应用内播放）。
Future<ExternalPlayerSelection?> readExternalPlayerSelection(
  BuildContext context,
) async {
  try {
    return await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(externalPlayerPreferenceProvider.future);
  } on Object {
    return null;
  }
}

/// 用当前会话的 server baseUrl 将相对/绝对媒体路径补成可播放的绝对地址。
String? resolveAbsoluteMediaUrl(BuildContext context, String rawUrl) {
  final baseUrl = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(sessionStoreProvider).baseUrl;
  return resolveMediaUrl(rawUrl: rawUrl, baseUrl: baseUrl);
}

/// 在用户已配置外部播放器时，解析地址并直接拉起它。
///
/// 返回 `false` 表示应继续原有的应用内播放流程：未配置、地址不可用或
/// 外部播放器无法拉起都会落在该分支。
Future<bool> tryLaunchConfiguredExternalPlayer(
  BuildContext context, {
  required Future<String?> Function() resolveUrl,
  required String title,
  int? positionMs,
}) async {
  if (!_externalPlayerChannel.isSupported) {
    return false;
  }
  final selection = await readExternalPlayerSelection(context);
  if (selection == null || !selection.hasExternalPlayer) {
    return false;
  }

  final String? url;
  try {
    url = await resolveUrl();
  } on Object {
    // 地址解析失败时交给既有内置播放流程展示错误状态。
    return false;
  }
  if (!context.mounted) {
    return true;
  }
  if (url == null || url.isEmpty) {
    return false;
  }

  final launched = await _externalPlayerChannel.launch(
    playerId: selection.playerId!,
    url: url,
    playbackMode: selection.playbackMode,
    title: title,
    positionMs: positionMs,
  );
  if (!context.mounted || launched) {
    return true;
  }
  showToast(
    AppLocalizations.of(context).externalPlayerUnavailable,
    tone: AppToastTone.error,
  );
  return false;
}

/// 统一的影片播放入口：根据用户是否设置了默认外部播放器，决定跳应用内播放页
/// 还是直接拉起外部播放器；[externalPlayer] 可让详情页一次性指定其他播放器。
///
/// 详情接口返回的 [MovieMediaItemDto.playUrl] 已经是后端签名播放地址。前端只
/// 负责补全 URL，外部播放器通道按用户偏好选择传输方式。
Future<void> launchMoviePlayback(
  BuildContext context, {
  required String movieNumber,
  int? mediaId,
  int? positionSeconds,
  MovieDetailDto? movie,
  String? inAppFallbackPath,
  MoviePlaybackTarget target = MoviePlaybackTarget.auto,
  ExternalPlayerApp? externalPlayer,
}) async {
  void openInApp() => _pushInAppPlayer(
    context,
    movieNumber: movieNumber,
    mediaId: mediaId,
    positionSeconds: positionSeconds,
    fallbackPath: inAppFallbackPath,
  );

  if (target == MoviePlaybackTarget.inApp) {
    openInApp();
    return;
  }

  final selection = externalPlayer == null
      ? await readExternalPlayerSelection(context)
      : null;
  if (!context.mounted) {
    return;
  }

  final playerId = externalPlayer?.id ?? selection?.playerId;
  final canUseExternal =
      _externalPlayerChannel.isSupported &&
      playerId != null &&
      playerId.isNotEmpty;
  if (!canUseExternal) {
    if (target == MoviePlaybackTarget.external) {
      showToast(
        AppLocalizations.of(context).movieActionExternalPlayerUnavailableInApp,
        tone: AppToastTone.error,
      );
    }
    openInApp();
    return;
  }

  // 外部播放器需要完整直链与标题，按需补齐影片详情。
  var detail = movie;
  if (detail == null) {
    try {
      detail = await ProviderScope.containerOf(
        context,
        listen: false,
      ).read(moviesApiProvider).getMovieDetail(movieNumber: movieNumber);
    } catch (_) {
      detail = null;
    }
    if (!context.mounted) {
      return;
    }
  }

  final media = _resolvePlayableMedia(detail, mediaId);
  final resolvedUrl = media == null
      ? null
      : resolveAbsoluteMediaUrl(context, media.playUrl);
  // 拿不到后端签名播放地址时回落到应用内播放页。
  if (detail == null ||
      media == null ||
      resolvedUrl == null ||
      resolvedUrl.isEmpty) {
    openInApp();
    return;
  }

  final resumeSeconds =
      positionSeconds ??
      (media.progress == null
          ? null
          : resolvePlaybackResumePosition(
              storedPositionSeconds: media.progress!.lastPositionSeconds,
              durationSeconds: media.durationSeconds,
            )?.inSeconds);
  final title = detail.preferredTitle.isNotEmpty
      ? detail.preferredTitle
      : movieNumber;

  final launched = await _externalPlayerChannel.launch(
    playerId: playerId,
    url: resolvedUrl,
    playbackMode: selection?.playbackMode ?? ExternalPlaybackMode.followBackend,
    title: title,
    positionMs: resumeSeconds != null && resumeSeconds > 0
        ? resumeSeconds * 1000
        : null,
  );
  if (!context.mounted) {
    return;
  }
  if (!launched) {
    // 外部播放器不可用（可能已卸载），提示并回落到应用内播放。
    showToast(
      AppLocalizations.of(context).movieActionExternalPlayerUnavailableInApp,
      tone: AppToastTone.error,
    );
    openInApp();
  }
}

/// 外部播放器先向后端申请用户选定分段的虚拟 MP4；应用内则直接交接有序媒体。
Future<MovieMergePlaybackSubmission> prepareMovieMergedPlayback(
  BuildContext context, {
  required String movieNumber,
  required MovieDetailDto movie,
  required MovieMergePlaybackSelection selection,
  required ExternalPlayerSelection? externalSelection,
}) async {
  if (externalSelection == null ||
      !isExternalPlayerAvailable(externalSelection)) {
    return MovieMergePlaybackSubmission.inApp(selection: selection);
  }

  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = AppLocalizations.of(context);
  final mergedPlayback = await container
      .read(moviesApiProvider)
      .getMergedPlayback(
        movieNumber: movieNumber,
        libraryId: selection.libraryId,
        mediaIds: selection.mediaIds,
      );
  final resolvedUrl = resolveMediaUrl(
    rawUrl: mergedPlayback.playUrl,
    baseUrl: container.read(sessionStoreProvider).baseUrl,
  );
  if (resolvedUrl == null || resolvedUrl.isEmpty) {
    throw MovieMergePlaybackSubmitException(
      l10n.movieActionMergedPlaybackUrlUnavailable,
    );
  }
  if (!listEquals(
    mergedPlaybackMediaIdsFromUrl(resolvedUrl),
    selection.mediaIds,
  )) {
    throw MovieMergePlaybackSubmitException(
      l10n.movieActionMergedPlaybackSelectionMismatch,
    );
  }
  final title = movie.preferredTitle.trim();
  return MovieMergePlaybackSubmission.external(
    selection: selection,
    externalUrl: resolvedUrl,
    playerId: externalSelection.playerId!,
    title: title.isEmpty ? movieNumber : title,
  );
}

Future<void> launchPreparedMovieMergedPlayback(
  BuildContext context,
  MovieMergePlaybackSubmission submission, {
  required String movieNumber,
}) async {
  if (!submission.usesExternalPlayer) {
    _pushInAppPlayer(
      context,
      movieNumber: movieNumber,
      mergedLibraryId: submission.selection.libraryId,
      mergedMediaIds: submission.selection.mediaIds,
    );
    return;
  }
  final launched = await _externalPlayerChannel.launch(
    playerId: submission.playerId!,
    url: submission.externalUrl!,
    title: submission.title,
  );
  if (context.mounted && !launched) {
    showToast(
      AppLocalizations.of(context).movieActionExternalPlayerUnavailable,
      tone: AppToastTone.error,
    );
  }
}

@visibleForTesting
List<int>? mergedPlaybackMediaIdsFromUrl(String url) {
  final values = Uri.tryParse(url)?.queryParametersAll['media_ids'];
  final raw = values == null || values.isEmpty ? null : values.first;
  if (raw == null || raw.trim().isEmpty) {
    return null;
  }
  final ids = <int>[];
  for (final part in raw.split(',')) {
    final value = int.tryParse(part.trim());
    if (value == null || value <= 0) {
      return null;
    }
    ids.add(value);
  }
  return ids.length < 2 ? null : ids;
}

/// 尝试把单个 PornBox 视频交给已配置的外部播放器。
Future<bool> tryLaunchExternalVideoPlayback(
  BuildContext context, {
  required int videoId,
  required String title,
}) {
  return tryLaunchConfiguredExternalPlayer(
    context,
    title: title.trim().isEmpty
        ? AppLocalizations.of(context).videoFallbackTitle
        : title,
    resolveUrl: () async =>
        (await resolveVideoPlaybackMedia(context, videoId: videoId))?.url,
  );
}

/// 取得单个 PornBox 视频首个可播放媒体的绝对地址、来源与请求头。
///
/// 外部播放器和桌面快播弹窗复用同一解析规则，避免两种播放方式选中不同媒体；
/// 115 官方直链与 User-Agent 绑定，快播弹窗必须把 URL 和请求头一起交给播放器。
Future<({String url, Map<String, String>? httpHeaders, String? providerKey})?>
resolveVideoPlaybackMedia(BuildContext context, {required int videoId}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final detail = await container
      .read(videosApiProvider)
      .getVideoDetail(videoId: videoId);
  final baseUrl = container.read(sessionStoreProvider).baseUrl;
  for (final media in detail.mediaItems) {
    if (!media.hasPlayableUrl) {
      continue;
    }
    final resolved = resolveMediaUrl(rawUrl: media.playUrl, baseUrl: baseUrl);
    if (resolved != null && resolved.isNotEmpty) {
      return (
        url: resolved,
        httpHeaders: playbackHttpHeadersForProvider(media.providerKey),
        providerKey: media.providerKey,
      );
    }
  }
  return null;
}

void _pushInAppPlayer(
  BuildContext context, {
  required String movieNumber,
  int? mediaId,
  int? mergedLibraryId,
  List<int>? mergedMediaIds,
  int? positionSeconds,
  String? fallbackPath,
}) {
  if (isMobileAppPlatform()) {
    MobileRoutes.moviePlayer(
      movieNumber: movieNumber,
      mediaId: mediaId,
      mergedLibraryId: mergedLibraryId,
      mergedMediaIds: mergedMediaIds,
      positionSeconds: positionSeconds,
    ).push(context);
  } else {
    DesktopRoutes.moviePlayer(
      movieNumber: movieNumber,
      fallbackPath:
          fallbackPath ??
          DesktopRoutes.movieDetail(movieNumber: movieNumber).location,
      mediaId: mediaId,
      mergedLibraryId: mergedLibraryId,
      mergedMediaIds: mergedMediaIds,
      positionSeconds: positionSeconds,
    ).push(context);
  }
}

MovieMediaItemDto? _resolvePlayableMedia(MovieDetailDto? movie, int? mediaId) {
  if (movie == null) {
    return null;
  }
  if (mediaId != null) {
    for (final item in movie.mediaItems) {
      if (item.mediaId == mediaId && item.hasPlayableUrl) {
        return item;
      }
    }
  }
  for (final item in movie.mediaItems) {
    if (item.hasPlayableUrl) {
      return item;
    }
  }
  return null;
}
