import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';

/// 总览页顶部的合集横滑区：统一标题栏、加载骨架、空态与错误重试。
class CollectionOverviewRail<T> extends StatelessWidget {
  const CollectionOverviewRail({
    super.key,
    required this.mobile,
    required this.title,
    required this.collections,
    required this.placeholders,
    required this.errorFallback,
    required this.emptyMessage,
    required this.onRetry,
    required this.cardBuilder,
    this.headerActions = const <Widget>[],
  });

  final bool mobile;
  final String title;
  final AsyncValue<List<T>> collections;
  final List<T> placeholders;
  final String errorFallback;
  final String emptyMessage;
  final VoidCallback onRetry;
  final Widget Function(BuildContext context, T collection) cardBuilder;
  final List<Widget> headerActions;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (mobile) SizedBox(height: spacing.sm),
        Row(
          children: [
            Text(title, style: context.appText.bodyBold),
            const Spacer(),
            ...headerActions,
          ],
        ),
        SizedBox(height: spacing.sm),
        _buildRow(context),
        SizedBox(height: spacing.lg),
      ],
    );
  }

  Widget _buildRow(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = collections.value ?? <T>[];
    if (collections.hasError && items.isEmpty) {
      return CollectionHintBox.error(
        message: apiErrorMessage(
          collections.error!,
          fallback: errorFallback,
          l10n: l10n,
        ),
        onRetry: onRetry,
      );
    }
    final isLoading = collections.isLoading && items.isEmpty;
    final display = isLoading ? placeholders : items;
    if (display.isEmpty) {
      return CollectionHintBox(message: emptyMessage);
    }
    final spacing = context.appSpacing;
    final itemWidth = mobile ? 168.0 : 210.0;
    return AppSkeletonizer(
      enabled: isLoading,
      child: SizedBox(
        height: itemWidth * 9 / 16,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: display.length,
          separatorBuilder: (_, _) =>
              SizedBox(width: mobile ? spacing.sm : spacing.md),
          itemBuilder: (context, index) => SizedBox(
            width: itemWidth,
            child: cardBuilder(context, display[index]),
          ),
        ),
      ),
    );
  }
}
