import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/providers/plugin_market_provider.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/features/settings/widgets/plugin_management_actions.dart';
import 'package:sakuramedia/features/settings/widgets/settings_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_status_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';

/// 插件市场内容：桌面分栏与移动页面共用，仅通过 [mobile] 区分布局。
class PluginMarketContent extends ConsumerWidget {
  const PluginMarketContent({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final asyncMarket = ref.watch(pluginMarketProvider);
    final installedById = _installedPluginsById(ref);
    final actions = PluginManagementActions(context: context, ref: ref);
    final marketState = asyncMarket.value;
    final error = marketState == null && asyncMarket.hasError
        ? asyncMarket.error
        : null;
    final errorMessage = error == null
        ? null
        : apiErrorMessage(
            error,
            fallback: l10n.pluginMarketLoadFailedFallback,
            l10n: l10n,
          );

    if (!mobile && error != null) {
      return AppSectionError(
        title: l10n.pluginMarketLoadFailed,
        message: errorMessage!,
        onRetry: actions.refreshMarket,
      );
    }

    final isLoading = marketState == null && error == null;
    final state = marketState ?? pluginMarketPlaceholderState();
    final notice = AppNoticeCard(
      leadingIcon: Icons.storefront_outlined,
      title: mobile ? l10n.pluginMarketTitle : null,
      description: l10n.pluginMarketDescription,
      stats: mobile
          ? [
              AppNoticeStat(
                label: l10n.pluginMarketInstallable,
                value: formatAppCount(marketState?.catalog.plugins.length ?? 0),
                valueStyle: context.appText.title,
              ),
              AppNoticeStat(
                label: l10n.pluginMarketUpdatable,
                value: formatAppCount(_updateCount(marketState, installedById)),
                valueStyle: context.appText.title,
              ),
            ]
          : const <AppNoticeStat>[],
    );
    final search = PluginMarketSearchField(enabled: marketState != null);

    Widget body;
    if (error != null) {
      body = AppMobileSectionError(
        title: l10n.pluginMarketLoadFailed,
        message: errorMessage!,
        onRetry: actions.refreshMarket,
      );
    } else {
      body = _buildItems(
        context,
        l10n,
        state,
        installedById,
        isLoading: isLoading,
      );
    }

    final content = Column(
      crossAxisAlignment: mobile
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      children: [
        notice,
        SizedBox(height: mobile ? spacing.md : spacing.lg),
        if (mobile)
          search
        else
          Row(
            children: [
              Expanded(child: search),
              SizedBox(width: spacing.sm),
              AppButton(
                label: l10n.commonRefresh,
                size: AppButtonSize.small,
                icon: const Icon(Icons.refresh_rounded),
                isLoading: asyncMarket.isLoading,
                onPressed: state.busyPluginIds.isEmpty
                    ? actions.refreshMarket
                    : null,
              ),
            ],
          ),
        SizedBox(height: mobile ? spacing.md : spacing.lg),
        body,
      ],
    );

    final skeletonized = AppSkeletonizer(enabled: isLoading, child: content);
    if (!mobile) {
      return skeletonized;
    }
    return AppAdaptiveRefreshScrollView(
      onRefresh: actions.refreshMarket,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(top: spacing.sm, bottom: spacing.lg),
          sliver: SliverToBoxAdapter(child: skeletonized),
        ),
      ],
    );
  }

  Widget _buildItems(
    BuildContext context,
    AppLocalizations l10n,
    PluginMarketState state,
    Map<String, PluginSummaryDto> installedById, {
    required bool isLoading,
  }) {
    final spacing = context.appSpacing;
    final visiblePlugins = state.visiblePlugins;
    if (visiblePlugins.isEmpty) {
      final noKeyword = state.keyword.trim().isEmpty;
      final emptyState = AppEmptyState(
        icon: Icons.storefront_outlined,
        title: noKeyword ? l10n.pluginMarketEmpty : l10n.pluginMarketNoMatch,
        message: noKeyword
            ? l10n.pluginMarketEmptyDescription
            : l10n.pluginMarketNoMatchDescription,
      );
      if (!mobile) {
        return emptyState;
      }
      return AppContentCard(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xl,
        ),
        child: emptyState,
      );
    }
    return AppSettingsGroup(
      header: l10n.pluginMarketInstallablePlugins,
      dividerIndent: AppSettingCell.iconDividerIndent(context),
      children: [
        for (final plugin in visiblePlugins)
          PluginMarketItemCard(
            plugin: plugin,
            installed: installedById[plugin.pluginId],
            busy: state.busyPluginIds.contains(plugin.pluginId),
            mobile: mobile,
            isLoading: isLoading,
          ),
      ],
    );
  }
}

/// 插件市场搜索框：输入内容直接写入市场 provider 的关键词。
class PluginMarketSearchField extends ConsumerStatefulWidget {
  const PluginMarketSearchField({super.key, this.enabled = true});

  final bool enabled;

  @override
  ConsumerState<PluginMarketSearchField> createState() =>
      _PluginMarketSearchFieldState();
}

class _PluginMarketSearchFieldState
    extends ConsumerState<PluginMarketSearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(pluginMarketProvider).value?.keyword ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppTextField(
      controller: _controller,
      enabled: widget.enabled,
      hintText: l10n.pluginMarketSearchHint,
      prefix: Icon(
        Icons.search_rounded,
        size: context.appComponentTokens.iconSizeSm,
        color: context.appTextPalette.muted,
      ),
      onChanged: ref.read(pluginMarketProvider.notifier).setKeyword,
    );
  }
}

/// 插件市场条目：桌面与移动端均作为 [AppSettingsGroup] 内的行，仅布局随 [mobile] 调整。
class PluginMarketItemCard extends ConsumerWidget {
  const PluginMarketItemCard({
    super.key,
    required this.plugin,
    required this.installed,
    required this.busy,
    required this.mobile,
    this.isLoading = false,
  });

  final PluginMarketItemDto plugin;
  final PluginSummaryDto? installed;
  final bool busy;
  final bool mobile;
  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageControllerProvider);
    final actions = PluginManagementActions(context: context, ref: ref);
    final status = pluginMarketStatus(plugin, installed);
    final displayName = plugin.localizedDisplayName(language);

    final icon = AppSettingIconBox(
      icon: Icons.extension_outlined,
      color: context.appTextPalette.secondary,
    );

    final title = mobile
        ? Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [_titleText(context, displayName), _badge(l10n)],
          )
        : Row(
            children: [
              Flexible(child: _titleText(context, displayName)),
              SizedBox(width: spacing.sm),
              _badge(l10n),
            ],
          );

    final description = Text(
      plugin.localizedDescription(language),
      maxLines: mobile ? 3 : 2,
      overflow: TextOverflow.ellipsis,
      style: context.appText.caption,
    );

    final actionGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (plugin.homepageUrl != null) ...[
          AppIconButton(
            tooltip: l10n.pluginMarketCopyHomepage,
            semanticLabel: l10n.pluginMarketCopyHomepageSemantic(displayName),
            icon: const Icon(Icons.content_copy_rounded),
            onPressed: isLoading
                ? null
                : () => actions.copyHomepageFromMarket(plugin),
          ),
          if (!mobile) SizedBox(width: spacing.xs),
        ],
        if (busy)
          const AppInlineSpinner()
        else
          _statusAction(context, l10n, actions, status),
      ],
    );

    if (!mobile) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.lg,
          vertical: spacing.md,
        ),
        child: Row(
          children: [
            icon,
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  SizedBox(height: spacing.xs / 2),
                  description,
                  SizedBox(height: spacing.xs / 2),
                  _subtitleText(context, l10n, status),
                ],
              ),
            ),
            SizedBox(width: spacing.md),
            actionGroup,
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              icon,
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    SizedBox(height: spacing.xs / 2),
                    description,
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Row(
            children: [
              Expanded(child: _subtitleText(context, l10n, status)),
              actionGroup,
            ],
          ),
        ],
      ),
    );
  }

  Widget _titleText(BuildContext context, String displayName) {
    return Text(
      displayName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.appText.bodyMid,
    );
  }

  Widget _badge(AppLocalizations l10n) {
    return AppBadge(
      label: plugin.official
          ? l10n.pluginMarketOfficial
          : l10n.pluginMarketCommunity,
      tone: plugin.official ? AppBadgeTone.primary : AppBadgeTone.neutral,
      size: AppBadgeSize.compact,
    );
  }

  Widget _subtitleText(
    BuildContext context,
    AppLocalizations l10n,
    PluginMarketStatus status,
  ) {
    return Text(
      _subtitle(l10n, status),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.appText.captionMuted,
    );
  }

  Widget _statusAction(
    BuildContext context,
    AppLocalizations l10n,
    PluginManagementActions actions,
    PluginMarketStatus status,
  ) {
    final release = plugin.latest;
    return switch (status) {
      PluginMarketStatus.notInstalled => AppButton(
        label: l10n.pluginInstallConfirm,
        variant: AppButtonVariant.primary,
        size: AppButtonSize.xSmall,
        onPressed: isLoading || release == null
            ? null
            : () => actions.installFromMarket(plugin),
      ),
      PluginMarketStatus.updateAvailable => AppButton(
        label: l10n.pluginUpgradeConfirm,
        variant: AppButtonVariant.primary,
        size: AppButtonSize.xSmall,
        onPressed: isLoading
            ? null
            : () => actions.upgradeFromMarket(plugin, installed!.version),
      ),
      PluginMarketStatus.installed => AppStatusChip(
        label: l10n.pluginMarketInstalled,
        palette: AppStatusChipPalette.success(),
        dense: true,
      ),
    };
  }

  String _subtitle(AppLocalizations l10n, PluginMarketStatus status) {
    final version = plugin.latest?.version;
    if (status == PluginMarketStatus.updateAvailable && installed != null) {
      return l10n.pluginMarketInstalledVersion(
        installed!.version,
        version ?? '-',
      );
    }
    if (status == PluginMarketStatus.installed && installed != null) {
      return l10n.pluginMarketInstalledAuthor(
        installed!.version,
        plugin.author,
      );
    }
    return 'v${version ?? '-'} · ${plugin.author}';
  }
}

int _updateCount(
  PluginMarketState? state,
  Map<String, PluginSummaryDto> installedById,
) {
  if (state == null) {
    return 0;
  }
  return state.catalog.plugins
      .where(
        (plugin) =>
            pluginMarketStatus(plugin, installedById[plugin.pluginId]) ==
            PluginMarketStatus.updateAvailable,
      )
      .length;
}

Map<String, PluginSummaryDto> _installedPluginsById(WidgetRef ref) {
  return <String, PluginSummaryDto>{
    for (final plugin
        in ref.watch(pluginsProvider).value?.plugins ??
            const <PluginSummaryDto>[])
      plugin.pluginId: plugin,
  };
}
