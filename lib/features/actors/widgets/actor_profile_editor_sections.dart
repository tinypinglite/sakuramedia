import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/shared/providers/file_picker_with_bytes.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_mask.dart';

/// 演员资料编辑弹窗的别名编辑区块：已添加别名胶囊（设为主名 / 移除）+ 快捷输入框。
class ActorProfileAliasEditorSection extends StatelessWidget {
  const ActorProfileAliasEditorSection({
    super.key,
    required this.aliases,
    required this.inputController,
    required this.isSubmitting,
    required this.onAddFromInput,
    required this.onPromoteAlias,
    required this.onRemoveAlias,
  });

  final List<String> aliases;
  final TextEditingController inputController;
  final bool isSubmitting;
  final VoidCallback onAddFromInput;
  final ValueChanged<String> onPromoteAlias;
  final ValueChanged<String> onRemoveAlias;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.actorProfileAliasesLabel, style: context.appText.captionMid),
        if (aliases.isNotEmpty) ...[
          SizedBox(height: spacing.sm),
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: [
              for (final alias in aliases)
                AppPill.custom(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          alias,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.appText.caption,
                        ),
                      ),
                      SizedBox(width: spacing.xs),
                      Semantics(
                        button: true,
                        label: l10n.actorProfileSetPrimaryAliasTooltip,
                        child: Tooltip(
                          message: l10n.actorProfileSetPrimaryAliasTooltip,
                          child: AppInteractiveSurface(
                            enabled: !isSubmitting,
                            onTap: () => onPromoteAlias(alias),
                            focusRingRadius: context.appRadius.pillBorder,
                            child: Icon(
                              Icons.star_outline_rounded,
                              size: tokens.iconSize2xs,
                              color: context.appTextPalette.secondary,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: spacing.xs),
                      Semantics(
                        button: true,
                        label: l10n.actorProfileRemoveAliasTooltip,
                        child: Tooltip(
                          message: l10n.actorProfileRemoveAliasTooltip,
                          child: AppInteractiveSurface(
                            enabled: !isSubmitting,
                            onTap: () => onRemoveAlias(alias),
                            focusRingRadius: context.appRadius.pillBorder,
                            child: Icon(
                              Icons.close_rounded,
                              size: tokens.iconSize2xs,
                              color: context.appTextPalette.muted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        SizedBox(height: spacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: AppTextField(
                controller: inputController,
                hintText: l10n.actorProfileAliasInputHint,
                enabled: !isSubmitting,
                maxLines: 1,
                textInputAction: TextInputAction.done,
                onChanged: (value) {
                  if (value.contains(',') ||
                      value.contains('，') ||
                      value.contains('/') ||
                      value.contains('、')) {
                    onAddFromInput();
                  }
                },
                onFieldSubmitted: (_) => onAddFromInput(),
              ),
            ),
            SizedBox(width: spacing.sm),
            AppButton(
              label: l10n.actorProfileAddAliasAction,
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.small,
              onPressed: isSubmitting ? null : onAddFromInput,
            ),
          ],
        ),
      ],
    );
  }
}

/// 演员资料编辑弹窗的头像预览与上传/裁剪/恢复区块。
class ActorProfileAvatarSection extends StatelessWidget {
  const ActorProfileAvatarSection({
    super.key,
    required this.actor,
    required this.selectedImage,
    required this.clearProfileImage,
    required this.canCropFromCover,
    required this.isSubmitting,
    required this.onToggleResetAvatar,
    required this.onPickFromMovieCover,
    required this.onPickImage,
  });

  final ActorDetailDto actor;
  final PickedFileWithBytes? selectedImage;
  final bool clearProfileImage;
  final bool canCropFromCover;
  final bool isSubmitting;
  final VoidCallback onToggleResetAvatar;
  final VoidCallback onPickFromMovieCover;
  final VoidCallback onPickImage;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final avatarSize = context.appComponentTokens.iconSize3xl;
    final Widget image;
    if (selectedImage != null) {
      image = ClipOval(
        child: AppImageMask.enabled
            ? SizedBox.square(
                dimension: avatarSize,
                child: AppImageMask.buildMask(
                  context,
                  seed: AppImageMask.seedForBytes(selectedImage!.bytes),
                  fit: BoxFit.cover,
                  cacheWidth:
                      (avatarSize * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                ),
              )
            : Image.memory(
                selectedImage!.bytes,
                width: avatarSize,
                height: avatarSize,
                fit: BoxFit.cover,
              ),
      );
    } else if (clearProfileImage) {
      image = ActorAvatar(imageUrl: null, size: avatarSize);
    } else {
      image = ActorAvatar(
        imageUrl: actor.summary.profileImage?.origin,
        size: avatarSize,
      );
    }

    final canResetAvatar =
        selectedImage != null || actor.hasProfileImageOverride;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            image,
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.actorProfileCurrentAvatar,
                    style: context.appText.body,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    clearProfileImage
                        ? l10n.actorProfilePendingResetAvatarHint
                        : l10n.actorProfileImageFormatHint,
                    style: context.appText.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: spacing.sm),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: [
            if (canResetAvatar)
              AppButton(
                label: clearProfileImage
                    ? l10n.actorProfileUndoResetAvatar
                    : l10n.actorProfileResetAvatar,
                icon: Icon(
                  clearProfileImage
                      ? Icons.undo_rounded
                      : Icons.restart_alt_rounded,
                ),
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.small,
                onPressed: isSubmitting ? null : onToggleResetAvatar,
              ),
            if (canCropFromCover)
              AppButton(
                label: l10n.actorProfileCropFromMovie,
                icon: const Icon(Icons.crop_rounded),
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.small,
                onPressed: isSubmitting ? null : onPickFromMovieCover,
              ),
            AppButton(
              label: selectedImage == null
                  ? l10n.actorProfilePickImage
                  : l10n.actorProfileChangeImage,
              icon: const Icon(Icons.image_outlined),
              size: AppButtonSize.small,
              onPressed: isSubmitting ? null : onPickImage,
            ),
          ],
        ),
      ],
    );
  }
}

/// 演员资料编辑弹窗底部的删除危险操作区。
class ActorProfileDangerSection extends StatelessWidget {
  const ActorProfileDangerSection({
    super.key,
    required this.movieCount,
    required this.isSubmitting,
    required this.onDelete,
  });

  final int movieCount;
  final bool isSubmitting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(color: context.appColors.divider, height: spacing.md),
        SizedBox(height: spacing.sm),
        if (movieCount > 0) ...[
          Text(
            l10n.actorDeleteBlockedByMovies(movieCount),
            style: context.appText.captionMuted,
          ),
          SizedBox(height: spacing.sm),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(
            label: l10n.actorDeleteAction,
            icon: const Icon(Icons.delete_outline_rounded),
            variant: AppButtonVariant.danger,
            size: AppButtonSize.small,
            onPressed: isSubmitting || movieCount > 0 ? null : onDelete,
          ),
        ),
      ],
    );
  }
}
