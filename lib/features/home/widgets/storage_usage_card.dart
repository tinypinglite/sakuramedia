import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/widgets/activity_placeholders.dart';
import 'package:sakuramedia/features/home/providers/overview_system_info_provider.dart';
import 'package:sakuramedia/features/home/widgets/overview_surface.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

/// 存储分布卡：各媒体库的文件数，以及存储端的占用构成。
class StorageUsageCard extends StatelessWidget {
  const StorageUsageCard({
    super.key,
    required this.libraries,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.embedded = false,
  });

  final List<MediaLibraryUsageDto>? libraries;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final libraryCount = libraries?.length;
    return AppContentCard(
      key: const Key('overview-storage-usage-card'),
      title: l10n.overviewStorageDistribution,
      padding: embedded ? EdgeInsets.zero : null,
      backgroundColor: embedded ? Colors.transparent : null,
      borderColor: embedded ? Colors.transparent : null,
      titleStyle: context.appText.subtitle,
      headerLeading: const OverviewCardIcon(icon: Icons.storage_rounded),
      headerTrailing: libraryCount == null || libraryCount == 0
          ? null
          : Text(
              l10n.overviewLibraryCount(formatAppCount(libraryCount)),
              style: context.appText.microSoft,
            ),
      headerBottomSpacing: context.appSpacing.md,
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (isLoading && libraries == null) {
      return AppSkeletonizer(
        enabled: true,
        child: _buildLoaded(context, mediaLibraryUsagePlaceholders()),
      );
    }
    if (errorMessage != null) {
      return OverviewCardErrorRow(
        message: errorMessage!,
        onRetry: onRetry,
        retryKey: const Key('overview-storage-usage-retry-button'),
      );
    }
    final items = libraries ?? const <MediaLibraryUsageDto>[];
    if (items.isEmpty) {
      return Text(
        AppLocalizations.of(context).overviewNoMediaLibraries,
        style: context.appText.captionMuted,
      );
    }
    return _buildLoaded(context, items);
  }

  Widget _buildLoaded(BuildContext context, List<MediaLibraryUsageDto> items) {
    final totalBytes = items.fold<int>(
      0,
      (sum, library) => sum + library.totalSizeBytes,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: context.appSpacing.xxxl * 5),
      child: ScrollbarTheme(
        data: ScrollbarTheme.of(context).copyWith(
          thumbColor: WidgetStatePropertyAll(context.appColors.borderStrong),
          thickness: WidgetStatePropertyAll(context.appSpacing.xs),
          radius: Radius.circular(context.appSpacing.xs / 2),
        ),
        child: Scrollbar(
          child: SingleChildScrollView(
            key: const Key('overview-storage-usage-scroll'),
            primary: false,
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var index = 0; index < items.length; index++) ...<Widget>[
                  if (index > 0) SizedBox(height: context.appSpacing.lg),
                  _buildLibraryRow(
                    context,
                    items[index],
                    ratio: totalBytes <= 0
                        ? 0
                        : items[index].totalSizeBytes / totalBytes,
                    breakdown: storageUsageBreakdown(items[index]),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLibraryRow(
    BuildContext context,
    MediaLibraryUsageDto library, {
    required double ratio,
    required StorageUsageBreakdown? breakdown,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final segments = breakdown == null
        ? null
        : <({String name, String label, Color color, int bytes})>[
            (
              name: 'sakura',
              label: 'Sakura',
              color: Theme.of(context).colorScheme.primary,
              bytes: breakdown.sakuraBytes,
            ),
            (
              name: 'other',
              label: l10n.overviewOther,
              color: context.appTextPalette.muted,
              bytes: breakdown.otherBytes,
            ),
            (
              name: 'free',
              label: l10n.overviewFree,
              color: context.appColors.borderSubtle,
              bytes: breakdown.freeBytes,
            ),
          ];

    return Column(
      key: Key('overview-storage-library-${library.libraryId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Expanded(
              child: Text(
                library.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.bodyMid,
              ),
            ),
            SizedBox(width: spacing.md),
            Text(
              breakdown == null
                  ? l10n.overviewFilesAndSize(
                      formatAppCount(library.fileCount),
                      formatFileSize(library.totalSizeBytes),
                    )
                  : l10n.overviewFiles(formatAppCount(library.fileCount)),
              style: context.appText.caption,
            ),
          ],
        ),
        SizedBox(height: spacing.sm),
        ClipRRect(
          key: Key('overview-storage-bar-${library.libraryId}'),
          borderRadius: context.appRadius.pillBorder,
          child: SizedBox(
            height: 6,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                ColoredBox(color: context.appColors.surfaceMuted),
                if (segments == null)
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ratio.clamp(0, 1),
                    child: ColoredBox(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final segment in segments)
                        if (segment.bytes > 0)
                          Expanded(
                            flex: segment.bytes,
                            child: ColoredBox(
                              key: Key(
                                'overview-storage-segment-${segment.name}-${library.libraryId}',
                              ),
                              color: segment.color,
                            ),
                          ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (segments != null) ...<Widget>[
          SizedBox(height: spacing.sm),
          Wrap(
            spacing: spacing.md,
            runSpacing: spacing.xs,
            children: <Widget>[
              for (final segment in segments)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: segment.color,
                        borderRadius: context.appRadius.xsBorder,
                      ),
                    ),
                    SizedBox(width: spacing.xs),
                    Text(
                      '${segment.label} ${formatFileSize(segment.bytes)}',
                      style: context.appText.micro,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}
