import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/media/subtitle_text_decoder.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_selectable_text_scroll_configuration.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

class MovieSubtitleSection extends ConsumerWidget {
  const MovieSubtitleSection({
    super.key,
    required this.movieNumber,
    this.isPlaceholder = false,
  });

  final String movieNumber;
  final bool isPlaceholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (isPlaceholder) {
      final items = movieSubtitlePlaceholders();
      return MovieDetailSection(
        title: l10n.moviePageSectionSubtitlesCount(items.length),
        child: _buildPills(context, ref, items, interactive: false),
      );
    }

    final subtitlesState = ref.watch(movieSubtitlesProvider(movieNumber));
    final items =
        subtitlesState.asData?.value.items ?? const <MovieSubtitleItemDto>[];
    final isLoading = subtitlesState.isLoading;
    final hasError = subtitlesState.hasError;

    if (!isLoading && !hasError && items.isEmpty) {
      return const SizedBox.shrink();
    }

    final Widget content;
    if (isLoading && items.isEmpty) {
      content = AppSkeletonizer(
        enabled: true,
        child: _buildPills(
          context,
          ref,
          movieSubtitlePlaceholders(),
          interactive: false,
        ),
      );
    } else if (hasError) {
      content = AppErrorState(
        icon: Icons.subtitles_outlined,
        title: l10n.movieWidgetSubtitleListLoadFailed,
        message: l10n.errorRetryLater,
        onRetry: () => ref.invalidate(movieSubtitlesProvider(movieNumber)),
        variant: AppStatePanelVariant.section,
      );
    } else {
      content = _buildPills(context, ref, items, interactive: true);
    }

    return MovieDetailSection(
      title: items.isEmpty
          ? l10n.moviePageSectionSubtitles
          : l10n.moviePageSectionSubtitlesCount(items.length),
      child: content,
    );
  }

  Widget _buildPills(
    BuildContext context,
    WidgetRef ref,
    List<MovieSubtitleItemDto> pills, {
    required bool interactive,
  }) {
    final l10n = AppLocalizations.of(context);
    return MovieDetailPillWrap(
      emptyMessage: l10n.movieWidgetNoSubtitles,
      items: [
        for (final item in pills)
          MovieDetailPillItem(
            label: item.displayName(l10n),
            onTap: interactive
                ? () => showMovieSubtitleViewer(context, item: item)
                : null,
            trailing: interactive
                ? _buildTrailing(context, ref, item, l10n)
                : null,
          ),
      ],
    );
  }

  Widget? _buildTrailing(
    BuildContext context,
    WidgetRef ref,
    MovieSubtitleItemDto item,
    AppLocalizations l10n,
  ) {
    final tokens = context.appComponentTokens;
    final padding = EdgeInsets.only(
      left: context.appSpacing.xs,
      right: tokens.movieDetailPillHorizontalPadding,
      top: tokens.movieDetailPillVerticalPadding,
      bottom: tokens.movieDetailPillVerticalPadding,
    );
    if (item.isDeletable) {
      return Tooltip(
        message: l10n.movieWidgetDeleteSubtitle,
        child: AppInteractiveSurface(
          semanticLabel: l10n.movieWidgetDeleteSubtitle,
          onTap: () => _confirmDeleteSubtitle(context, ref, item),
          child: Padding(
            padding: padding,
            child: Icon(
              Icons.close_rounded,
              size: tokens.iconSizeXs,
              color: context.appTextPalette.secondary,
            ),
          ),
        ),
      );
    }
    if (item.isExternalScan) {
      return Tooltip(
        message: l10n.movieWidgetExternalScanSubtitleBadge,
        child: Padding(
          padding: padding,
          child: Icon(
            Icons.folder_outlined,
            size: tokens.iconSizeXs,
            color: context.appTextPalette.muted,
          ),
        ),
      );
    }
    return null;
  }

  Future<void> _confirmDeleteSubtitle(
    BuildContext context,
    WidgetRef ref,
    MovieSubtitleItemDto item,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.movieWidgetDeleteSubtitleConfirmTitle,
      message: l10n.movieWidgetDeleteSubtitleConfirmMessage(
        item.displayName(l10n),
      ),
      confirmLabel: l10n.commonDelete,
      danger: true,
      failureFallback: l10n.movieWidgetDeleteSubtitleFailed,
      onConfirm: () => ref
          .read(moviesApiProvider)
          .deleteMovieSubtitle(
            movieNumber: movieNumber,
            subtitleId: item.subtitleId,
          ),
    );
    if (!context.mounted || !confirmed) return;
    ref.invalidate(movieSubtitlesProvider(movieNumber));
    ref.invalidate(movieSummaryProvider);
    showToast(l10n.movieWidgetDeleteSubtitleSuccess);
  }
}

Future<void> showMovieSubtitleViewer(
  BuildContext context, {
  required MovieSubtitleItemDto item,
}) async {
  await showAppAdaptiveModal<void>(
    context: context,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    desktopHeight: MediaQuery.sizeOf(context).height * 0.72,
    mobileHeightFactor: 0.9,
    builder: (_) => _MovieSubtitleViewerContent(item: item),
  );
}

class _MovieSubtitleViewerContent extends ConsumerStatefulWidget {
  const _MovieSubtitleViewerContent({required this.item});

  final MovieSubtitleItemDto item;

  @override
  ConsumerState<_MovieSubtitleViewerContent> createState() =>
      _MovieSubtitleViewerContentState();
}

class _MovieSubtitleViewerContentState
    extends ConsumerState<_MovieSubtitleViewerContent> {
  String? _text;
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.item.displayName(AppLocalizations.of(context)),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.appText.subtitle,
        ),
        SizedBox(height: spacing.lg),
        Expanded(child: _buildBody(context)),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: AppInlineSpinner());
    }

    final errorMessage = _errorMessage;
    if (errorMessage != null) {
      return AppErrorState(
        icon: Icons.error_outline_rounded,
        title: AppLocalizations.of(
          context,
        ).movieWidgetSubtitleContentLoadFailed,
        message: errorMessage,
        onRetry: _retry,
        variant: AppStatePanelVariant.section,
      );
    }

    final text = _text ?? '';
    return AppSelectableTextScrollConfiguration(
      child: Scrollbar(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(right: context.appSpacing.sm),
          child: SelectableText(
            text.isEmpty
                ? AppLocalizations.of(context).movieWidgetSubtitleContentEmpty
                : text,
            style: context.appText.caption.copyWith(
              color: context.appTextPalette.primary,
              fontFamilyFallback: kAppMonospaceFontFallback,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _load() async {
    try {
      final baseUrl = ref.read(sessionStoreProvider).baseUrl;
      final resolvedUrl = resolveMediaUrl(
        rawUrl: widget.item.url,
        baseUrl: baseUrl,
      );
      if (resolvedUrl == null || resolvedUrl.isEmpty) {
        throw StateError('字幕地址无效');
      }

      final bytes = await ref.read(apiClientProvider).getBytes(resolvedUrl);
      final text = decodeSubtitleBytes(bytes, allowEmpty: true);
      if (!mounted) {
        return;
      }
      setState(() {
        _text = text;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = ref.read(appLocalizationsProvider).errorRetryLater;
        _isLoading = false;
      });
    }
  }

  void _retry() {
    if (_isLoading) {
      return;
    }
    setState(() {
      _text = null;
      _errorMessage = null;
      _isLoading = true;
    });
    _load();
  }
}
