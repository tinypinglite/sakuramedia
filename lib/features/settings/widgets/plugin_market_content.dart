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
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';

/// 插件市场内容：桌面分栏与移动页面共用，仅通过 [mobile] 区分布局。
class PluginMarketContent extends ConsumerWidget {
  const PluginMarketContent({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final prefix = mobile ? 'mobile-plugin-market' : 'plugin-market';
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
        key: Key('$prefix-error'),
        title: l10n.pluginMarketLoadFailed,
        message: errorMessage!,
        onRetry: actions.refreshMarket,
      );
    }

    final isLoading = marketState == null;
    final state = marketState ?? pluginMarketPlaceholderState();
    final notice = mobile
        ? AppNoticeCard(
            key: Key('$prefix-notice'),
            leadingIcon: Icons.storefront_outlined,
            title: l10n.pluginMarketTitle,
            description: l10n.pluginMarketDescription,
            stats: [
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
            ],
          )
        : AppNoticeCard(
            key: Key('$prefix-notice'),
            leadingIcon: Icons.storefront_outlined,
            description: l10n.pluginMarketDescription,
          );
    final search = PluginMarketSearchField(
      fieldKey: Key('$prefix-search-field'),
    );

    Widget body;
    if (error != null) {
      body = AppMobileSectionError(
        key: Key('$prefix-error-state'),
        title: l10n.pluginMarketLoadFailed,
        message: errorMessage!,
        onRetry: actions.refreshMarket,
        retryButtonKey: Key('$prefix-retry-button'),
      );
    } else if (mobile) {
      body = AppSkeletonizer(
        enabled: isLoading,
        child: _buildItems(context, l10n, prefix, state, installedById),
      );
    } else {
      body = _buildItems(context, l10n, prefix, state, installedById);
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
                key: const Key('plugin-market-refresh-button'),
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

    if (!mobile) {
      return AppSkeletonizer(enabled: isLoading, child: content);
    }
    return ColoredBox(
      key: Key(prefix),
      color: context.appColors.surfaceCard,
      child: AppAdaptiveRefreshScrollView(
        onRefresh: actions.refreshMarket,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(top: spacing.sm, bottom: spacing.lg),
            sliver: SliverToBoxAdapter(child: content),
          ),
        ],
      ),
    );
  }

  Widget _buildItems(
    BuildContext context,
    AppLocalizations l10n,
    String prefix,
    PluginMarketState state,
    Map<String, PluginSummaryDto> installedById,
  ) {
    final spacing = context.appSpacing;
    final visiblePlugins = state.visiblePlugins;
    if (visiblePlugins.isEmpty) {
      final noKeyword = state.keyword.trim().isEmpty;
      return AppEmptyState(
        key: Key('$prefix-empty-state'),
        icon: Icons.storefront_outlined,
        title: noKeyword ? l10n.pluginMarketEmpty : l10n.pluginMarketNoMatch,
        message: noKeyword
            ? l10n.pluginMarketEmptyDescription
            : l10n.pluginMarketNoMatchDescription,
      );
    }
    final list = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: mobile
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < visiblePlugins.length; index++) ...[
          if (index > 0)
            mobile
                ? SizedBox(height: spacing.sm)
                : Divider(
                    height: 1,
                    indent: spacing.xl,
                    color: context.appColors.borderSubtle,
                  ),
          PluginMarketItemCard(
            plugin: visiblePlugins[index],
            installed: installedById[visiblePlugins[index].pluginId],
            busy: state.busyPluginIds.contains(visiblePlugins[index].pluginId),
            mobile: mobile,
          ),
        ],
      ],
    );
    if (mobile) {
      return list;
    }
    return AppContentCard(
      key: const Key('plugin-market-list-card'),
      title: l10n.pluginMarketInstallablePlugins,
      headerTrailing: AppBadge(
        label: l10n.pluginsCount(visiblePlugins.length),
        tone: AppBadgeTone.neutral,
      ),
      padding: EdgeInsets.all(spacing.lg),
      headerBottomSpacing: spacing.sm,
      child: list,
    );
  }
}

/// 插件市场搜索框：输入内容直接写入市场 provider 的关键词。
class PluginMarketSearchField extends ConsumerStatefulWidget {
  const PluginMarketSearchField({super.key, required this.fieldKey});

  final Key fieldKey;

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
      fieldKey: widget.fieldKey,
      controller: _controller,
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

/// 插件市场条目：桌面为列表行，移动端为独立卡片。
class PluginMarketItemCard extends ConsumerWidget {
  const PluginMarketItemCard({
    super.key,
    required this.plugin,
    required this.installed,
    required this.busy,
    required this.mobile,
  });

  final PluginMarketItemDto plugin;
  final PluginSummaryDto? installed;
  final bool busy;
  final bool mobile;

  String get _keyPrefix => mobile ? 'mobile-plugin-market' : 'plugin-market';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageControllerProvider);
    final actions = PluginManagementActions(context: context, ref: ref);
    final status = pluginMarketStatus(plugin, installed);
    final displayName = plugin.localizedDisplayName(language);

    final icon = mobile
        ? Container(
            width: context.appComponentTokens.iconSizeXl + spacing.md,
            height: context.appComponentTokens.iconSizeXl + spacing.md,
            decoration: BoxDecoration(
              color: context.appColors.surfaceMuted,
              borderRadius: context.appRadius.mdBorder,
            ),
            child: Icon(
              Icons.extension_outlined,
              color: context.appTextPalette.secondary,
              size: context.appComponentTokens.iconSizeMd,
            ),
          )
        : Icon(
            Icons.extension_outlined,
            size: context.appComponentTokens.iconSizeMd,
            color: context.appTextPalette.muted,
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
            key: Key('$_keyPrefix-copy-homepage-button-${plugin.pluginId}'),
            tooltip: l10n.pluginMarketCopyHomepage,
            semanticLabel: l10n.pluginMarketCopyHomepageSemantic(displayName),
            icon: const Icon(Icons.content_copy_rounded),
            onPressed: () => actions.copyHomepageFromMarket(plugin),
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
        key: Key('plugin-market-row-${plugin.pluginId}'),
        padding: EdgeInsets.symmetric(vertical: spacing.md),
        child: Row(
          children: [
            icon,
            SizedBox(width: spacing.sm),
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

    return AppContentCard(
      key: Key('mobile-plugin-market-card-${plugin.pluginId}'),
      padding: EdgeInsets.all(spacing.md),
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
        key: Key('$_keyPrefix-install-button-${plugin.pluginId}'),
        label: l10n.pluginInstallConfirm,
        variant: AppButtonVariant.primary,
        size: AppButtonSize.xSmall,
        onPressed: release == null
            ? null
            : () => actions.installFromMarket(plugin),
      ),
      PluginMarketStatus.updateAvailable => AppButton(
        key: Key('$_keyPrefix-upgrade-button-${plugin.pluginId}'),
        label: l10n.pluginUpgradeConfirm,
        variant: AppButtonVariant.primary,
        size: AppButtonSize.xSmall,
        onPressed: () => actions.upgradeFromMarket(plugin, installed!.version),
      ),
      PluginMarketStatus.installed => AppStatusChip(
        label: l10n.pluginMarketInstalled,
        palette: AppStatusChipPalette.forSemantic(AppStatusSemantic.success),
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
