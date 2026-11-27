import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/movies/data/movie_detail_dto.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_actor_picker_sheet.dart';
import 'package:sakuramedia/features/movies/widgets/movie_detail_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';

/// 影片详情页的演员区块：浏览态点击跳演员详情，管理态直连详情交互 Provider 增删。
class MovieActorSection extends ConsumerStatefulWidget {
  const MovieActorSection({
    super.key,
    required this.movieNumber,
    required this.mobile,
    required this.actors,
    this.isActorsManuallyManaged = false,
    this.canManage = true,
  });

  final String movieNumber;
  final bool mobile;
  final List<MovieActorDto> actors;
  final bool isActorsManuallyManaged;
  final bool canManage;

  @override
  ConsumerState<MovieActorSection> createState() => _MovieActorSectionState();
}

class _MovieActorSectionState extends ConsumerState<MovieActorSection> {
  bool _isEditing = false;
  bool _isAdding = false;
  final Set<int> _removingActorIds = <int>{};

  MovieDetailInteraction get _interaction =>
      ref.read(movieDetailInteractionProvider(widget.movieNumber).notifier);

  void _openActor(MovieActorDto actor) {
    if (widget.mobile) {
      MobileRoutes.actorDetail(actorId: actor.id).push(context);
      return;
    }
    DesktopRoutes.actorDetail(
      actorId: actor.id,
      fallbackPath: DesktopRoutes.movieDetail(
        movieNumber: widget.movieNumber,
      ).location,
    ).push(context);
  }

  Future<void> _openPicker() async {
    if (!widget.canManage || _isAdding) return;
    final selected = await showMovieActorPickerSheet(
      context,
      actorsApi: ref.read(actorsApiProvider),
      existingActorIds: widget.actors.map((actor) => actor.id).toSet(),
    );
    if (!mounted || selected == null || selected.isEmpty) return;

    setState(() => _isAdding = true);
    var added = 0;
    var failed = 0;
    for (final actor in selected) {
      try {
        await _interaction.addMovieActor(actor.id);
        added++;
      } catch (_) {
        failed++;
      }
    }

    final refreshed = await _refreshActors();
    if (!mounted) return;
    setState(() => _isAdding = false);
    final l10n = AppLocalizations.of(context);
    if (added == 0) {
      showToast(l10n.movieWidgetAddActorFailed, tone: AppToastTone.error);
    } else if (failed > 0) {
      showToast(
        l10n.movieWidgetActorsAddedWithFailures(added, failed),
        tone: AppToastTone.warning,
      );
    } else if (!refreshed) {
      showToast(
        l10n.movieWidgetActorsAddedRefreshFailed(added),
        tone: AppToastTone.warning,
      );
    } else if (added == 1) {
      showToast(
        l10n.movieWidgetActorAdded(selected.single.displayName),
        tone: AppToastTone.success,
      );
    } else {
      showToast(l10n.movieWidgetActorsAdded(added), tone: AppToastTone.success);
    }
  }

  Future<void> _removeActor(MovieActorDto actor) async {
    if (!widget.canManage || _removingActorIds.contains(actor.id)) return;
    setState(() => _removingActorIds.add(actor.id));
    try {
      await _interaction.removeMovieActor(actor.id);
      final refreshed = await _refreshActors();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showToast(
        refreshed
            ? l10n.movieWidgetActorRemoved(actor.displayName)
            : l10n.movieWidgetActorRemovedRefreshFailed(actor.displayName),
        tone: refreshed ? AppToastTone.success : AppToastTone.error,
      );
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.movieWidgetRemoveActorFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _removingActorIds.remove(actor.id));
      }
    }
  }

  Future<bool> _refreshActors() async {
    try {
      await _interaction.refreshActors();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canManage && widget.actors.isEmpty) {
      return const SizedBox.shrink();
    }
    final spacing = context.appSpacing;
    final editing = _isEditing && widget.canManage;
    final l10n = AppLocalizations.of(context);
    return MovieDetailSection(
      title: l10n.movieWidgetActorsSectionTitle,
      titleKey: const Key('movie-actors-title'),
      trailing: widget.canManage ? _buildHeaderAction(context, editing) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MovieActorWrap(
            actors: widget.actors,
            onActorTap: editing ? null : _openActor,
            editing: editing,
            onRemoveTap: _removeActor,
            removingActorIds: _removingActorIds,
            trailing: editing
                ? _AddActorTile(
                    isLoading: _isAdding,
                    onTap: _isAdding ? null : _openPicker,
                  )
                : null,
          ),
          if (widget.isActorsManuallyManaged) ...[
            SizedBox(height: spacing.sm),
            _SectionHint(
              key: const Key('movie-actors-manual-notice'),
              text: editing
                  ? l10n.movieWidgetActorRemovalScopeNotice
                  : l10n.movieWidgetActorCastManualNotice,
            ),
          ] else if (editing) ...[
            SizedBox(height: spacing.sm),
            _SectionHint(
              key: const Key('movie-actors-edit-hint'),
              text: l10n.movieWidgetActorRemovalEditingHint,
            ),
          ] else if (widget.actors.isEmpty) ...[
            SizedBox(height: spacing.sm),
            _SectionHint(
              key: const Key('movie-actors-empty-hint'),
              text: l10n.movieWidgetActorAddManualHint,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeaderAction(BuildContext context, bool editing) {
    final l10n = AppLocalizations.of(context);
    if (editing) {
      return AppTextButton(
        key: const Key('movie-actors-finish-button'),
        label: l10n.commonDone,
        size: AppTextButtonSize.xSmall,
        onPressed: () => setState(() => _isEditing = false),
      );
    }
    if (widget.actors.isEmpty) {
      return AppTextButton(
        key: const Key('movie-actors-add-button'),
        label: l10n.movieWidgetAddActorTitle,
        size: AppTextButtonSize.xSmall,
        emphasis: AppTextButtonEmphasis.accent,
        isLoading: _isAdding,
        onPressed: _isAdding ? null : _openPicker,
      );
    }
    return AppTextButton(
      key: const Key('movie-actors-manage-button'),
      label: l10n.movieWidgetManageAction,
      size: AppTextButtonSize.xSmall,
      onPressed: () => setState(() => _isEditing = true),
    );
  }
}

class _SectionHint extends StatelessWidget {
  const _SectionHint({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: context.appSpacing.xs,
      runSpacing: context.appSpacing.xs,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: context.appComponentTokens.iconSizeXs,
          color: context.appTextPalette.muted,
        ),
        Text(text, style: context.appText.captionMuted),
      ],
    );
  }
}

class _AddActorTile extends StatelessWidget {
  const _AddActorTile({required this.isLoading, this.onTap});

  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final l10n = AppLocalizations.of(context);
    final content = KeyedSubtree(
      key: const Key('movie-actor-add-tile'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: tokens.movieDetailActorAvatarSize,
            height: tokens.movieDetailActorAvatarSize,
            decoration: BoxDecoration(
              color: context.appColors.surfaceMuted,
              shape: BoxShape.circle,
              border: Border.all(color: context.appColors.borderSubtle),
            ),
            child: Center(
              child: isLoading
                  ? AppInlineSpinner(color: context.appTextPalette.secondary)
                  : Icon(
                      Icons.person_add_alt_1_rounded,
                      size: tokens.iconSizeSm,
                      color: context.appTextPalette.secondary,
                    ),
            ),
          ),
          SizedBox(height: spacing.sm),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: tokens.movieDetailActorCardWidth,
            ),
            child: Text(
              l10n.movieWidgetAddLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.appText.caption,
            ),
          ),
        ],
      ),
    );
    return Tooltip(
      message: l10n.movieWidgetAddActorTitle,
      child: onTap == null
          ? content
          : AppInteractiveSurface(
              onTap: onTap,
              focusRingRadius: context.appRadius.mdBorder,
              child: content,
            ),
    );
  }
}

class MovieActorWrap extends StatelessWidget {
  const MovieActorWrap({
    super.key,
    required this.actors,
    this.onActorTap,
    this.editing = false,
    this.onRemoveTap,
    this.removingActorIds = const <int>{},
    this.trailing,
  });

  final List<MovieActorDto> actors;
  final ValueChanged<MovieActorDto>? onActorTap;
  final bool editing;
  final ValueChanged<MovieActorDto>? onRemoveTap;
  final Set<int> removingActorIds;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final onRemoveTap = this.onRemoveTap;
    final l10n = AppLocalizations.of(context);

    final cards = actors
        .map((actor) {
          final avatarUrl = actor.profileImage?.origin;
          final isRemoving = removingActorIds.contains(actor.id);
          final canTap = editing
              ? onRemoveTap != null && !isRemoving
              : onActorTap != null && actor.id > 0;

          Widget avatar = ActorAvatar(
            imageUrl: avatarUrl,
            size: tokens.movieDetailActorAvatarSize,
          );
          if (editing) {
            avatar = Stack(
              clipBehavior: Clip.none,
              children: [
                avatar,
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.appColors.mediaOverlayStrong.withValues(
                        alpha: 0.42,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: isRemoving
                          ? AppInlineSpinner(
                              color: context.appTextPalette.onMedia,
                            )
                          : Icon(
                              Icons.remove_rounded,
                              size: tokens.iconSizeSm,
                              color: context.appTextPalette.onMedia,
                            ),
                    ),
                  ),
                ),
              ],
            );
          }

          Widget child = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              avatar,
              SizedBox(height: spacing.sm),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: tokens.movieDetailActorCardWidth,
                ),
                child: Text(
                  actor.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.appText.caption,
                ),
              ),
            ],
          );

          child = KeyedSubtree(
            key: Key('movie-actor-${actor.id}'),
            child: child,
          );

          return Tooltip(
            message: editing
                ? l10n.movieWidgetRemoveActorFromCast(actor.displayName)
                : actor.displayName,
            child: Builder(
              builder: (context) {
                if (!canTap) {
                  return child;
                }
                return AppInteractiveSurface(
                  onTap: () =>
                      editing ? onRemoveTap!(actor) : onActorTap!(actor),
                  focusRingRadius: context.appRadius.mdBorder,
                  child: child,
                );
              },
            ),
          );
        })
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (actors.isEmpty) ...[
          Text(l10n.movieWidgetNoActors, style: context.appText.bodySoft),
          if (trailing != null) SizedBox(height: spacing.sm),
        ],
        if (cards.isNotEmpty || trailing != null)
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [...cards, ?trailing],
          ),
      ],
    );
  }
}
