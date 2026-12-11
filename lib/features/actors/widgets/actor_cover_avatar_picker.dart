import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/actors/widgets/actor_cover_crop_canvas.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/shared/providers/file_picker_with_bytes.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/media/images/app_cover_bottom_shade.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';

/// 从演员参演影片封面中选图并按头像竖版比例裁切导出。
Future<PickedFileWithBytes?> showActorCoverAvatarPicker(
  BuildContext context, {
  required int actorId,
  required MoviesApi moviesApi,
  required Future<Uint8List> Function(String url) fetchBytes,
}) {
  final maxDialogHeight = math.min(
    640.0,
    MediaQuery.sizeOf(context).height * 0.86,
  );
  return showAppAdaptiveModal<PickedFileWithBytes>(
    context: context,
    desktopWidth: context.appLayoutTokens.dialogWidthLg,
    desktopHeight: maxDialogHeight,
    enableDrag: false,
    builder: (_) => ActorCoverAvatarPicker(
      actorId: actorId,
      moviesApi: moviesApi,
      fetchBytes: fetchBytes,
    ),
  );
}

class ActorCoverAvatarPicker extends StatefulWidget {
  const ActorCoverAvatarPicker({
    super.key,
    required this.actorId,
    required this.moviesApi,
    required this.fetchBytes,
  });

  final int actorId;
  final MoviesApi moviesApi;
  final Future<Uint8List> Function(String url) fetchBytes;

  @override
  State<ActorCoverAvatarPicker> createState() => _ActorCoverAvatarPickerState();
}

class _ActorCoverAvatarPickerState extends State<ActorCoverAvatarPicker> {
  static const int _moviePageSize = 60;
  static const int _maxOutputHeight = 1024;

  bool _loadingMovies = true;
  String? _moviesError;
  List<MovieListItemDto> _movies = const <MovieListItemDto>[];

  MovieListItemDto? _selectedMovie;
  bool _loadingImage = false;
  String? _imageError;
  ui.Image? _decodedImage;
  int _imageRequestSeq = 0;

  Rect? _cropRect;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _loadMovies();
  }

  @override
  void dispose() {
    _imageRequestSeq++;
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _loadMovies() async {
    setState(() {
      _loadingMovies = true;
      _moviesError = null;
    });
    try {
      final page = await widget.moviesApi.getMovies(
        actorId: widget.actorId,
        page: 1,
        pageSize: _moviePageSize,
      );
      if (!mounted) return;
      final withCovers = page.items
          .where((movie) => (movie.coverImage?.origin ?? '').isNotEmpty)
          .toList();
      final solo = <MovieListItemDto>[];
      final multi = <MovieListItemDto>[];
      for (final movie in withCovers) {
        if (movie.actorNames.length == 1) {
          solo.add(movie);
        } else {
          multi.add(movie);
        }
      }
      setState(() {
        _movies = <MovieListItemDto>[...solo, ...multi];
        _loadingMovies = false;
      });
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _loadingMovies = false;
        _moviesError = apiErrorMessage(
          error,
          fallback: l10n.actorCoverPickerLoadFailed,
          l10n: l10n,
        );
      });
    }
  }

  Future<void> _selectMovie(MovieListItemDto movie) async {
    final url = movie.coverImage?.origin;
    if (url == null || url.isEmpty) return;
    final requestSeq = ++_imageRequestSeq;
    _decodedImage?.dispose();
    setState(() {
      _selectedMovie = movie;
      _decodedImage = null;
      _loadingImage = true;
      _imageError = null;
      _cropRect = null;
    });

    try {
      final bytes = await widget.fetchBytes(url);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted || requestSeq != _imageRequestSeq) {
        frame.image.dispose();
        return;
      }
      final aspect = context.appComponentTokens.movieCardAspectRatio;
      setState(() {
        _decodedImage = frame.image;
        _cropRect = defaultActorCoverCropRect(frame.image, aspect);
        _loadingImage = false;
      });
    } catch (error) {
      if (!mounted || requestSeq != _imageRequestSeq) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _loadingImage = false;
        _imageError = apiErrorMessage(
          error,
          fallback: l10n.actorCoverPickerImageLoadFailed,
          l10n: l10n,
        );
      });
    }
  }

  void _backToMovieList() {
    _imageRequestSeq++;
    _decodedImage?.dispose();
    setState(() {
      _selectedMovie = null;
      _decodedImage = null;
      _loadingImage = false;
      _imageError = null;
      _cropRect = null;
    });
  }

  void _updateZoom(double nextZoom, double aspect) {
    final image = _decodedImage;
    if (image == null) return;
    final current = _cropRect ?? defaultActorCoverCropRect(image, aspect);
    final clampedZoom = nextZoom.clamp(1.0, actorCoverMaxZoom);
    final maxCropW = maxActorCoverCropWidth(image, aspect);
    final nextW = maxCropW / clampedZoom;
    final nextH = nextW / aspect;
    setState(() {
      _cropRect = clampActorCoverCropRect(
        Rect.fromCenter(center: current.center, width: nextW, height: nextH),
        image,
        aspect,
      );
    });
  }

  void _resetCrop(double aspect) {
    final image = _decodedImage;
    if (image == null) return;
    setState(() => _cropRect = defaultActorCoverCropRect(image, aspect));
  }

  Future<void> _confirmCrop() async {
    final image = _decodedImage;
    final movie = _selectedMovie;
    if (image == null || movie == null || _isExporting) {
      return;
    }
    setState(() => _isExporting = true);
    try {
      final aspect = context.appComponentTokens.movieCardAspectRatio;
      final srcRect = clampActorCoverCropRect(
        _cropRect ?? defaultActorCoverCropRect(image, aspect),
        image,
        aspect,
      );
      final outHeight = math.min(
        _maxOutputHeight,
        math.max(400, srcRect.height.round()),
      );
      final outWidth = math.max(1, (outHeight * aspect).round());

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        image,
        srcRect,
        Rect.fromLTWH(0, 0, outWidth.toDouble(), outHeight.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final cropped = await picture.toImage(outWidth, outHeight);
      picture.dispose();
      final byteData = await cropped.toByteData(format: ui.ImageByteFormat.png);
      cropped.dispose();
      if (byteData == null) {
        throw StateError('Failed to encode cropped avatar');
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        PickedFileWithBytes(
          bytes: byteData.buffer.asUint8List(),
          fileName: '${movie.movieNumber}-avatar.png',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isExporting = false;
        _imageError = apiErrorMessage(
          error,
          fallback: l10n.actorCoverPickerImageLoadFailed,
          l10n: l10n,
        );
      });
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
        Text(l10n.actorCoverPickerTitle, style: context.appText.title),
        SizedBox(height: spacing.xs),
        Text(
          _selectedMovie == null
              ? l10n.actorCoverPickerSubtitle
              : _selectedMovie!.movieNumber,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.appText.captionMuted,
        ),
        SizedBox(height: spacing.md),
        Expanded(
          child: _selectedMovie == null
              ? _buildMovieSelectionBody(context, l10n, isDrawer: isDrawer)
              : _buildCropBody(context, l10n, isDrawer: isDrawer),
        ),
      ],
    );
  }

  Widget _buildMovieSelectionBody(
    BuildContext context,
    AppLocalizations l10n, {
    required bool isDrawer,
  }) {
    if (_loadingMovies) {
      return const Center(child: AppInlineSpinner());
    }
    if (_moviesError != null) {
      return AppErrorState(
        title: l10n.baseActionFailed,
        message: _moviesError!,
        onRetry: _loadMovies,
      );
    }
    if (_movies.isEmpty) {
      return AppEmptyState(message: l10n.actorCoverPickerEmpty);
    }
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;

    Widget buildGrid(BuildContext context, ScrollController? controller) {
      return GridView.builder(
        controller: controller,
        itemCount: _movies.length,
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: tokens.movieThumbnailTargetWidth * 1.5,
          mainAxisSpacing: spacing.sm,
          crossAxisSpacing: spacing.sm,
          childAspectRatio: 1.45,
        ),
        itemBuilder: (context, index) {
          final movie = _movies[index];
          final isSolo = movie.actorNames.length == 1;
          return AppInteractiveSurface(
            onTap: () => _selectMovie(movie),
            focusRingRadius: context.appRadius.lgBorder,
            child: AppCoverCard(
              cover: MaskedImage(
                url: movie.coverImage!.origin,
                fit: BoxFit.cover,
              ),
              overlays: <Widget>[
                const Positioned.fill(
                  child: AppCoverBottomShade(stops: [0.45, 0.78, 1]),
                ),
                if (isSolo)
                  Positioned(
                    top: spacing.xs,
                    left: spacing.xs,
                    child: AppMediaBadge(
                      label: l10n.actorCoverPickerSoloBadge,
                      height: tokens.movieCardOverlayPillHeight,
                      padding: EdgeInsets.symmetric(horizontal: spacing.xs),
                    ),
                  ),
                Positioned(
                  left: spacing.sm,
                  right: spacing.sm,
                  bottom: spacing.xs,
                  child: Text(
                    movie.movieNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.captionStrong.copyWith(
                      color: context.appTextPalette.onMedia,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    if (!isDrawer) {
      return buildGrid(context, null);
    }
    return AppBottomDrawerScrollRegion(builder: buildGrid);
  }

  Widget _buildCropBody(
    BuildContext context,
    AppLocalizations l10n, {
    required bool isDrawer,
  }) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final colorScheme = Theme.of(context).colorScheme;
    final aspectRatio = context.appComponentTokens.movieCardAspectRatio;
    final decoded = _decodedImage;
    final currentZoom = decoded == null
        ? actorCoverDefaultZoom
        : currentActorCoverZoom(decoded, _cropRect, aspectRatio);

    final changeCoverButton = AppButton(
      label: l10n.actorCoverPickerChangeCover,
      variant: AppButtonVariant.secondary,
      size: AppButtonSize.small,
      onPressed: _isExporting ? null : _backToMovieList,
    );
    final resetCropButton = AppButton(
      label: l10n.actorCoverPickerResetCrop,
      variant: AppButtonVariant.secondary,
      size: AppButtonSize.small,
      onPressed: decoded == null || _isExporting
          ? null
          : () => _resetCrop(aspectRatio),
    );
    final confirmRow = AppModalActionRow(
      showCancel: false,
      equalWidth: isDrawer,
      submitLabel: l10n.actorCoverPickerConfirmCrop,
      isSubmitting: _isExporting,
      submitDisabled: decoded == null || _isExporting,
      onSubmit: _confirmCrop,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _loadingImage
              ? const Center(child: AppInlineSpinner())
              : _imageError != null || decoded == null
              ? AppErrorState(
                  title: l10n.baseActionFailed,
                  message: _imageError ?? l10n.actorCoverPickerImageLoadFailed,
                  onRetry: () => _selectMovie(_selectedMovie!),
                )
              : ActorCoverCropCanvas(
                  image: decoded,
                  cropRect:
                      _cropRect ??
                      defaultActorCoverCropRect(decoded, aspectRatio),
                  aspectRatio: aspectRatio,
                  onCropRectChanged: (nextRect) =>
                      setState(() => _cropRect = nextRect),
                  onZoomChanged: (nextZoom) =>
                      _updateZoom(nextZoom, aspectRatio),
                ),
        ),
        SizedBox(height: spacing.md),
        if (decoded != null) ...[
          Row(
            children: [
              Text(
                l10n.actorCoverPickerZoomLabel,
                style: context.appText.caption,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: colorScheme.primary,
                    inactiveTrackColor: colors.borderSubtle,
                    disabledActiveTrackColor: colors.borderStrong,
                    disabledInactiveTrackColor: colors.borderSubtle,
                    thumbColor: context.appTextPalette.onMedia,
                    disabledThumbColor: colors.borderStrong,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8,
                      disabledThumbRadius: 8,
                      elevation: 2,
                      pressedElevation: 4,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 16,
                    ),
                    overlayColor: colorScheme.primary.withValues(alpha: 0.12),
                  ),
                  child: Slider(
                    value: currentZoom,
                    min: 1.0,
                    max: actorCoverMaxZoom,
                    onChanged: _isExporting
                        ? null
                        : (value) => _updateZoom(value, aspectRatio),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
        ],
        if (isDrawer) ...[
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [changeCoverButton, resetCropButton],
          ),
          SizedBox(height: spacing.sm),
          confirmRow,
        ] else
          Row(
            children: [
              changeCoverButton,
              SizedBox(width: spacing.sm),
              resetCropButton,
              const Spacer(),
              confirmRow,
            ],
          ),
      ],
    );
  }
}
