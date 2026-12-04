import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_mutation_events_provider.dart';
import 'package:sakuramedia/features/playlists/providers/playlists_overview_provider.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_banner_card.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_dialogs.dart';
import 'package:sakuramedia/features/playlists/widgets/smart_playlist_editor.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_skeleton.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_section_header.dart';
import 'package:skeletonizer/skeletonizer.dart';

class DesktopPlaylistsPage extends ConsumerStatefulWidget {
  const DesktopPlaylistsPage({super.key});

  @override
  ConsumerState<DesktopPlaylistsPage> createState() =>
      _DesktopPlaylistsPageState();
}

class _DesktopPlaylistsPageState extends ConsumerState<DesktopPlaylistsPage> {
  int? _hoveredPlaylistId;
  late final PlaylistsOverviewScope _scope;

  @override
  void initState() {
    super.initState();
    _scope = PlaylistsOverviewScope(
      orderScopeKey: ref.read(sessionStoreProvider).baseUrl,
    );
  }

  void _setHoveredPlaylistId(int? playlistId) {
    if (_hoveredPlaylistId == playlistId) return;
    setState(() => _hoveredPlaylistId = playlistId);
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(
      playlistsOverviewProvider(_scope).select(selectPlaylistsOverview),
    );
    final l10n = AppLocalizations.of(context);
    Future<void> refresh() =>
        ref.read(playlistsOverviewProvider(_scope).notifier).refresh();

    final Widget body;
    if (overview.isLoading) {
      body = _buildLoadingState(context);
    } else if (overview.error case final error?) {
      body = AppErrorState(
        title: l10n.playlistLoadFailed,
        message: apiErrorMessage(
          error,
          fallback: l10n.playlistLoadFailed,
          l10n: l10n,
        ),
        onRetry: refresh,
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: context.appSpacing.sm,
        children: [
          AppGlassListHeader(
            trailingMeta: AppGlassHeaderMetaText(
              label: l10n.playlistCountBadge(overview.playlists.length),
            ),
            trailing: AppGlassHeaderGroup(
              children: [
                AppGlassHeaderButton(
                  icon: Icons.add_rounded,
                  label: l10n.playlistCreateTooltip,
                  onTap: _openCreateDialog,
                ),
              ],
            ),
          ),
          Expanded(child: _buildPlaylistsList(context, overview.playlists)),
        ],
      );
    }

    return AppPageRefreshScope(onRefresh: refresh, child: body);
  }

  Widget _buildPlaylistsList(
    BuildContext context,
    List<PlaylistDto> playlists,
  ) {
    final l10n = AppLocalizations.of(context);
    if (playlists.isEmpty) {
      return CustomPlaylistEmptyGuide(
        title: l10n.playlistEmpty,
        compact: false,
        onCreateCustom: () => _createPlaylistByKind(PlaylistKind.custom),
        onCreateSmart: () => _createPlaylistByKind(PlaylistKind.smart),
      );
    }
    final systemPlaylists = [
      for (final playlist in playlists)
        if (playlist.isSystem) playlist,
    ];
    final customPlaylists = [
      for (final playlist in playlists)
        if (!playlist.isSystem) playlist,
    ];
    final spacing = context.appSpacing;

    return CustomScrollView(
      slivers: [
        if (systemPlaylists.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: AppSectionHeader(
              title: l10n.playlistSectionSystem,
              trailingText: l10n.playlistCountBadge(systemPlaylists.length),
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
          SliverList.builder(
            itemCount: systemPlaylists.length,
            itemBuilder: (context, index) {
              final playlist = systemPlaylists[index];
              return Padding(
                key: ValueKey<int>(playlist.id),
                padding: EdgeInsets.only(bottom: spacing.sm),
                child: _buildBanner(context, playlist),
              );
            },
          ),
        ],
        if (systemPlaylists.isNotEmpty)
          SliverToBoxAdapter(child: SizedBox(height: spacing.xl)),
        SliverToBoxAdapter(
          child: AppSectionHeader(
            title: l10n.playlistSectionMine,
            trailingText: l10n.playlistCountBadge(customPlaylists.length),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
        if (customPlaylists.isEmpty)
          SliverToBoxAdapter(
            child: CustomPlaylistEmptyGuide(
              onCreateCustom: () => _createPlaylistByKind(PlaylistKind.custom),
              onCreateSmart: () => _createPlaylistByKind(PlaylistKind.smart),
            ),
          )
        else
          SliverReorderableList(
            itemCount: customPlaylists.length,
            onReorderItem: (oldIndex, newIndex) => ref
                .read(playlistsOverviewProvider(_scope).notifier)
                .reorderCustomPlaylists(oldIndex, newIndex),
            itemBuilder: (context, index) =>
                _buildCustomItem(context, customPlaylists, index),
          ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
      ],
    );
  }

  Widget _buildBanner(BuildContext context, PlaylistDto playlist) {
    return Consumer(
      builder: (context, ref, _) {
        final coverImageUrl = ref.watch(
          playlistsOverviewProvider(
            _scope,
          ).select((async) => async.value?.coverUrlFor(playlist.id)),
        );
        return PlaylistBannerCard(
          title: playlist.name,
          coverImageUrl: coverImageUrl,
          badgeLabel: playlist.isSmart
              ? AppLocalizations.of(context).playlistSmartBadge
              : null,
          onTap: () => context.push(
            AppPaths.playlistDetail(playlist.id),
            extra: desktopPlaylistsPath,
          ),
        );
      },
    );
  }

  Widget _buildCustomItem(
    BuildContext context,
    List<PlaylistDto> customPlaylists,
    int index,
  ) {
    final playlist = customPlaylists[index];
    final isHovered = _hoveredPlaylistId == playlist.id;
    return Padding(
      key: ValueKey<int>(playlist.id),
      padding: EdgeInsets.only(bottom: context.appSpacing.sm),
      child: MouseRegion(
        onEnter: (_) => _setHoveredPlaylistId(playlist.id),
        onExit: (_) {
          if (_hoveredPlaylistId == playlist.id) _setHoveredPlaylistId(null);
        },
        child: Stack(
          children: [
            _buildBanner(context, playlist),
            if (customPlaylists.length > 1 && isHovered)
              Positioned(
                right: context.appSpacing.sm,
                top: 0,
                bottom: 0,
                child: Center(
                  child: ReorderableDragStartListener(
                    index: index,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.appColors.surfaceCard.withValues(
                            alpha: 0.92,
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.appColors.borderSubtle,
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(context.appSpacing.xs),
                          child: Icon(
                            Icons.unfold_more_rounded,
                            size: context.appComponentTokens.iconSizeMd,
                            color: context.appTextPalette.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    final spacing = context.appSpacing;
    return AppSkeletonizer(
      enabled: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.sm,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: AppSkeletonBlock(
              width: appCompactIconButtonSize,
              height: appCompactIconButtonSize,
              radius: context.appRadius.smBorder,
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: 6,
              separatorBuilder: (_, _) => SizedBox(height: spacing.sm),
              itemBuilder: (_, _) => PlaylistBannerCard(
                title: BoneMock.words(2),
                coverImageUrl: null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCreateDialog() async {
    final kind = await showPlaylistTypeChooser(context);
    if (!mounted || kind == null) return;
    await _createPlaylistByKind(kind);
  }

  Future<void> _createPlaylistByKind(String kind) async {
    final playlist = kind == PlaylistKind.smart
        ? await showSmartPlaylistEditor(context)
        : await showPlaylistEditor(context);
    if (!mounted || playlist == null) return;
    ref.read(playlistMutationEventsProvider.notifier).reportCreated(playlist);
    final l10n = AppLocalizations.of(context);
    showToast(
      kind == PlaylistKind.smart
          ? l10n.smartPlaylistCreatedToast
          : l10n.playlistCreatedToast,
      tone: AppToastTone.success,
    );
  }
}
