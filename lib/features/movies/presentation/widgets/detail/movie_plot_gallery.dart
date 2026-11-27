import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/presentation/actions/movie_plot_image_actions.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_detail_strip.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_plot_preview_overlay.dart';
import 'package:sakuramedia/features/movies/presentation/widgets/detail/movie_plot_thumbnail.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_action_trigger.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

class MoviePlotGallery extends StatelessWidget {
  const MoviePlotGallery({
    super.key,
    required this.movieNumber,
    required this.mobile,
    required this.plotImages,
  });

  final String movieNumber;
  final bool mobile;
  final List<MovieImageDto> plotImages;

  Future<void> _showImageMenu(
    BuildContext menuContext,
    BuildContext hostContext,
    int index,
    Offset globalPosition, {
    bool closeCurrentRouteOnSearch = false,
  }) {
    return showMoviePlotImageActionMenu(
      context: menuContext,
      hostContext: hostContext,
      plotImages: plotImages,
      movieNumber: movieNumber,
      index: index,
      globalPosition: globalPosition,
      closeCurrentRouteOnSearch: closeCurrentRouteOnSearch,
      mobile: mobile,
    );
  }

  Future<void> _openPreview(BuildContext context, int index) {
    return showMoviePlotPreviewOverlay(
      context: context,
      plotImages: plotImages,
      initialIndex: index,
      variant: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      onRequestImageMenu: (menuContext, previewIndex, position) =>
          _showImageMenu(
            menuContext,
            context,
            previewIndex,
            position,
            closeCurrentRouteOnSearch: true,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (plotImages.isEmpty) {
      return MovieDetailEmptyPanel(
        message: AppLocalizations.of(context).movieWidgetNoPlotImages,
      );
    }

    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List<Widget>.generate(plotImages.length, (index) {
          final thumbnail = MoviePlotThumbnail(
            maxHeight: tokens.movieDetailPlotThumbnailHeight,
            fallbackAspectRatio:
                tokens.movieDetailPlotThumbnailWidth /
                tokens.movieDetailPlotThumbnailHeight,
            borderRadius: context.appRadius.mdBorder,
            url: plotImages[index].origin,
          );
          return Padding(
            padding: EdgeInsets.only(
              right: index == plotImages.length - 1 ? 0 : spacing.sm,
            ),
            child: AppImageActionTrigger(
              key: Key('movie-plot-thumb-$index'),
              onTap: () => unawaited(_openPreview(context, index)),
              onRequestMenu: (globalPosition) =>
                  _showImageMenu(context, context, index, globalPosition),
              child: thumbnail,
            ),
          );
        }),
      ),
    );
  }
}
