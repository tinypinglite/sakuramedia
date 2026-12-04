import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/feature_empty_guide.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 新建或编辑播放列表；[playlist] 为空表示新建。
Future<PlaylistDto?> showPlaylistEditor(
  BuildContext context, {
  PlaylistDto? playlist,
  CollectionEditorPresentation presentation =
      CollectionEditorPresentation.dialog,
}) async {
  final l10n = AppLocalizations.of(context);
  final isEditing = playlist != null;
  final result = await showCollectionEditor<PlaylistDto>(
    context,
    config: CollectionEditorConfig<PlaylistDto>(
      presentation: presentation,
      copy: CollectionEditorCopy(
        title: isEditing ? l10n.playlistEditTitle : l10n.playlistCreateTitle,
        nameHint: l10n.playlistNameHint,
        descriptionHint: l10n.playlistDescriptionHint,
        nameRequiredMessage: l10n.playlistNameRequired,
        submitLabel: isEditing ? l10n.commonSave : l10n.playlistCreateAction,
        errorFallback: isEditing
            ? l10n.playlistUpdateFailed
            : l10n.playlistCreateFailed,
      ),
      initialName: playlist?.name ?? '',
      initialDescription: playlist?.description ?? '',
      onSubmit: (ref, name, description) {
        final api = ref.read(playlistsApiProvider);
        if (!isEditing) {
          return api.createPlaylist(name: name, description: description);
        }
        return api.updatePlaylist(
          playlistId: playlist.id,
          payload: UpdatePlaylistPayload(
            name: name.trim(),
            description: description.trim(),
          ),
        );
      },
    ),
  );
  if (result != null && isEditing && context.mounted) {
    showToast(
      AppLocalizations.of(context).playlistUpdatedToast,
      tone: AppToastTone.success,
    );
  }
  return result;
}

/// 新建播放列表前的类型选择：普通列表 / 智能列表。返回 null 表示放弃创建。
Future<String?> showPlaylistTypeChooser(BuildContext context) {
  return showAppAdaptiveModal<String>(
    context: context,
    desktopWidth: context.appLayoutTokens.dialogWidthSm,
    builder: (_) => const PlaylistTypeChooser(),
  );
}

class PlaylistTypeChooser extends StatelessWidget {
  const PlaylistTypeChooser({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: spacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.playlistCreateTitle, style: context.appText.subtitle),
          SizedBox(height: spacing.lg),
          _PlaylistTypeOption(
            icon: Icons.playlist_add_rounded,
            title: l10n.playlistTypeCustomTitle,
            description: l10n.playlistTypeCustomDescription,
            onTap: () => Navigator.of(context).pop(PlaylistKind.custom),
          ),
          SizedBox(height: spacing.sm),
          _PlaylistTypeOption(
            icon: Icons.auto_awesome_rounded,
            title: l10n.playlistTypeSmartTitle,
            description: l10n.playlistTypeSmartDescription,
            onTap: () => Navigator.of(context).pop(PlaylistKind.smart),
          ),
          SizedBox(height: spacing.lg),
        ],
      ),
    );
  }
}

class _PlaylistTypeOption extends StatelessWidget {
  const _PlaylistTypeOption({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final radius = context.appRadius.mdBorder;
    return AppInteractiveSurface(
      onTap: onTap,
      focusRingRadius: radius,
      child: Container(
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: context.appColors.surfaceMuted,
          borderRadius: radius,
          border: Border.all(color: context.appColors.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: tokens.iconSizeMd,
              color: context.appTextPalette.secondary,
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.appText.bodyMid),
                  SizedBox(height: spacing.xs),
                  Text(description, style: context.appText.caption),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: tokens.iconSizeMd,
              color: context.appTextPalette.muted,
            ),
          ],
        ),
      ),
    );
  }
}

enum PlaylistDetailActionType { edit, delete }

/// 播放列表详情横幅「···」菜单：编辑信息 / 删除播放列表。
Future<PlaylistDetailActionType?> showPlaylistDetailActionMenu({
  required BuildContext context,
  required PlaylistDto playlist,
  AppMenuPresentation presentation = AppMenuPresentation.popup,
  Offset position = Offset.zero,
}) {
  final isDrawer = presentation == AppMenuPresentation.bottomDrawer;
  final l10n = AppLocalizations.of(context);
  return showAppActionMenu<PlaylistDetailActionType>(
    context: context,
    globalPosition: position,
    presentation: presentation,
    title: isDrawer ? l10n.playlistActionsTooltip : null,
    items: <AppMenuItem<PlaylistDetailActionType>>[
      if (playlist.isMutable)
        AppMenuItem(
          value: PlaylistDetailActionType.edit,
          label: playlist.isSmart
              ? l10n.playlistEditSmartConditions
              : l10n.playlistEditInfo,
          icon: Icons.edit_outlined,
        ),
      if (playlist.isDeletable)
        AppMenuItem(
          value: PlaylistDetailActionType.delete,
          label: l10n.playlistDeleteTitle,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
          showDividerBefore: true,
        ),
    ],
  );
}

/// 缺少自定义片单时的双端引导卡：并排说明普通片单与智能片单并给出直达创建动作。
class CustomPlaylistEmptyGuide extends StatelessWidget {
  const CustomPlaylistEmptyGuide({
    super.key,
    required this.onCreateCustom,
    required this.onCreateSmart,
    this.title,
    this.compact = true,
  });

  final VoidCallback onCreateCustom;
  final VoidCallback onCreateSmart;
  final String? title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FeatureEmptyGuide(
      compact: compact,
      icon: Icons.auto_awesome_rounded,
      title: title ?? l10n.playlistCustomEmptyGuideTitle,
      description: l10n.playlistCustomEmptyGuideDescription,
      highlights: <String>[
        l10n.playlistGuidePoint(
          l10n.playlistTypeCustomTitle,
          l10n.playlistTypeCustomDescription,
        ),
        l10n.playlistGuidePoint(
          l10n.playlistTypeSmartTitle,
          l10n.playlistSmartRuleHighlight,
        ),
      ],
      actions: <Widget>[
        AppButton(
          label: l10n.playlistCreateCustomAction,
          icon: const Icon(Icons.playlist_add_rounded),
          size: compact ? AppButtonSize.small : AppButtonSize.medium,
          variant: AppButtonVariant.tonal,
          onPressed: onCreateCustom,
        ),
        AppButton(
          label: l10n.playlistCreateSmartAction,
          icon: const Icon(Icons.auto_awesome_rounded),
          size: compact ? AppButtonSize.small : AppButtonSize.medium,
          variant: AppButtonVariant.primary,
          onPressed: onCreateSmart,
        ),
      ],
    );
  }
}
