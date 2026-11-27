import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';

/// 影片详情页局部区块的空态面板（剧情图、标记点等）。
class MovieDetailEmptyPanel extends StatelessWidget {
  const MovieDetailEmptyPanel({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.appSpacing.lg),
      decoration: BoxDecoration(
        color: context.appColors.movieDetailEmptyBackground,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Text(message, style: context.appText.bodySoft),
    );
  }
}

/// 影片详情页横向卡片条的滚动容器。
class MovieDetailStripScroller extends StatelessWidget {
  const MovieDetailStripScroller({
    super.key,
    required this.children,
    this.scrollViewKey,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final List<Widget> children;
  final Key? scrollViewKey;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing.sm;
    return SingleChildScrollView(
      key: scrollViewKey,
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: crossAxisAlignment,
        children: List<Widget>.generate(children.length, (index) {
          return Padding(
            padding: EdgeInsets.only(
              right: index == children.length - 1 ? 0 : spacing,
            ),
            child: children[index],
          );
        }),
      ),
    );
  }
}

/// 影片详情页横向卡片条的空态 / 错误反馈。
class MovieDetailStripFeedback extends StatelessWidget {
  const MovieDetailStripFeedback({
    super.key,
    required this.message,
    this.feedbackKey,
    this.actionLabel,
    this.onAction,
    this.retryKey,
  });

  final String message;
  final Key? feedbackKey;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? retryKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: feedbackKey,
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.appSpacing.md,
        vertical: context.appSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: context.appColors.movieDetailEmptyBackground,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Row(
        children: [
          Expanded(child: Text(message, style: context.appText.caption)),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(width: context.appSpacing.sm),
            AppTextButton(
              key: retryKey,
              label: actionLabel!,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
