import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/data/movie_manual_scrape_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_manual_scrape_field_row.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

/// 拉取指定影片的已启用元数据插件，并将匹配默认番号路由的来源排在前面。
final _manualScrapeSourcesProvider = FutureProvider.autoDispose
    .family<List<MovieManualScrapeSourceDto>, String>((ref, movieNumber) async {
      final rawSources = await ref
          .watch(moviesApiProvider)
          .getManualScrapeSources(movieNumber: movieNumber);
      return <MovieManualScrapeSourceDto>[
        ...rawSources.where((source) => source.matchesMovieNumber),
        ...rawSources.where((source) => !source.matchesMovieNumber),
      ];
    });

/// 打开影片详情手动刮削弹层（复用 `showAppAdaptiveModal` 承载桌面弹窗与移动抽屉）。
Future<void> showMovieManualScrapeModal({
  required BuildContext context,
  required MovieDetailDto movie,
  required bool mobile,
}) async {
  final dismissController = AppModalDismissController();
  try {
    await showAppAdaptiveModal<void>(
      context: context,
      variant: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      dialogKey: const Key('movie-manual-scrape-dialog'),
      drawerKey: const Key('movie-manual-scrape-drawer'),
      desktopWidth: context.appLayoutTokens.dialogWidthLg,
      desktopHeight: context.appComponentTokens.movieDetailDialogMinHeight,
      mobileHeightFactor: 0.88,
      drawerIgnoreTopSafeArea: true,
      dismissController: dismissController,
      builder: (_) => MovieManualScrapeSheet(
        movie: movie,
        dismissController: dismissController,
      ),
    );
  } finally {
    dismissController.dispose();
  }
}

class MovieManualScrapeSheet extends ConsumerStatefulWidget {
  const MovieManualScrapeSheet({
    super.key,
    required this.movie,
    this.dismissController,
  });

  final MovieDetailDto movie;
  final AppModalDismissController? dismissController;

  @override
  ConsumerState<MovieManualScrapeSheet> createState() =>
      _MovieManualScrapeSheetState();
}

class _MovieManualScrapeSheetState
    extends ConsumerState<MovieManualScrapeSheet> {
  final ScrollController _scrollController = ScrollController();
  late final TextEditingController _queryController;
  late MovieDetailDto _currentMovie;
  late final MoviesApi _moviesApi;

  String? _selectedPluginId;
  bool _isScraping = false;
  String? _scrapingSourceName;
  String? _previewError;
  MovieManualScrapePreviewDto? _preview;
  Set<MovieManualScrapeField> _selectedFields = <MovieManualScrapeField>{};
  int _previewRequestSeq = 0;

  bool _isApplying = false;

  @override
  void initState() {
    super.initState();
    _currentMovie = widget.movie;
    _queryController = TextEditingController(text: widget.movie.movieNumber);
    _moviesApi = ref.read(moviesApiProvider);
  }

  @override
  void dispose() {
    final pendingPreviewId = _preview?.previewId;
    if (pendingPreviewId != null && pendingPreviewId.isNotEmpty) {
      unawaited(_discardPreviewSilently(pendingPreviewId));
    }
    _scrollController.dispose();
    _queryController.dispose();
    super.dispose();
  }

  void _setDismissLocked(bool locked) {
    final controller = widget.dismissController;
    if (controller != null && !controller.isDisposed) {
      controller.setLocked(locked);
    }
  }

  Future<void> _discardPreviewSilently(String previewId) async {
    try {
      await _moviesApi.discardManualScrapePreview(
        movieNumber: _currentMovie.movieNumber,
        previewId: previewId,
      );
    } catch (_) {
      // 暂存预览也有后端 TTL 兜底，关闭或切换时的清理失败不打扰用户。
    }
  }

  MovieManualScrapeSourceDto? _resolveSelectedSource(
    List<MovieManualScrapeSourceDto> sources,
  ) {
    if (sources.isEmpty) return null;
    final pluginId = _selectedPluginId;
    if (pluginId != null) {
      for (final source in sources) {
        if (source.pluginId == pluginId) return source;
      }
    }
    return sources.first;
  }

  Future<void> _startScrape(List<MovieManualScrapeSourceDto> sources) async {
    final source = _resolveSelectedSource(sources);
    if (source == null || _isScraping || _isApplying) return;

    final previousPreviewId = _preview?.previewId;
    if (previousPreviewId != null && previousPreviewId.isNotEmpty) {
      unawaited(_discardPreviewSilently(previousPreviewId));
    }

    final requestSeq = ++_previewRequestSeq;
    setState(() {
      _selectedPluginId = source.pluginId;
      _isScraping = true;
      _scrapingSourceName = source.displayName;
      _previewError = null;
      _preview = null;
      _selectedFields = <MovieManualScrapeField>{};
    });

    try {
      final preview = await _moviesApi.previewManualScrape(
        movieNumber: _currentMovie.movieNumber,
        pluginId: source.pluginId,
        queryMovieNumber: _queryController.text.trim(),
      );
      if (!mounted || requestSeq != _previewRequestSeq) {
        if (preview.previewId.isNotEmpty) {
          unawaited(_discardPreviewSilently(preview.previewId));
        }
        return;
      }
      final defaultSelected = _missingFieldsIn(preview);
      setState(() {
        _isScraping = false;
        _preview = preview;
        _selectedFields = defaultSelected;
      });
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    } catch (error) {
      if (!mounted || requestSeq != _previewRequestSeq) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isScraping = false;
        _previewError = apiErrorMessage(
          error,
          fallback: l10n.movieManualScrapePreviewFailed,
          l10n: l10n,
        );
      });
    }
  }

  Set<MovieManualScrapeField> _missingFieldsIn(
    MovieManualScrapePreviewDto preview,
  ) {
    return <MovieManualScrapeField>{
      for (final field in preview.availableFields)
        if (resolveManualScrapeDiffStatus(
              field: field,
              movie: _currentMovie,
              preview: preview,
            ) ==
            MovieManualScrapeDiffStatus.missing)
          field,
    };
  }

  void _toggleField(MovieManualScrapeField field) {
    if (_isApplying) return;
    setState(() {
      if (!_selectedFields.remove(field)) {
        _selectedFields.add(field);
      }
    });
  }

  bool _isPreviewExpiredError(Object error) {
    return error is ApiException &&
        (error.statusCode == 404 ||
            error.error?.code == 'movie_manual_scrape_preview_not_found');
  }

  Future<void> _applySelectedFields() async {
    final preview = _preview;
    if (preview == null || _selectedFields.isEmpty || _isApplying) return;

    final orderedSelected = <MovieManualScrapeField>[
      for (final field in preview.availableFields)
        if (_selectedFields.contains(field)) field,
    ];
    if (orderedSelected.isEmpty) return;

    setState(() => _isApplying = true);
    _setDismissLocked(true);
    try {
      final updatedMovie = await _moviesApi.applyManualScrape(
        movieNumber: _currentMovie.movieNumber,
        previewId: preview.previewId,
        fields: orderedSelected,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ref
          .read(movieDetailProvider(_currentMovie.movieNumber).notifier)
          .applyMovie(updatedMovie, resetPreview: true);
      ref.invalidate(movieSummaryProvider);
      setState(() {
        _currentMovie = updatedMovie;
        _isApplying = false;
        _preview = null;
        _selectedFields = <MovieManualScrapeField>{};
      });
      _setDismissLocked(false);
      showToast(
        l10n.movieManualScrapeApplySuccess(orderedSelected.length),
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final expired = _isPreviewExpiredError(error);
      setState(() {
        _isApplying = false;
        if (expired) {
          _preview = null;
          _selectedFields = <MovieManualScrapeField>{};
        }
      });
      _setDismissLocked(false);
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.movieManualScrapeApplyFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: isDrawer
              ? EdgeInsets.zero
              : EdgeInsetsDirectional.only(
                  end: context.appComponentTokens.buttonHeightMd,
                ),
          child: Row(
            children: [
              Text(
                l10n.movieManualScrapeTitle,
                style: context.appText.subtitle,
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  _currentMovie.movieNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMuted,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: spacing.md),
        Expanded(child: _buildMainContent(context, l10n)),
        if (_preview != null && _preview!.availableFields.isNotEmpty) ...[
          SizedBox(height: spacing.md),
          _buildFooter(context, l10n),
        ],
      ],
    );
  }

  Widget _buildMainContent(BuildContext context, AppLocalizations l10n) {
    final sourcesAsync = ref.watch(
      _manualScrapeSourcesProvider(_currentMovie.movieNumber),
    );
    return sourcesAsync.when(
      loading: () => const Center(child: AppInlineSpinner()),
      error: (error, _) => AppErrorState(
        title: l10n.baseActionFailed,
        message: apiErrorMessage(
          error,
          fallback: l10n.movieManualScrapeSourcesLoadFailed,
          l10n: l10n,
        ),
        onRetry: () => ref.invalidate(
          _manualScrapeSourcesProvider(_currentMovie.movieNumber),
        ),
        variant: AppStatePanelVariant.section,
      ),
      data: (sources) {
        if (sources.isEmpty) {
          return Center(
            child: AppEmptyState.section(
              icon: Icons.extension_off_outlined,
              message: l10n.movieManualScrapeSourcesEmpty,
            ),
          );
        }
        final spacing = context.appSpacing;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildControls(context, l10n, sources),
            SizedBox(height: spacing.md),
            Expanded(child: _buildResultArea(context, l10n, sources)),
          ],
        );
      },
    );
  }

  Widget _buildControls(
    BuildContext context,
    AppLocalizations l10n,
    List<MovieManualScrapeSourceDto> sources,
  ) {
    final spacing = context.appSpacing;
    final busy = _isScraping || _isApplying;
    final selectedSource = _resolveSelectedSource(sources);
    final selectedPluginId = selectedSource?.pluginId;
    final isCurrentSourcePreviewed =
        _preview != null && _preview!.sourcePluginId == selectedPluginId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                controller: _queryController,
                label: l10n.movieManualScrapeQueryLabel,
                hintText: l10n.movieManualScrapeQueryHint,
                enabled: !busy,
                textInputAction: TextInputAction.search,
                onFieldSubmitted: (_) => _startScrape(sources),
              ),
            ),
            SizedBox(width: spacing.sm),
            AppButton(
              key: const Key('manual-scrape-start-button'),
              label: isCurrentSourcePreviewed
                  ? l10n.movieManualScrapeRescrapeAction
                  : l10n.movieManualScrapeStartAction,
              icon: const Icon(Icons.search_rounded),
              variant: AppButtonVariant.primary,
              isLoading: _isScraping,
              onPressed: selectedSource == null || busy
                  ? null
                  : () => _startScrape(sources),
            ),
          ],
        ),
        SizedBox(height: spacing.md),
        AppFilterChoiceSection<String>(
          title: l10n.movieManualScrapeSourceSectionTitle,
          enabled: !busy,
          selected: selectedPluginId,
          items: <AppSegmentedItem<String>>[
            for (final source in sources)
              AppSegmentedItem<String>(
                key: Key('manual-scrape-source-${source.pluginId}'),
                value: source.pluginId,
                label: source.matchesMovieNumber
                    ? '${source.displayName} · ${l10n.movieManualScrapeSourceMatchedHint}'
                    : source.displayName,
              ),
          ],
          onChanged: (pluginId) {
            if (selectedPluginId == pluginId) return;
            setState(() => _selectedPluginId = pluginId);
          },
        ),
      ],
    );
  }

  Widget _buildResultArea(
    BuildContext context,
    AppLocalizations l10n,
    List<MovieManualScrapeSourceDto> sources,
  ) {
    final spacing = context.appSpacing;
    if (_isScraping) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppInlineSpinner(),
            SizedBox(height: spacing.sm),
            Text(
              l10n.movieManualScrapeLoading(_scrapingSourceName ?? ''),
              style: context.appText.captionMuted,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (_previewError != null) {
      return Align(
        alignment: Alignment.topCenter,
        child: AppInlineErrorBanner(
          message: _previewError!,
          tone: AppInlineErrorTone.error,
          onRetry: () => _startScrape(sources),
        ),
      );
    }

    final preview = _preview;
    if (preview == null) {
      return Center(
        child: AppEmptyState.section(
          icon: Icons.manage_search_rounded,
          message: l10n.movieManualScrapeIdleHint,
        ),
      );
    }

    if (preview.availableFields.isEmpty) {
      return Center(
        child: AppEmptyState.section(
          icon: Icons.inbox_outlined,
          message: l10n.movieManualScrapePreviewEmptyFields(
            preview.sourceDisplayName,
          ),
        ),
      );
    }

    final missingFields = _missingFieldsIn(preview);
    final unavailableFields = <MovieManualScrapeField>[
      for (final field in MovieManualScrapeField.values)
        if (!preview.availableFields.contains(field)) field,
    ];
    final warningLines = <String>[
      if (preview.coverImageWarning != null)
        l10n.movieManualScrapeCoverWarning(preview.coverImageWarning!),
      if (preview.failedPlotImageCount > 0)
        l10n.movieManualScrapePlotFailedWarning(preview.failedPlotImageCount),
    ];

    final sectionHeader = Wrap(
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(
          l10n.movieManualScrapePreviewSummary(
            preview.sourceDisplayName,
            _selectedFields.length,
            preview.availableFields.length,
          ),
          style: context.appText.captionStrong,
        ),
        Wrap(
          spacing: spacing.xs,
          runSpacing: spacing.xs,
          children: [
            if (missingFields.isNotEmpty)
              AppTextButton(
                label: l10n.movieManualScrapeSelectMissing,
                size: AppTextButtonSize.xSmall,
                onPressed: _isApplying
                    ? null
                    : () => setState(
                        () => _selectedFields = Set.of(missingFields),
                      ),
              ),
            AppTextButton(
              label: l10n.movieManualScrapeSelectAll,
              size: AppTextButtonSize.xSmall,
              onPressed: _isApplying
                  ? null
                  : () => setState(
                      () => _selectedFields = Set.of(preview.availableFields),
                    ),
            ),
            AppTextButton(
              label: l10n.movieManualScrapeClearSelection,
              size: AppTextButtonSize.xSmall,
              onPressed: _isApplying || _selectedFields.isEmpty
                  ? null
                  : () => setState(() => _selectedFields.clear()),
            ),
          ],
        ),
      ],
    );

    return AppBottomDrawerScrollRegion(
      controller: _scrollController,
      enabled: AppAdaptiveModalShellScope.maybeIsDrawer(context),
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (warningLines.isNotEmpty) ...[
              AppNoticeCard(
                leadingIcon: Icons.info_outline_rounded,
                description: warningLines.join('\n'),
              ),
              SizedBox(height: spacing.sm),
            ],
            AppPickerIosSection(
              header: sectionHeader,
              children: <Widget>[
                for (final field in preview.availableFields)
                  MovieManualScrapeFieldRow(
                    field: field,
                    movie: _currentMovie,
                    preview: preview,
                    selected: _selectedFields.contains(field),
                    enabled: !_isApplying,
                    onToggle: () => _toggleField(field),
                  ),
              ],
            ),
            if (unavailableFields.isNotEmpty) ...[
              SizedBox(height: spacing.sm),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing.md),
                child: Text(
                  l10n.movieManualScrapeUnavailableFields(
                    unavailableFields
                        .map((field) => manualScrapeFieldLabel(field, l10n))
                        .join(' · '),
                  ),
                  style: context.appText.captionMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, AppLocalizations l10n) {
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final count = _selectedFields.length;
    return AppModalActionRow(
      showCancel: false,
      equalWidth: isDrawer,
      submitLabel: count > 0
          ? l10n.movieManualScrapeApplyCountButton(count)
          : l10n.movieManualScrapeApplyButton,
      isSubmitting: _isApplying,
      submitDisabled: count == 0 || _isApplying,
      onSubmit: _applySelectedFields,
    );
  }
}
