import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/ranking_dto.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_grid.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';

/// 累计分页排行榜使用的 Sliver 网格版本。
class RankedMovieSummarySliver extends ConsumerWidget {
  const RankedMovieSummarySliver({
    super.key,
    required this.items,
    this.errorMessage,
    this.onErrorRetry,
    this.emptyMessage,
    this.actions,
    this.selection,
  });

  final List<RankedMovieListItemDto> items;
  final String? errorMessage;
  final VoidCallback? onErrorRetry;

  /// 空态文案；不传时按当前语言取默认的「暂无榜单数据」。
  final String? emptyMessage;
  final MovieSummaryActions? actions;
  final MovieSummarySelection<RankedMovieListItemDto>? selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveActions = actions ?? const MovieSummaryActions();
    return AppAdaptiveCardSliver<RankedMovieListItemDto>(
      items: items,
      errorMessage: errorMessage,
      onErrorRetry: onErrorRetry,
      emptyMessage:
          emptyMessage ?? AppLocalizations.of(context).rankingEmptyData,
      itemBuilder: (context, item, index) => effectiveActions.buildCard(
        context,
        ref,
        item.toMovieListItem(),
        rank: item.rank,
        onLongPress: selection?.longPressFor(item),
        selection: selection?.cardSelectionFor(item),
      ),
    );
  }
}
