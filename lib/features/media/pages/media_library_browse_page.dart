import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/media/providers/media_library_browse_provider.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/widgets/settings_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_segmented_control.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/badges/app_media_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_grid.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_bottom_safe_area_sliver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';

/// 左侧「浏览 → 媒体库」总览卡片墙（桌面 / 移动双端共用）。
class MediaLibraryBrowsePage extends ConsumerStatefulWidget {
  const MediaLibraryBrowsePage({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<MediaLibraryBrowsePage> createState() =>
      _MediaLibraryBrowsePageState();
}

class _MediaLibraryBrowsePageState
    extends ConsumerState<MediaLibraryBrowsePage> {
  String _modeFilter = 'all';
  Timer? _scanPollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref.read(mediaLibraryOverviewListProvider).value;
      if (current != null) {
        _syncScanPolling(current.any((lib) => lib.isScanning));
      }
    });
  }

  @override
  void dispose() {
    _scanPollTimer?.cancel();
    super.dispose();
  }

  void _syncScanPolling(bool anyScanning) {
    if (anyScanning) {
      _scanPollTimer ??= Timer.periodic(const Duration(seconds: 3), (_) {
        if (!mounted) return;
        ref.invalidate(mediaLibraryOverviewListProvider);
      });
    } else {
      _scanPollTimer?.cancel();
      _scanPollTimer = null;
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(mediaLibraryOverviewListProvider);
    await ref.read(mediaLibraryOverviewListProvider.future);
  }

  Future<void> _scanLibrary(MediaLibraryDto library) async {
    final l10n = AppLocalizations.of(context);
    try {
      final accepted = await ref
          .read(mediaLibrariesProvider.notifier)
          .triggerScan(library.id);
      if (!mounted) return;
      showToast(
        l10n.mediaLibraryScanStarted(accepted.taskRunId),
        tone: AppToastTone.success,
      );
      ref.invalidate(mediaLibraryOverviewListProvider);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.mediaLibraryScanFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  Future<void> _scanAll(List<MediaLibraryDto> libraries) async {
    for (final lib in libraries.where((l) => l.isExternalScan)) {
      await _scanLibrary(lib);
    }
  }

  void _openManage() {
    if (widget.mobile) {
      context.push(mobileSettingsMediaLibrariesPath);
    } else {
      context.go(AppPaths.desktopConfiguration(tab: 'media-libraries'));
    }
  }

  List<AppSegmentedItem<String>> _modeItems(
    AppLocalizations l10n,
  ) => <AppSegmentedItem<String>>[
    AppSegmentedItem<String>(value: 'all', label: l10n.libraryBrowseFilterAll),
    AppSegmentedItem<String>(
      value: 'external_scan',
      label: l10n.libraryBrowseFilterScan,
    ),
    AppSegmentedItem<String>(
      value: 'managed',
      label: l10n.libraryBrowseFilterManaged,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    ref.listen<AsyncValue<List<MediaLibraryDto>>>(
      mediaLibraryOverviewListProvider,
      (_, next) {
        final nextLibs = next.value;
        if (nextLibs != null) {
          _syncScanPolling(nextLibs.any((lib) => lib.isScanning));
        }
      },
    );
    final asyncLibraries = ref.watch(mediaLibraryOverviewListProvider);
    final libraries = asyncLibraries.value;
    final isLoading = asyncLibraries.isLoading && libraries == null;

    final visible = libraries == null
        ? mediaLibraryPlaceholders(count: widget.mobile ? 4 : 6)
        : (_modeFilter == 'all'
              ? libraries
              : libraries
                    .where((lib) => lib.libraryMode == _modeFilter)
                    .toList());
    final hasExternalScan =
        libraries?.any((lib) => lib.isExternalScan) ?? false;
    final countLabel = libraries != null
        ? l10n.storageConnectionLibraryCount(visible.length)
        : null;
    final errorMessage = asyncLibraries.hasError && libraries == null
        ? apiErrorMessage(
            asyncLibraries.error!,
            fallback: l10n.mediaLibraryLoadFailedFallback,
            l10n: l10n,
          )
        : null;

    final header = widget.mobile
        ? _buildMobileHeader(
            l10n: l10n,
            spacing: spacing,
            countLabel: countLabel,
            hasExternalScan: hasExternalScan,
            libraries: libraries,
          )
        : _buildDesktopHeader(
            l10n: l10n,
            countLabel: countLabel,
            hasExternalScan: hasExternalScan,
            libraries: libraries,
          );

    final slivers = <Widget>[
      AppSkeletonizer.sliver(
        enabled: isLoading,
        child: AppAdaptiveCardSliver<MediaLibraryDto>(
          items: visible,
          errorMessage: errorMessage,
          onErrorRetry: _refresh,
          emptyMessage: l10n.libraryBrowseEmpty,
          childAspectRatio: 16 / 9,
          itemBuilder: (context, lib, index) => _LibraryOverviewCard(
            library: lib,
            onTap: isLoading
                ? null
                : () => context.push(
                    AppPaths.mediaLibraryDetail(lib.id, mobile: widget.mobile),
                  ),
            onScan: (!isLoading && lib.isExternalScan)
                ? () => _scanLibrary(lib)
                : null,
          ),
        ),
      ),
      ...bottomSafeAreaSliver(context),
    ];

    final scrollView = widget.mobile
        ? AppAdaptiveRefreshScrollView(
            onRefresh: _refresh,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: slivers,
          )
        : CustomScrollView(slivers: slivers);

    return AppPageRefreshScope(
      onRefresh: _refresh,
      child: AppFixedHeaderLayout(
        header: header,
        headerBottomSpacing: widget.mobile ? spacing.md : spacing.lg,
        child: scrollView,
      ),
    );
  }

  Widget _buildDesktopHeader({
    required AppLocalizations l10n,
    required String? countLabel,
    required bool hasExternalScan,
    required List<MediaLibraryDto>? libraries,
  }) {
    return AppGlassListHeader(
      leading: AppGlassSegmentedStrip<String>(
        items: _modeItems(l10n),
        selected: _modeFilter,
        onChanged: (next) => setState(() => _modeFilter = next),
      ),
      trailingMeta: countLabel == null
          ? null
          : AppGlassHeaderMetaText(label: countLabel),
      trailing: AppGlassHeaderGroup(
        children: <Widget>[
          if (hasExternalScan && libraries != null)
            AppGlassHeaderButton(
              icon: Icons.refresh_rounded,
              label: l10n.mediaLibraryScanAllAction,
              onTap: () => _scanAll(libraries),
            ),
          AppGlassHeaderButton(
            icon: Icons.settings_outlined,
            label: l10n.libraryBrowseManageAction,
            onTap: _openManage,
          ),
        ],
      ),
    );
  }

  Widget _buildMobileHeader({
    required AppLocalizations l10n,
    required AppSpacing spacing,
    required String? countLabel,
    required bool hasExternalScan,
    required List<MediaLibraryDto>? libraries,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppMobileListHeader(
          leading: countLabel == null
              ? null
              : AppMobileHeaderText(countLabel: countLabel),
          actions: <Widget>[
            if (hasExternalScan && libraries != null)
              AppGlassIconButton(
                icon: Icons.refresh_rounded,
                tooltip: l10n.mediaLibraryScanAllAction,
                onPressed: () => _scanAll(libraries),
              ),
            AppGlassIconButton(
              icon: Icons.settings_outlined,
              tooltip: l10n.libraryBrowseManageAction,
              onPressed: _openManage,
            ),
          ],
        ),
        SizedBox(height: spacing.sm),
        AppSegmentedControl<String>(
          layout: AppSegmentedLayout.auto,
          items: _modeItems(l10n),
          selected: _modeFilter,
          onChanged: (next) => setState(() => _modeFilter = next),
        ),
      ],
    );
  }
}

class _LibraryOverviewCard extends StatelessWidget {
  const _LibraryOverviewCard({required this.library, this.onTap, this.onScan});

  final MediaLibraryDto library;
  final VoidCallback? onTap;
  final VoidCallback? onScan;

  String _modeLabel(AppLocalizations l10n) {
    if (library.isJavScan) {
      return '${l10n.mediaLibraryModeExternalScan} · ${l10n.mediaLibraryContentKindJav}';
    }
    if (library.isVideoScan) {
      return '${l10n.mediaLibraryModeExternalScan} · ${l10n.mediaLibraryContentKindVideo}';
    }
    return l10n.mediaLibraryModeManaged;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    final card = AppCoverCard(
      cover: _CoverCollage(covers: library.previewCovers),
      overlays: <Widget>[
        Positioned(
          left: spacing.xs,
          top: spacing.xs,
          child: AppMediaBadge(label: _modeLabel(l10n)),
        ),
        if ((library.unmatchedCount ?? 0) > 0)
          Positioned(
            right: spacing.xs,
            top: spacing.xs,
            child: AppMediaBadge(
              label: l10n.libraryBrowseUnmatchedBadge(library.unmatchedCount!),
            ),
          ),
        Positioned(
          left: spacing.xs,
          right: spacing.xs,
          bottom: spacing.xs,
          child: _buildInfoBar(context, l10n),
        ),
      ],
    );

    if (onTap == null) return card;
    return AppInteractiveSurface(
      onTap: onTap,
      focusRingRadius: context.appRadius.lgBorder,
      child: card,
    );
  }

  Widget _buildInfoBar(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final onMedia = context.appTextPalette.onMedia;
    final subtitleParts = <String>[
      library.connectionName.isNotEmpty
          ? library.connectionName
          : library.providerKey,
      l10n.libraryBrowseItemCount(library.itemCount ?? 0),
      if (library.isScanning) l10n.mediaLibraryScanningBadge,
    ];
    final padding = EdgeInsets.symmetric(
      horizontal: spacing.sm,
      vertical: spacing.xs,
    );
    final content = Row(
      children: <Widget>[
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                library.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: onMedia,
                ),
              ),
              Text(
                subtitleParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.appText.micro.copyWith(
                  color: onMedia.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
        if (onScan != null) ...[
          SizedBox(width: spacing.xs),
          AppIconButton(
            tooltip: l10n.mediaLibraryScanNowAction,
            semanticLabel: l10n.mediaLibraryScanNowAction,
            size: AppIconButtonSize.mini,
            iconColor: library.isScanning
                ? onMedia.withValues(alpha: 0.45)
                : onMedia,
            borderRadius: context.appRadius.pillBorder,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: library.isScanning ? null : onScan,
          ),
        ],
      ],
    );

    return AppSurface(
      borderRadius: context.appRadius.mdBorder,
      padding: padding,
      role: AppSurfaceRole.mediaOverlay,
      child: content,
    );
  }
}

class _CoverCollage extends StatelessWidget {
  const _CoverCollage({required this.covers});

  final List<String> covers;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    if (covers.isEmpty) {
      return ColoredBox(color: colors.surfaceMuted);
    }
    if (covers.length < 4) {
      return MaskedImage(url: covers.first, fit: BoxFit.cover);
    }
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: MaskedImage(url: covers[0], fit: BoxFit.cover),
              ),
              Expanded(
                child: MaskedImage(url: covers[1], fit: BoxFit.cover),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: MaskedImage(url: covers[2], fit: BoxFit.cover),
              ),
              Expanded(
                child: MaskedImage(url: covers[3], fit: BoxFit.cover),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
