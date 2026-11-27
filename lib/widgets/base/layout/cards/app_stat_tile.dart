import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';

/// 数据指标块：value 大字在上、label 小字在下。
///
/// 适用移动端概览卡里的统计小格 / dashboard tile。
/// 内部：`surfaceCard` + `mdBorder`，padding `sm`。
class AppStatTile extends StatelessWidget {
  const AppStatTile({
    super.key,
    required this.label,
    required this.value,
    this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(context.appSpacing.sm),
      decoration: BoxDecoration(
        color: context.appColors.surfaceCard,
        borderRadius: context.appRadius.mdBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: valueStyle ?? context.appText.subtitle),
          SizedBox(height: context.appSpacing.xs),
          Text(label, style: context.appText.micro),
        ],
      ),
    );
  }
}
