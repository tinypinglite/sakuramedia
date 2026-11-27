import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

/// 系列影片列表：在通用影片列表壳上补系列名、导入与标题上报。
class SeriesMoviesContent extends ConsumerStatefulWidget {
  const SeriesMoviesContent({
    super.key,
    required this.seriesId,
    required this.mobile,
    this.initialSeriesName,
    this.onMovieTap,
    this.bodyBuilder,
    this.enableRefresh,
    this.onRefreshFailure,
    this.hoistTitleToSubpageShell,
  });

  final int seriesId;
  final bool mobile;
  final String? initialSeriesName;
  final void Function(BuildContext context, String movieNumber)? onMovieTap;
  final MovieSummaryListBodyBuilder? bodyBuilder;
  final bool? enableRefresh;
  final void Function(BuildContext context)? onRefreshFailure;

  /// 把系列名报给外层移动子页壳返回栏；默认移动端开启、桌面留在页内信息槽。
  final bool? hoistTitleToSubpageShell;

  @override
  ConsumerState<SeriesMoviesContent> createState() =>
      _SeriesMoviesContentState();
}

class _SeriesMoviesContentState extends ConsumerState<SeriesMoviesContent> {
  late final String? _initialSeriesName;

  MovieSummaryScope get _scope =>
      MovieSummaryScope.series(seriesId: widget.seriesId);

  bool get _hoistTitle => widget.hoistTitleToSubpageShell ?? widget.mobile;
  bool get _enableRefresh => widget.enableRefresh ?? widget.mobile;
  Key get _contentKey => widget.mobile
      ? const Key('mobile-series-movies-page')
      : const Key('desktop-series-movies-page');
  Key get _totalKey => widget.mobile
      ? const Key('mobile-series-movies-total')
      : const Key('desktop-series-movies-total');

  void _openMovieDetail(BuildContext context, String movieNumber) {
    final override = widget.onMovieTap;
    if (override != null) {
      override(context, movieNumber);
      return;
    }
    (widget.mobile
            ? MobileRoutes.movieDetail(movieNumber: movieNumber)
            : DesktopRoutes.movieDetail(
                movieNumber: movieNumber,
                fallbackPath: desktopMoviesPath,
              ))
        .push(context);
  }

  @override
  void initState() {
    super.initState();
    _initialSeriesName = _normalizeSeriesName(widget.initialSeriesName);
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(
      movieSummaryProvider(_scope).select(
        (async) => async.value?.paged.items ?? const <MovieListItemDto>[],
      ),
    );
    if (_hoistTitle) {
      _reportTitleToShell(items);
    }
    return MovieSummaryListContent(
      scope: _scope,
      surfaceColor: context.appColors.surfaceElevated,
      contentKey: _contentKey,
      totalKey: _totalKey,
      sectionSpacing: widget.mobile
          ? context.appSpacing.md
          : context.appSpacing.lg,
      batchKeyPrefix: 'series-movies',
      onMovieTap: _openMovieDetail,
      bodyBuilder: widget.bodyBuilder,
      enableRefresh: _enableRefresh,
      registerPageRefresh: true,
      onRefreshFailure: widget.onRefreshFailure,
      onInitialErrorRetry: () =>
          ref.read(movieSummaryProvider(_scope).notifier).reload(),
      useMobileSelectionLayout: widget.mobile,
      headerBuilder: (context, args) => _buildHeader(context, items, args),
    );
  }

  /// 系列页没有筛选维度：左侧是系列名/总数，右侧是选择入口。
  Widget _buildHeader(
    BuildContext context,
    Iterable<MovieListItemDto> movies,
    MovieSummaryListHeaderArgs args,
  ) {
    final l10n = AppLocalizations.of(context);
    final seriesName = _displaySeriesName(movies, l10n: l10n);
    final totalLabel = l10n.moviePageSeriesTotalCount(args.total);
    if (!widget.mobile) {
      return AppGlassListHeader(
        leading: AppGlassHeaderGroup(
          children: <Widget>[
            if (!_hoistTitle)
              AppGlassHeaderText(
                key: const Key('series-movies-title'),
                label: seriesName,
              ),
            AppGlassHeaderText(key: _totalKey, label: totalLabel),
          ],
        ),
        trailing: AppGlassHeaderGroup(
          children: <Widget>[
            AppGlassHeaderButton(
              key: const Key('series-movies-enter-selection-button'),
              icon: Icons.check_circle_outline,
              label: l10n.baseSelect,
              enabled: args.onEnterSelection != null,
              onTap: args.onEnterSelection ?? () {},
            ),
          ],
        ),
        filterUpdate: args.filterUpdate,
        hasPreviousFilterItems: args.total > 0,
        onRetryFilter: args.onRetryFilter,
      );
    }
    return AppMobileListHeader(
      leading: AppMobileHeaderText(
        key: _totalKey,
        title: _hoistTitle ? null : seriesName,
        countLabel: totalLabel,
      ),
      filterUpdate: args.filterUpdate,
      hasPreviousFilterItems: args.total > 0,
      onRetryFilter: args.onRetryFilter,
    );
  }

  String _displaySeriesName(
    Iterable<MovieListItemDto> movies, {
    required AppLocalizations l10n,
  }) {
    final initialSeriesName = _initialSeriesName;
    if (initialSeriesName != null) return initialSeriesName;
    for (final movie in movies) {
      final seriesName = movie.seriesName.trim();
      if (seriesName.isNotEmpty) return seriesName;
    }
    return l10n.moviePageSeriesFallbackName(widget.seriesId);
  }

  /// 数据异步到达，用 post-frame 回调写返回栏，避免 build 期间改 notifier。
  void _reportTitleToShell(Iterable<MovieListItemDto> movies) {
    final name = _displaySeriesName(
      movies,
      l10n: AppLocalizations.of(context),
    ).trim();
    if (name.isEmpty) {
      return;
    }
    final notifier = AppMobileSubpageTitle.read(context);
    if (notifier == null || notifier.value == name) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        notifier.value = name;
      }
    });
  }
}

String? _normalizeSeriesName(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}
