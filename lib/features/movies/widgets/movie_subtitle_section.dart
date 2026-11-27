import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/media/media_url_resolver.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/features/movies/widgets/movie_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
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
        titleKey: const Key('movie-subtitles-title'),
        child: _buildPills(context, items, interactive: false),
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
          movieSubtitlePlaceholders(),
          interactive: false,
        ),
      );
    } else if (hasError) {
      content = AppErrorState(
        key: const Key('movie-subtitles-error'),
        icon: Icons.subtitles_outlined,
        title: l10n.movieWidgetSubtitleListLoadFailed,
        message: l10n.errorRetryLater,
        onRetry: () => ref.invalidate(movieSubtitlesProvider(movieNumber)),
        retryKey: const Key('movie-subtitles-retry'),
        variant: AppStatePanelVariant.section,
      );
    } else {
      content = _buildPills(context, items, interactive: true);
    }

    return MovieDetailSection(
      title: items.isEmpty
          ? l10n.moviePageSectionSubtitles
          : l10n.moviePageSectionSubtitlesCount(items.length),
      titleKey: const Key('movie-subtitles-title'),
      child: content,
    );
  }

  Widget _buildPills(
    BuildContext context,
    List<MovieSubtitleItemDto> pills, {
    required bool interactive,
  }) {
    final l10n = AppLocalizations.of(context);
    return MovieDetailPillWrap(
      key: const Key('movie-subtitles-list'),
      emptyMessage: l10n.movieWidgetNoSubtitles,
      items: [
        for (final item in pills)
          MovieDetailPillItem(
            key: Key('movie-subtitle-item-${item.subtitleId}'),
            label: item.displayName(l10n),
            onTap: interactive
                ? () => unawaited(showMovieSubtitleViewer(context, item: item))
                : null,
          ),
      ],
    );
  }
}

Future<void> showMovieSubtitleViewer(
  BuildContext context, {
  required MovieSubtitleItemDto item,
}) async {
  await showAppAdaptiveModal<void>(
    context: context,
    modalKey: const Key('movie-subtitle-viewer-dialog'),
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
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.item.displayName(AppLocalizations.of(context)),
          key: const Key('movie-subtitle-viewer-title'),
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
        key: const Key('movie-subtitle-viewer-error'),
        icon: Icons.error_outline_rounded,
        title: AppLocalizations.of(
          context,
        ).movieWidgetSubtitleContentLoadFailed,
        message: errorMessage,
        onRetry: _retry,
        retryKey: const Key('movie-subtitle-viewer-retry'),
        variant: AppStatePanelVariant.section,
      );
    }

    final text = _text ?? '';
    return AppSelectableTextScrollConfiguration(
      child: Scrollbar(
        child: SingleChildScrollView(
          key: const Key('movie-subtitle-viewer-scroll'),
          padding: EdgeInsets.only(right: context.appSpacing.sm),
          child: SelectableText(
            text.isEmpty
                ? AppLocalizations.of(context).movieWidgetSubtitleContentEmpty
                : text,
            key: const Key('movie-subtitle-viewer-text'),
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
      final text = utf8.decode(bytes);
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
    unawaited(_load());
  }
}
