import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/data/system_diagnostics_dto.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/providers/system_diagnostics_controller.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

/// 一张分组卡片。标题右侧带一个汇总徽章；内容是一串 [DiagnosticItemTile]。
///
/// 没有用 `AppSettingsGroup`：它虽然也做"卡片 + 行间分隔线"，但不支持标题旁的
/// 汇总徽章（只有纯文字 `header`），套进 `AppContentCard` 又会叠出两层卡片背景/
/// 边框/阴影——这里的手写 `Divider` 循环是刻意保留的最简单写法。
class DiagnosticCategoryCard extends StatelessWidget {
  const DiagnosticCategoryCard({super.key, required this.category});

  final DiagnosticCategoryState category;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return AppContentCard(
      title: category.label,
      headerBottomSpacing: spacing.md,
      headerTrailing: _buildAggregateBadge(l10n),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < category.items.length; i++) ...[
            DiagnosticItemTile(
              key: Key('diagnostic-item-${category.items[i].itemKey}'),
              item: category.items[i],
            ),
            if (i != category.items.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                color: context.appColors.borderSubtle,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAggregateBadge(AppLocalizations l10n) {
    final aggregate = category.aggregate;
    return DiagnosticStatusBadge(
      label: _aggregateLabel(aggregate, category, l10n),
      status: aggregate,
      dense: true,
    );
  }

  String _aggregateLabel(
    DiagnosticItemStatus status,
    DiagnosticCategoryState category,
    AppLocalizations l10n,
  ) {
    switch (status) {
      case DiagnosticItemStatus.healthy:
        return l10n.diagnosticCategoryAllHealthy;
      case DiagnosticItemStatus.warning:
        return l10n.diagnosticCategoryHasWarnings;
      case DiagnosticItemStatus.unhealthy:
        final count = category.items
            .where((i) => i.status == DiagnosticItemStatus.unhealthy)
            .length;
        return l10n.systemDiagnosticsStatusIssues(count);
      case DiagnosticItemStatus.probing:
        return l10n.diagnosticStatusProbing;
      case DiagnosticItemStatus.blocked:
        return l10n.diagnosticCategoryWaitingDependency;
      case DiagnosticItemStatus.disabled:
        return l10n.systemMaintenanceDisabled;
      case DiagnosticItemStatus.notTested:
        return l10n.systemDiagnosticsStatusNotChecked;
    }
  }
}

/// 分组卡片里的一行诊断项。
///
/// - 顶行：状态徽章 + 名称/summary + 展开箭头
/// - 展开区（AnimatedSize）：可能原因 / 怎么改 / 影响 三段 + 「去修复」按钮
class DiagnosticItemTile extends StatefulWidget {
  const DiagnosticItemTile({super.key, required this.item});

  final DiagnosticItemState item;

  @override
  State<DiagnosticItemTile> createState() => _DiagnosticItemTileState();
}

class _DiagnosticItemTileState extends State<DiagnosticItemTile> {
  late bool _expanded;

  bool get _canExpand {
    final item = widget.item;
    return (item.cause?.isNotEmpty ?? false) ||
        (item.fixHint?.isNotEmpty ?? false) ||
        item.fixTarget != null;
  }

  bool _shouldAutoExpand(DiagnosticItemState item) {
    return item.status == DiagnosticItemStatus.unhealthy ||
        item.status == DiagnosticItemStatus.warning;
  }

  @override
  void initState() {
    super.initState();
    _expanded = _shouldAutoExpand(widget.item);
  }

  @override
  void didUpdateWidget(DiagnosticItemTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // status 从 not-tested/probing → unhealthy/warning 时自动展开，方便用户直接看
    // 到失败原因；反向或已经手动折叠的话不干扰。
    if (widget.item.status != oldWidget.item.status &&
        _shouldAutoExpand(widget.item) &&
        !_shouldAutoExpand(oldWidget.item)) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final badgeLabel = _statusBadgeLabel(l10n, item);

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DiagnosticStatusBadge(label: badgeLabel, status: item.status),
        SizedBox(width: spacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(item.displayName, style: context.appText.bodyMid),
              if (item.summary != null && item.summary!.isNotEmpty) ...[
                SizedBox(height: spacing.xs / 2),
                Text(
                  _decorateSummaryWithElapsed(item),
                  style: context.appText.caption,
                ),
              ],
            ],
          ),
        ),
        if (_canExpand)
          AppIconButton(
            size: AppIconButtonSize.mini,
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
            tooltip: _expanded
                ? l10n.diagnosticCollapseDetails
                : l10n.diagnosticExpandDetails,
          ),
      ],
    );

    return Padding(
      padding: EdgeInsets.symmetric(vertical: spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row,
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _expanded && _canExpand
                ? _buildDetail(context)
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildDetail(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final blocks = <Widget>[];

    void addBlock(String label, String? content) {
      if (content == null || content.isEmpty) return;
      blocks.add(
        Padding(
          padding: EdgeInsets.only(top: spacing.sm),
          child: RichText(
            text: TextSpan(
              style: context.appText.caption,
              children: <InlineSpan>[
                TextSpan(
                  text: '$label：',
                  style: context.appText.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: context.appTextPalette.primary,
                  ),
                ),
                TextSpan(text: content),
              ],
            ),
          ),
        ),
      );
    }

    addBlock(l10n.diagnosticDetailCause, item.cause);
    addBlock(l10n.diagnosticDetailFix, item.fixHint);

    final fixTarget = item.fixTarget;
    if (fixTarget != null) {
      blocks.add(
        Padding(
          padding: EdgeInsets.only(top: spacing.md),
          child: DiagnosticFixButton(target: fixTarget),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(left: spacing.xxxl, right: spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: blocks,
      ),
    );
  }

  String _statusBadgeLabel(AppLocalizations l10n, DiagnosticItemState item) {
    switch (item.status) {
      case DiagnosticItemStatus.disabled:
        return l10n.systemMaintenanceDisabled;
      case DiagnosticItemStatus.notTested:
        return l10n.systemDiagnosticsStatusNotChecked;
      case DiagnosticItemStatus.probing:
        return l10n.diagnosticStatusProbing;
      case DiagnosticItemStatus.healthy:
        return l10n.diagnosticStatusHealthy;
      case DiagnosticItemStatus.warning:
        return l10n.diagnosticStatusWarning;
      case DiagnosticItemStatus.unhealthy:
        return l10n.diagnosticStatusUnhealthy;
      case DiagnosticItemStatus.blocked:
        final by = item.blockedByLabel;
        return by == null || by.isEmpty
            ? l10n.diagnosticStatusNotReady
            : l10n.diagnosticStatusBlockedBy(by);
    }
  }

  String _decorateSummaryWithElapsed(DiagnosticItemState item) {
    final summary = item.summary ?? '';
    if (item.elapsedMs == null) return summary;
    if (summary.isEmpty) return '${item.elapsedMs}ms';
    return '$summary · ${item.elapsedMs}ms';
  }
}

/// 7 态状态徽章 —— 覆盖单项和大类聚合两种使用场景。
///
/// 这里独立成组件是因为多了 `blocked` 一态，且不需要 chip 的点击/tooltip
/// 交互。
class DiagnosticStatusBadge extends StatelessWidget {
  const DiagnosticStatusBadge({
    super.key,
    required this.label,
    required this.status,
    this.detail,
    this.dense = false,
  });

  final String label;
  final DiagnosticItemStatus status;
  final String? detail;

  /// [dense]=true 用在横条 chip 阵列（矮一点、字更紧）。
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return AppStatusChip(
      label: label,
      palette: _resolvePalette(status),
      isBusy: status == DiagnosticItemStatus.probing,
      detail: detail,
      dense: dense,
    );
  }

  AppStatusChipPalette _resolvePalette(DiagnosticItemStatus status) {
    switch (status) {
      case DiagnosticItemStatus.disabled:
      case DiagnosticItemStatus.notTested:
        return AppStatusChipPalette.forSemantic(AppStatusSemantic.neutral);
      case DiagnosticItemStatus.probing:
        return AppStatusChipPalette.forSemantic(
          AppStatusSemantic.neutral,
          icon: Icons.hourglass_top,
        );
      case DiagnosticItemStatus.healthy:
        return AppStatusChipPalette.forSemantic(AppStatusSemantic.success);
      case DiagnosticItemStatus.warning:
        return AppStatusChipPalette.forSemantic(AppStatusSemantic.warning);
      case DiagnosticItemStatus.unhealthy:
        return AppStatusChipPalette.forSemantic(AppStatusSemantic.error);
      case DiagnosticItemStatus.blocked:
        return AppStatusChipPalette.forSemantic(AppStatusSemantic.muted);
    }
  }
}

/// 「去修复 →」跳转按钮：把目标分类写入一次性请求信号，再跳到配置页。
///
/// 配置页是主路由分支的常驻页面，跳转本身不会重建它；请求信号由配置页消费并
/// 清空，保证跳转后落在正确的分类上。
class DiagnosticFixButton extends ConsumerWidget {
  const DiagnosticFixButton({super.key, required this.target});

  final DiagnosticFixTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppButton(
      label: AppLocalizations.of(context).diagnosticFixAction,
      variant: AppButtonVariant.secondary,
      size: AppButtonSize.small,
      trailingIcon: const Icon(Icons.arrow_forward),
      onPressed: () {
        ref
            .read(configurationTabRequestProvider.notifier)
            .request(target.configurationTabKey);
        context.go(desktopConfigurationPath);
      },
    );
  }
}
