import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/providers/storage_connections_provider.dart';
import 'package:sakuramedia/features/shared/providers/provider_helpers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

/// 会话内关闭冷启动引导卡的状态；关闭后本会话不再重复展示。
final onboardingQuickstartDismissedProvider =
    NotifierProvider<OnboardingQuickstartDismissedNotifier, bool>(
      OnboardingQuickstartDismissedNotifier.new,
    );

class OnboardingQuickstartDismissedNotifier extends Notifier<bool> {
  @override
  bool build() {
    invalidateOnSessionChange(ref);
    return false;
  }

  void dismiss() => state = true;
}

/// 仅在引导卡真正挂载时触发 `/status` 查询，避免已有片库用户额外请求。
final onboardingQuickstartStatusProvider =
    FutureProvider.autoDispose<StatusDto?>((ref) async {
      try {
        return await ref.read(statusApiProvider).getStatus();
      } catch (_) {
        return null;
      }
    });

/// 冷启动四步上手引导卡：仅当首页「最近添加」与「最近订阅」均为空时展示。
/// 顺序：1. 建立存储连接 → 2. 创建媒体库 → 3. 检查组件健康 → 4. 在线搜索首部影片。
class OnboardingQuickstartCard extends ConsumerWidget {
  const OnboardingQuickstartCard({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final status = ref.watch(onboardingQuickstartStatusProvider).value;
    final connections = ref.watch(storageConnectionsProvider).value;
    final libraries = ref.watch(mediaLibrariesProvider).value;

    final connectionCount = connections?.length ?? 0;
    final libraryCount = libraries?.length ?? (status?.mediaLibraries.total ?? 0);
    final hasMediaLibrary = libraryCount > 0;
    final hasStorageConnection =
        connectionCount > 0 || (connections == null && hasMediaLibrary);
    final hasAnyMovies = (status?.movies.total ?? 0) > 0;

    final storageDescription = hasStorageConnection
        ? l10n.onboardingStepStorageDescReady(connectionCount)
        : l10n.onboardingStepStorageDescDefault;
    final storageRoute = mobile
        ? mobileSettingsStorageConnectionsPath
        : AppPaths.desktopConfiguration(tab: 'storage-connections');

    final libraryDescription = (status == null && libraries == null)
        ? l10n.onboardingStepLibraryDescDefault
        : !hasMediaLibrary && !hasStorageConnection
        ? l10n.onboardingStepLibraryDescNeedStorage
        : !hasMediaLibrary
        ? l10n.onboardingStepLibraryDescMissingLibrary
        : l10n.onboardingStepLibraryDescReadyToImport(libraryCount);
    final libraryRoute = hasMediaLibrary
        ? (mobile
              ? mobileMediaLibrariesBrowsePath
              : desktopMediaLibrariesBrowsePath)
        : (mobile
              ? mobileSettingsMediaLibrariesPath
              : AppPaths.desktopConfiguration(tab: 'media-libraries'));
    final diagnosticsRoute = mobile
        ? mobileSystemOverviewPath
        : desktopSystemDiagnosticsPath;

    void navigateTo(String route) {
      if (mobile) {
        context.push(route);
      } else {
        context.go(route);
      }
    }

    final steps = <_OnboardingStepData>[
      _OnboardingStepData(
        stepIndex: 1,
        title: l10n.onboardingStepStorageTitle,
        description: storageDescription,
        actionLabel: hasStorageConnection
            ? l10n.onboardingStepStorageActionManage
            : l10n.onboardingStepStorageActionCreate,
        completed: hasStorageConnection,
        onTap: () => navigateTo(storageRoute),
      ),
      _OnboardingStepData(
        stepIndex: 2,
        title: l10n.onboardingStepLibraryTitle,
        description: libraryDescription,
        actionLabel: hasMediaLibrary
            ? l10n.onboardingStepLibraryActionBrowse
            : l10n.onboardingStepLibraryActionConfigure,
        completed: hasMediaLibrary,
        onTap: () => navigateTo(libraryRoute),
      ),
      _OnboardingStepData(
        stepIndex: 3,
        title: l10n.onboardingStepDiagnosticsTitle,
        description: l10n.onboardingStepDiagnosticsDesc,
        actionLabel: l10n.onboardingStepDiagnosticsAction,
        completed: false,
        onTap: () => context.push(
          diagnosticsRoute,
          extra: mobile ? null : desktopOverviewPath,
        ),
      ),
      _OnboardingStepData(
        stepIndex: 4,
        title: l10n.onboardingStepSearchTitle,
        description: l10n.onboardingStepSearchDesc,
        actionLabel: l10n.onboardingStepSearchAction,
        completed: hasAnyMovies,
        onTap: () => context.push(
          AppPaths.search(useOnlineSearch: true, mobile: mobile),
          extra: mobile ? null : desktopOverviewPath,
        ),
      ),
    ];

    return AppContentCard(
      key: const Key('onboarding-quickstart-card'),
      padding: EdgeInsets.all(mobile ? spacing.md : spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      l10n.onboardingQuickstartTitle,
                      style: context.appText.title,
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      l10n.onboardingQuickstartSubtitle,
                      style: context.appText.captionMuted,
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.sm),
              AppIconButton(
                key: const Key('onboarding-quickstart-dismiss-button'),
                tooltip: l10n.onboardingQuickstartDismiss,
                semanticLabel: l10n.onboardingQuickstartDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  color: context.appTextPalette.secondary,
                ),
                onPressed: () => ref
                    .read(onboardingQuickstartDismissedProvider.notifier)
                    .dismiss(),
              ),
            ],
          ),
          SizedBox(height: mobile ? spacing.md : spacing.lg),
          LayoutBuilder(
            builder: (context, constraints) {
              Widget buildRow(List<_OnboardingStepData> rowSteps) =>
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (var i = 0; i < rowSteps.length; i++) ...<Widget>[
                          if (i > 0) SizedBox(width: spacing.md),
                          Expanded(
                            child: _OnboardingStepTile(
                              data: rowSteps[i],
                              completedLabel: l10n.onboardingStepCompletedBadge,
                              surfaceColor: colors.surfaceMuted,
                              borderColor: colors.borderSubtle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );

              if (!mobile && constraints.maxWidth >= 980) {
                return buildRow(steps);
              }
              if (!mobile && constraints.maxWidth >= 600) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    buildRow(steps.sublist(0, 2)),
                    SizedBox(height: spacing.md),
                    buildRow(steps.sublist(2)),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (var i = 0; i < steps.length; i++) ...<Widget>[
                    if (i > 0) SizedBox(height: spacing.sm),
                    _OnboardingStepTile(
                      data: steps[i],
                      completedLabel: l10n.onboardingStepCompletedBadge,
                      surfaceColor: colors.surfaceMuted,
                      borderColor: colors.borderSubtle,
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _OnboardingStepData {
  const _OnboardingStepData({
    required this.stepIndex,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.completed,
    required this.onTap,
  });

  final int stepIndex;
  final String title;
  final String description;
  final String actionLabel;
  final bool completed;
  final VoidCallback onTap;
}

class _OnboardingStepTile extends StatelessWidget {
  const _OnboardingStepTile({
    required this.data,
    required this.completedLabel,
    required this.surfaceColor,
    required this.borderColor,
  });

  final _OnboardingStepData data;
  final String completedLabel;
  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final palette = context.appTextPalette;
    final tokens = context.appComponentTokens;
    final primary = Theme.of(context).colorScheme.primary;

    return DecoratedBox(
      key: Key('onboarding-quickstart-step-${data.stepIndex}'),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: context.appRadius.mdBorder,
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: data.completed
                            ? colors.successSurface
                            : colors.selectionSurface,
                        borderRadius: context.appRadius.pillBorder,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: spacing.sm,
                          vertical: spacing.xs / 2,
                        ),
                        child: Text(
                          data.completed ? completedLabel : '${data.stepIndex}',
                          style: context.appText.micro.copyWith(
                            color: data.completed ? palette.success : primary,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Text(
                        data.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.appText.bodyBold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: spacing.sm),
                Text(
                  data.description,
                  style: context.appText.captionMuted,
                ),
              ],
            ),
            SizedBox(height: spacing.md),
            AppButton(
              key: Key('onboarding-quickstart-action-${data.stepIndex}'),
              label: data.actionLabel,
              size: AppButtonSize.small,
              variant: data.completed
                  ? AppButtonVariant.secondary
                  : AppButtonVariant.tonal,
              trailingIcon: Icon(
                Icons.arrow_forward_rounded,
                size: tokens.iconSizeXs,
              ),
              onPressed: data.onTap,
            ),
          ],
        ),
      ),
    );
  }
}
