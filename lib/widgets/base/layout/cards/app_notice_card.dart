import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';

/// 页面顶部的「说明 / 概览」卡片，双端(桌面 + 移动)通用。
///
/// 覆盖两种常见形态：
/// - **overview 系**（configuration 三个 mobile 页、playlists、桌面 playlists 顶部）：
///   `title` + `description` +（可选）`leadingIcon` +（可选）1–4 个统计块；圆角 `lg`。
/// - **提示条系**（account 改密页两处的 `_NoticeCard`）：只有 `leadingIcon` + `description`；
///   圆角自动缩小为 `md`。
///
/// 内部规则：
/// - 是否有 `title` **或** 非空 `stats` 之一 → 使用 `lgBorder`；否则 → `mdBorder`。
/// - `stats.length >= 4` → 自动排 2×2 grid；1–3 项 → 单排横列。
/// - 背景恒 `noticeSurface` + border=`borderSubtle`。
class AppNoticeCard extends StatelessWidget {
  const AppNoticeCard({
    super.key,
    this.leadingIcon,
    this.title,
    required this.description,
    this.stats = const <AppNoticeStat>[],
    this.actions = const <Widget>[],
  });

  final IconData? leadingIcon;
  final String? title;
  final String description;
  final List<AppNoticeStat> stats;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final componentTokens = context.appComponentTokens;
    final theme = Theme.of(context);

    final headerHasFullShape = title != null || stats.isNotEmpty;
    final radius = headerHasFullShape
        ? context.appRadius.lgBorder
        : context.appRadius.mdBorder;

    final descriptionText = Text(description, style: context.appText.caption);

    final Widget textColumn;
    if (title != null) {
      textColumn = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title!, style: context.appText.bodyBold),
          SizedBox(height: spacing.xs),
          descriptionText,
        ],
      );
    } else {
      textColumn = descriptionText;
    }

    final Widget header;
    if (leadingIcon != null) {
      header = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            leadingIcon,
            size: componentTokens.iconSizeMd,
            color: theme.colorScheme.primary,
          ),
          SizedBox(width: spacing.sm),
          Expanded(child: textColumn),
        ],
      );
    } else {
      header = textColumn;
    }

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.noticeSurface,
        borderRadius: radius,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          if (stats.isNotEmpty) ...[
            SizedBox(height: spacing.md),
            _NoticeStatsGrid(stats: stats),
          ],
          if (actions.isNotEmpty) ...[
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

/// 供 [AppNoticeCard.stats] 使用的统计项数据。
class AppNoticeStat {
  const AppNoticeStat({
    required this.label,
    required this.value,
    this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;
}

class _NoticeStatsGrid extends StatelessWidget {
  const _NoticeStatsGrid({required this.stats});

  final List<AppNoticeStat> stats;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;

    if (stats.length >= 4) {
      // 2 列自动换行网格；覆盖 indexers 页 4-tile 场景。
      final rows = <Widget>[];
      for (var i = 0; i < stats.length; i += 2) {
        if (rows.isNotEmpty) {
          rows.add(SizedBox(height: spacing.sm));
        }
        final left = stats[i];
        final right = i + 1 < stats.length ? stats[i + 1] : null;
        rows.add(
          Row(
            children: [
              Expanded(child: _StatTile(stat: left)),
              SizedBox(width: spacing.sm),
              Expanded(
                child: right == null
                    ? const SizedBox.shrink()
                    : _StatTile(stat: right),
              ),
            ],
          ),
        );
      }
      return Column(children: rows);
    }

    // 单排：1-3 项等宽平分。
    final children = <Widget>[];
    for (var i = 0; i < stats.length; i++) {
      if (i > 0) {
        children.add(SizedBox(width: spacing.sm));
      }
      children.add(Expanded(child: _StatTile(stat: stats[i])));
    }
    return Row(children: children);
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.stat});

  final AppNoticeStat stat;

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
          Text(stat.value, style: stat.valueStyle ?? context.appText.subtitle),
          SizedBox(height: context.appSpacing.xs),
          Text(stat.label, style: context.appText.micro),
        ],
      ),
    );
  }
}
