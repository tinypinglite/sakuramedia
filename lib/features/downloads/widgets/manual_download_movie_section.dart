import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/movies/data/api/movies_api.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/movie_search_stream_update.dart';
import 'package:sakuramedia/features/movies/data/movie_number_matcher.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

enum ManualDownloadMovieSource { local, online, currentMovie }

@immutable
class ManualDownloadMovieSummary {
  const ManualDownloadMovieSummary({
    required this.movieNumber,
    required this.title,
    this.coverUrl,
  });

  final String movieNumber;
  final String title;
  final String? coverUrl;

  factory ManualDownloadMovieSummary.fromListItem(MovieListItemDto movie) {
    final thinCover = movie.thinCoverImage?.origin.trim() ?? '';
    final wideCover = movie.coverImage?.origin.trim() ?? '';
    return ManualDownloadMovieSummary(
      movieNumber: movie.movieNumber,
      title: movie.title,
      coverUrl: thinCover.isNotEmpty
          ? thinCover
          : (wideCover.isNotEmpty ? wideCover : null),
    );
  }
}

sealed class ManualDownloadMovieResolution {
  const ManualDownloadMovieResolution({required this.rawInput});

  final String rawInput;
}

final class ManualDownloadMovieIdle extends ManualDownloadMovieResolution {
  const ManualDownloadMovieIdle({super.rawInput = ''});
}

final class ManualDownloadMovieResolving extends ManualDownloadMovieResolution {
  const ManualDownloadMovieResolving({
    required super.rawInput,
    required this.message,
  });

  final String message;
}

final class ManualDownloadMovieResolved extends ManualDownloadMovieResolution {
  const ManualDownloadMovieResolved({
    required super.rawInput,
    required this.movie,
    required this.source,
  });

  final ManualDownloadMovieSummary movie;
  final ManualDownloadMovieSource source;
}

final class ManualDownloadMovieFailed extends ManualDownloadMovieResolution {
  const ManualDownloadMovieFailed({
    required super.rawInput,
    required this.message,
  });

  final String message;
}

/// 手动下载弹窗内的番号解析控制器：解析番号 → 本地库精确匹配 → 在线 SSE 查询。
class ManualDownloadMovieResolver extends ChangeNotifier {
  ManualDownloadMovieResolver({
    ManualDownloadMovieResolution initial = const ManualDownloadMovieIdle(),
  }) : _resolution = initial;

  ManualDownloadMovieResolution _resolution;
  int _version = 0;
  bool _disposed = false;
  StreamSubscription<MovieSearchStreamUpdate>? _activeSearch;

  ManualDownloadMovieResolution get resolution => _resolution;
  bool get isResolving => _resolution is ManualDownloadMovieResolving;
  bool get isResolved => _resolution is ManualDownloadMovieResolved;

  String? get resolvedMovieNumber => switch (_resolution) {
    ManualDownloadMovieResolved(:final movie) => movie.movieNumber,
    _ => null,
  };

  void onInputChanged(String rawValue) {
    final text = rawValue.trim();
    if (text == _resolution.rawInput) return;
    _invalidate();
    _setResolution(ManualDownloadMovieIdle(rawInput: text));
  }

  void reset() {
    _invalidate();
    _setResolution(const ManualDownloadMovieIdle());
  }

  String? validate(String? value, AppLocalizations l10n) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return l10n.downloadMovieNumberRequired;
    return switch (_resolution) {
      ManualDownloadMovieResolving() => l10n.downloadMovieNumberResolving,
      ManualDownloadMovieResolved(:final rawInput) when rawInput == text =>
        null,
      _ => l10n.downloadMovieNumberQueryFirst,
    };
  }

  Future<void> resolve({
    required String rawInput,
    required MoviesApi moviesApi,
    required AppLocalizations l10n,
  }) async {
    final raw = rawInput.trim();
    if (raw.isEmpty || isResolving) return;
    final version = _invalidate();
    _setResolution(
      ManualDownloadMovieResolving(
        rawInput: raw,
        message: l10n.downloadMovieNumberParsing,
      ),
    );
    try {
      final parsed = await moviesApi.parseMovieNumber(query: raw);
      if (!_isCurrent(version)) return;
      final number = parsed.movieNumber?.trim() ?? '';
      if (!parsed.parsed || number.isEmpty) {
        _setResolution(
          ManualDownloadMovieFailed(
            rawInput: raw,
            message: l10n.downloadMovieNumberUnrecognized,
          ),
        );
        return;
      }
      _setResolution(
        ManualDownloadMovieResolving(
          rawInput: raw,
          message: l10n.downloadMovieNumberParsed(number),
        ),
      );
      final page = await moviesApi.getMovies(query: number, pageSize: 50);
      if (!_isCurrent(version)) return;
      final local = _findExactLocalMovie(page.items, number);
      if (local != null) {
        _setResolution(
          ManualDownloadMovieResolved(
            rawInput: raw,
            movie: ManualDownloadMovieSummary.fromListItem(local),
            source: ManualDownloadMovieSource.local,
          ),
        );
        return;
      }
      _startOnlineSearch(
        version: version,
        raw: raw,
        parsed: number,
        moviesApi: moviesApi,
        l10n: l10n,
      );
    } catch (error) {
      if (!_isCurrent(version)) return;
      _setResolution(
        ManualDownloadMovieFailed(
          rawInput: raw,
          message: apiErrorMessage(
            error,
            fallback: l10n.downloadMovieNumberQueryFailed,
            l10n: l10n,
          ),
        ),
      );
    }
  }

  void _startOnlineSearch({
    required int version,
    required String raw,
    required String parsed,
    required MoviesApi moviesApi,
    required AppLocalizations l10n,
  }) {
    _setResolution(
      ManualDownloadMovieResolving(
        rawInput: raw,
        message: l10n.downloadMovieNumberLocalNotFound,
      ),
    );
    var settled = false;
    late final StreamSubscription<MovieSearchStreamUpdate> subscription;
    subscription = moviesApi
        .searchOnlineMoviesStream(movieNumber: parsed)
        .listen(
          (update) {
            if (!_isCurrent(version) || settled) return;
            if (!update.isComplete) {
              _setResolution(
                ManualDownloadMovieResolving(
                  rawInput: raw,
                  message: update.message.isEmpty
                      ? l10n.downloadMovieNumberOnlineSearching
                      : update.message,
                ),
              );
              return;
            }
            settled = true;
            final movie = update.results
                .where((item) => item.movieNumber.trim().isNotEmpty)
                .firstOrNull;
            if (update.success == true && movie != null) {
              _setResolution(
                ManualDownloadMovieResolved(
                  rawInput: raw,
                  movie: ManualDownloadMovieSummary.fromListItem(movie),
                  source: ManualDownloadMovieSource.online,
                ),
              );
            } else {
              final notFound =
                  update.reason == 'movie_not_found' ||
                  update.reason == 'movie_number_not_found';
              _setResolution(
                ManualDownloadMovieFailed(
                  rawInput: raw,
                  message: notFound
                      ? l10n.downloadMovieNumberNotFound(parsed)
                      : l10n.downloadMovieNumberOnlineSearchFailed,
                ),
              );
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!_isCurrent(version) || settled) return;
            settled = true;
            _setResolution(
              ManualDownloadMovieFailed(
                rawInput: raw,
                message: apiErrorMessage(
                  error,
                  fallback: l10n.downloadMovieNumberOnlineSearchFailed,
                  l10n: l10n,
                ),
              ),
            );
          },
          onDone: () {
            if (_isCurrent(version) && !settled) {
              _setResolution(
                ManualDownloadMovieFailed(
                  rawInput: raw,
                  message: l10n.downloadMovieNumberOnlineNoResult,
                ),
              );
            }
            if (identical(_activeSearch, subscription)) {
              _activeSearch = null;
            }
          },
          cancelOnError: false,
        );
    _activeSearch = subscription;
  }

  MovieListItemDto? _findExactLocalMovie(
    List<MovieListItemDto> items,
    String query,
  ) {
    final matches = items
        .where(
          (movie) => isExactMovieNumberMatch(
            storedMovieNumber: movie.movieNumber,
            query: query,
          ),
        )
        .toList(growable: false);
    if (matches.isEmpty) return null;
    final queryUpper = query.trim().toUpperCase();
    for (final movie in matches) {
      if (movie.movieNumber.trim().toUpperCase() == queryUpper) return movie;
    }
    return matches.first;
  }

  int _invalidate() {
    final version = ++_version;
    final active = _activeSearch;
    _activeSearch = null;
    if (active != null) unawaited(active.cancel());
    return version;
  }

  bool _isCurrent(int version) => !_disposed && version == _version;

  void _setResolution(ManualDownloadMovieResolution next) {
    if (_disposed) return;
    _resolution = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _invalidate();
    super.dispose();
  }
}

/// 手动下载弹窗内的影片解析状态视图（加载/失败/命中卡片）。
class ManualDownloadMovieResolutionView extends StatelessWidget {
  const ManualDownloadMovieResolutionView({
    super.key,
    required this.resolution,
  });

  final ManualDownloadMovieResolution resolution;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return switch (resolution) {
      ManualDownloadMovieIdle() => const SizedBox.shrink(),
      ManualDownloadMovieResolving(:final message) => Padding(
        padding: EdgeInsets.only(top: spacing.sm),
        child: Row(
          key: const Key('manual-download-movie-resolution-loading'),
          children: [
            const AppInlineSpinner(),
            SizedBox(width: spacing.sm),
            Expanded(child: Text(message, style: context.appText.captionMuted)),
          ],
        ),
      ),
      ManualDownloadMovieFailed(:final message) => Padding(
        padding: EdgeInsets.only(top: spacing.sm),
        child: AppInlineErrorBanner(
          key: const Key('manual-download-movie-resolution-error'),
          message: message,
          tone: AppInlineErrorTone.error,
        ),
      ),
      ManualDownloadMovieResolved(:final movie, :final source) => Padding(
        padding: EdgeInsets.only(top: spacing.sm),
        child: _ResolvedMovieCard(movie: movie, source: source),
      ),
    };
  }
}

class _ResolvedMovieCard extends StatelessWidget {
  const _ResolvedMovieCard({required this.movie, required this.source});

  final ManualDownloadMovieSummary movie;
  final ManualDownloadMovieSource source;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final coverUrl = movie.coverUrl ?? '';
    return Container(
      key: const Key('manual-download-movie-resolution-card'),
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: context.appRadius.mdBorder,
        border: Border.all(color: context.appColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: context.appRadius.xsBorder,
            child: SizedBox(
              width: 48,
              height: 64,
              child: coverUrl.isEmpty
                  ? Container(
                      color: context.appColors.surfaceMuted,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.movie_creation_outlined,
                        size: context.appComponentTokens.iconSizeMd,
                        color: context.appTextPalette.muted,
                      ),
                    )
                  : MaskedImage(url: coverUrl, fit: BoxFit.cover),
            ),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        movie.movieNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.appText.bodyBold,
                      ),
                    ),
                    SizedBox(width: spacing.xs),
                    AppBadge(
                      key: const Key('manual-download-movie-resolution-source'),
                      label: switch (source) {
                        ManualDownloadMovieSource.local =>
                          l10n.downloadMovieSourceLocal,
                        ManualDownloadMovieSource.online =>
                          l10n.downloadMovieSourceOnline,
                        ManualDownloadMovieSource.currentMovie =>
                          l10n.downloadMovieSourceCurrent,
                      },
                      tone: source == ManualDownloadMovieSource.local
                          ? AppBadgeTone.neutral
                          : AppBadgeTone.info,
                      size: AppBadgeSize.compact,
                    ),
                  ],
                ),
                SizedBox(height: spacing.xs),
                Text(
                  movie.title.trim().isEmpty
                      ? l10n.downloadUnknownTitle
                      : movie.title.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
