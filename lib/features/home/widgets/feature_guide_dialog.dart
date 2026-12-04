import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/home/providers/mobile_overview_tab_index_provider.dart';
import 'package:sakuramedia/features/movies/widgets/rating_dimensions_dialog.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 打开「功能指南」弹层（桌面居中对话框，移动端底部抽屉）。
Future<void> showFeatureGuideDialog(
  BuildContext context, {
  required bool mobile,
}) {
  final hostContext = context;
  final router = GoRouter.maybeOf(context);
  return showAppAdaptiveModal<void>(
    context: context,
    modalKey: const Key('feature-guide-modal'),
    desktopWidth: 760,
    mobileMaxHeightFactor: 0.88,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    builder: (modalContext) => _FeatureGuideModalContent(
      mobile: mobile,
      hostContext: hostContext,
      router: router,
    ),
  );
}

class _FeatureGuideModalContent extends ConsumerWidget {
  const _FeatureGuideModalContent({
    required this.mobile,
    required this.hostContext,
    required this.router,
  });

  final bool mobile;
  final BuildContext hostContext;
  final GoRouter? router;

  void _closeAndRun(BuildContext modalContext, VoidCallback action) {
    Navigator.of(modalContext).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (hostContext.mounted) {
        action();
      }
    });
  }

  void _goDesktopConfigurationTab(BuildContext modalContext, String tabWireId) {
    _closeAndRun(modalContext, () {
      ProviderScope.containerOf(
        hostContext,
        listen: false,
      ).read(configurationTabRequestProvider.notifier).request(tabWireId);
      router?.go(desktopConfigurationPath);
    });
  }

  void _goMobileOverviewTab(BuildContext modalContext, int tabIndex) {
    _closeAndRun(modalContext, () {
      ProviderScope.containerOf(
        hostContext,
        listen: false,
      ).read(mobileOverviewTabRequestProvider.notifier).request(tabIndex);
      router?.go(mobileOverviewPath);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final imageSearchEnabled = ref.watch(imageSearchEnabledProvider);

    final cards = <_FeatureGuideCardData>[
      _FeatureGuideCardData(
        cardKey: const Key('feature-guide-card-image-search'),
        icon: Icons.image_search_outlined,
        title: l10n.featureGuideCardImageSearchTitle,
        description: l10n.featureGuideCardImageSearchDesc,
        badgeLabel: imageSearchEnabled
            ? l10n.featureGuideStatusEnabled
            : l10n.featureGuideStatusNotConfigured,
        badgeTone: imageSearchEnabled
            ? AppBadgeTone.primary
            : AppBadgeTone.neutral,
        actions: <Widget>[
          if (imageSearchEnabled)
            AppTextButton(
              label: l10n.featureGuideActionTryNow,
              size: AppTextButtonSize.small,
              emphasis: AppTextButtonEmphasis.accent,
              onPressed: () => _closeAndRun(context, () {
                if (mobile) {
                  router?.push(AppPaths.imageSearch(mobile: true));
                } else {
                  router?.go(AppPaths.imageSearch());
                }
              }),
            )
          else if (!mobile)
            AppTextButton(
              label: l10n.imageSearchOpenAdvancedSettings,
              size: AppTextButtonSize.small,
              emphasis: AppTextButtonEmphasis.accent,
              onPressed: () => _goDesktopConfigurationTab(
                context,
                'configuration-tab-advanced',
              ),
            )
          else
            AppTextButton(
              label: l10n.featureGuideActionViewDetails,
              size: AppTextButtonSize.small,
              emphasis: AppTextButtonEmphasis.accent,
              onPressed: () => _closeAndRun(context, () {
                router?.push(AppPaths.imageSearch(mobile: true));
              }),
            ),
          AppTextButton(
            label: l10n.featureGuideDocsAction,
            size: AppTextButtonSize.small,
            onPressed: () => openWikiGuide(context, ref, 'manual/image-search'),
          ),
        ],
      ),
      _FeatureGuideCardData(
        cardKey: const Key('feature-guide-card-moments'),
        icon: Icons.auto_awesome_motion_outlined,
        title: l10n.featureGuideCardMomentsTitle,
        description: l10n.featureGuideCardMomentsDesc,
        actions: <Widget>[
          AppTextButton(
            label: l10n.featureGuideActionOpenMoments,
            size: AppTextButtonSize.small,
            emphasis: AppTextButtonEmphasis.accent,
            onPressed: () {
              if (mobile) {
                _goMobileOverviewTab(context, kMobileOverviewTabMoments);
              } else {
                _closeAndRun(context, () => router?.go(desktopMomentsPath));
              }
            },
          ),
          AppTextButton(
            label: l10n.featureGuideDocsAction,
            size: AppTextButtonSize.small,
            onPressed: () => openWikiGuide(context, ref, 'manual/collections'),
          ),
        ],
      ),
      _FeatureGuideCardData(
        cardKey: const Key('feature-guide-card-clips'),
        icon: Icons.content_cut_rounded,
        title: l10n.featureGuideCardClipsTitle,
        description: l10n.featureGuideCardClipsDesc,
        actions: <Widget>[
          AppTextButton(
            label: l10n.featureGuideActionOpenClips,
            size: AppTextButtonSize.small,
            emphasis: AppTextButtonEmphasis.accent,
            onPressed: () {
              if (mobile) {
                _goMobileOverviewTab(context, kMobileOverviewTabClips);
              } else {
                _closeAndRun(context, () => router?.go(desktopClipsPath));
              }
            },
          ),
          AppTextButton(
            label: l10n.featureGuideDocsAction,
            size: AppTextButtonSize.small,
            onPressed: () => openWikiGuide(context, ref, 'manual/collections'),
          ),
        ],
      ),
      _FeatureGuideCardData(
        cardKey: const Key('feature-guide-card-subscriptions'),
        icon: Icons.bookmark_added_outlined,
        title: l10n.featureGuideCardSubscriptionsTitle,
        description: l10n.featureGuideCardSubscriptionsDesc,
        actions: <Widget>[
          AppTextButton(
            label: l10n.featureGuideActionOpenSubscriptions,
            size: AppTextButtonSize.small,
            emphasis: AppTextButtonEmphasis.accent,
            onPressed: () => _closeAndRun(context, () {
              if (mobile) {
                router?.push(mobileMovieSubscriptionsPath);
              } else {
                router?.go(AppPaths.downloadSubscriptions());
              }
            }),
          ),
          AppTextButton(
            label: l10n.subscriptionConfigureSelectionPolicyAction,
            size: AppTextButtonSize.small,
            onPressed: () {
              if (mobile) {
                _closeAndRun(context, () {
                  router?.push(mobileSettingsDownloadSelectionPath);
                });
              } else {
                _goDesktopConfigurationTab(
                  context,
                  'configuration-tab-download-selection',
                );
              }
            },
          ),
          AppTextButton(
            label: l10n.featureGuideDocsAction,
            size: AppTextButtonSize.small,
            onPressed: () =>
                openWikiGuide(context, ref, 'manual/subscriptions'),
          ),
        ],
      ),
      _FeatureGuideCardData(
        cardKey: const Key('feature-guide-card-playlists'),
        icon: Icons.playlist_play_rounded,
        title: l10n.featureGuideCardPlaylistsTitle,
        description: l10n.featureGuideCardPlaylistsDesc,
        actions: <Widget>[
          AppTextButton(
            label: l10n.featureGuideActionOpenPlaylists,
            size: AppTextButtonSize.small,
            emphasis: AppTextButtonEmphasis.accent,
            onPressed: () {
              if (mobile) {
                _goMobileOverviewTab(context, kMobileOverviewTabPlaylists);
              } else {
                _closeAndRun(context, () => router?.go(desktopPlaylistsPath));
              }
            },
          ),
          AppTextButton(
            label: l10n.featureGuideDocsAction,
            size: AppTextButtonSize.small,
            onPressed: () => openWikiGuide(context, ref, 'manual/collections'),
          ),
        ],
      ),
      _FeatureGuideCardData(
        cardKey: const Key('feature-guide-card-ratings'),
        icon: Icons.tune_rounded,
        title: l10n.featureGuideCardRatingsTitle,
        description: l10n.featureGuideCardRatingsDesc,
        actions: <Widget>[
          AppTextButton(
            label: l10n.moviePageDimensionManage,
            size: AppTextButtonSize.small,
            emphasis: AppTextButtonEmphasis.accent,
            onPressed: () => _closeAndRun(context, () {
              showRatingDimensionsDialog(hostContext);
            }),
          ),
          AppTextButton(
            label: l10n.featureGuideActionOpenRatings,
            size: AppTextButtonSize.small,
            onPressed: () => _closeAndRun(context, () {
              if (mobile) {
                router?.push(mobileRatingsPath);
              } else {
                router?.go(desktopRatingsPath);
              }
            }),
          ),
        ],
      ),
      _FeatureGuideCardData(
        cardKey: const Key('feature-guide-card-videos'),
        icon: Icons.video_library_outlined,
        title: l10n.featureGuideCardVideosTitle,
        description: l10n.featureGuideCardVideosDesc,
        actions: <Widget>[
          AppTextButton(
            label: l10n.featureGuideActionOpenVideos,
            size: AppTextButtonSize.small,
            emphasis: AppTextButtonEmphasis.accent,
            onPressed: () => _closeAndRun(context, () {
              router?.go(mobile ? mobilePornboxPath : desktopVideosPath);
            }),
          ),
          AppTextButton(
            label: l10n.featureGuideDocsAction,
            size: AppTextButtonSize.small,
            onPressed: () => openWikiGuide(context, ref, 'guide/videos'),
          ),
        ],
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(right: mobile ? 0 : spacing.xl + spacing.md),
          child: Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.featureGuideDialogTitle,
                    style: context.appText.title,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    l10n.featureGuideDialogSubtitle,
                    style: context.appText.bodySoft,
                  ),
                ],
              ),
              AppTextButton(
                key: const Key('feature-guide-full-wiki-button'),
                icon: Icon(Icons.menu_book_outlined, size: tokens.iconSizeXs),
                label: l10n.featureGuideFullWikiAction,
                size: AppTextButtonSize.small,
                emphasis: AppTextButtonEmphasis.accent,
                onPressed: () => openWikiGuide(context, ref, 'manual/'),
              ),
            ],
          ),
        ),
        SizedBox(height: spacing.md),
        Flexible(
          child: SingleChildScrollView(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final twoColumns = constraints.maxWidth >= 640;
                if (!twoColumns) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (
                        var index = 0;
                        index < cards.length;
                        index++
                      ) ...<Widget>[
                        if (index > 0) SizedBox(height: spacing.md),
                        _FeatureGuideCard(data: cards[index]),
                      ],
                    ],
                  );
                }

                final rows = <Widget>[];
                for (var index = 0; index < cards.length; index += 2) {
                  final hasSecond = index + 1 < cards.length;
                  rows.add(
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: _FeatureGuideCard(data: cards[index])),
                        SizedBox(width: spacing.md),
                        Expanded(
                          child: hasSecond
                              ? _FeatureGuideCard(data: cards[index + 1])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (
                      var index = 0;
                      index < rows.length;
                      index++
                    ) ...<Widget>[
                      if (index > 0) SizedBox(height: spacing.md),
                      rows[index],
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _FeatureGuideCardData {
  const _FeatureGuideCardData({
    required this.cardKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.actions,
    this.badgeLabel,
    this.badgeTone = AppBadgeTone.neutral,
  });

  final Key cardKey;
  final IconData icon;
  final String title;
  final String description;
  final List<Widget> actions;
  final String? badgeLabel;
  final AppBadgeTone badgeTone;
}

class _FeatureGuideCard extends StatelessWidget {
  const _FeatureGuideCard({required this.data});

  final _FeatureGuideCardData data;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final tokens = context.appComponentTokens;
    final primary = Theme.of(context).colorScheme.primary;

    return AppContentCard(
      key: data.cardKey,
      backgroundColor: colors.noticeSurface,
      borderColor: colors.borderSubtle,
      borderRadius: context.appRadius.mdBorder,
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.selectionSurface,
                  borderRadius: context.appRadius.smBorder,
                ),
                child: Padding(
                  padding: EdgeInsets.all(spacing.xs),
                  child: Icon(data.icon, size: tokens.iconSizeSm, color: primary),
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Wrap(
                  spacing: spacing.xs,
                  runSpacing: spacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(data.title, style: context.appText.bodyBold),
                    if (data.badgeLabel case final badgeLabel?)
                      AppBadge(
                        label: badgeLabel,
                        tone: data.badgeTone,
                        size: AppBadgeSize.compact,
                      ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Text(data.description, style: context.appText.captionMuted),
          SizedBox(height: spacing.sm),
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: data.actions,
          ),
        ],
      ),
    );
  }
}
