import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/providers/actor_search_selection_controller.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

/// 影片演员选择弹层的固定主体高度，避免搜索状态切换时弹窗跳动。
const double actorPickerBodyHeight = 380;

/// 女优搜索框 + 结果列表 + 选中摘要的共享 leaf。
class ActorPickerResults extends StatelessWidget {
  const ActorPickerResults.movieCast({
    super.key,
    required this.controller,
    required this.existingActorIds,
    required this.onCreateLocalActor,
  });

  final ActorSearchSelectionController controller;
  final Set<int> existingActorIds;
  final ValueChanged<String> onCreateLocalActor;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final secondaryStyle = context.appText.caption;
    return SizedBox(
      height: actorPickerBodyHeight,
      child: Column(
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: controller.searchController,
            label: l10n.movieWidgetSearchActorLabel,
            hintText: l10n.movieWidgetActorSearchHint,
            textInputAction: TextInputAction.search,
            onChanged: controller.onQueryChanged,
            onFieldSubmitted: controller.submitSearch,
          ),
          SizedBox(height: spacing.md),
          Expanded(child: _buildResults(context, l10n)),
          if (controller.selectedCount > 0) ...[
            SizedBox(height: spacing.sm),
            Text(
              _buildSummary(l10n),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: secondaryStyle,
            ),
          ],
          if (controller.searchErrorMessage != null) ...[
            SizedBox(height: spacing.sm),
            Text(controller.searchErrorMessage!, style: secondaryStyle),
          ],
        ],
      ),
    );
  }

  String _buildSummary(AppLocalizations l10n) {
    final names = controller.selectedActors
        .map((actor) => actor.displayName)
        .join(l10n.movieWidgetActorNameSeparator);
    return l10n.movieWidgetSelectedActorsSummary(
      controller.selectedCount,
      names,
    );
  }

  Widget _buildResults(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    if (controller.isSearching) {
      return const Center(child: AppPickerIosState(loading: true));
    }
    if (controller.searchErrorMessage != null) {
      return const SizedBox.shrink();
    }
    if (!controller.hasSearched) {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(
          l10n.movieWidgetActorSearchPrompt,
          style: context.appText.captionMuted,
        ),
      );
    }
    if (controller.candidates.isEmpty) {
      final state = AppPickerIosState(message: l10n.movieWidgetActorNotFound);
      if (controller.query.isEmpty) return state;
      final accent = Theme.of(context).colorScheme.primary;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            state,
            AppPickerIosSection(
              children: <Widget>[
                AppPickerIosRow(
                  leading: Icon(Icons.person_add_alt_1_rounded, color: accent),
                  title: l10n.movieWidgetCreateLocalActorWithName(
                    controller.query,
                  ),
                  titleColor: accent,
                  onTap: () => onCreateLocalActor(controller.query),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: AppPickerIosSection(
              dividerIndent: 68,
              children: [
                for (final candidate in controller.candidates)
                  _buildRow(context, candidate, l10n),
              ],
            ),
          ),
        ),
        if (controller.query.isNotEmpty) ...[
          SizedBox(height: spacing.xs),
          AppTextButton(
            label: l10n.movieWidgetCreateLocalActorEntry,
            size: AppTextButtonSize.xSmall,
            emphasis: AppTextButtonEmphasis.accent,
            onPressed: () => onCreateLocalActor(controller.query),
          ),
        ],
      ],
    );
  }

  Widget _buildRow(
    BuildContext context,
    ActorListItemDto candidate,
    AppLocalizations l10n,
  ) {
    final isExisting = existingActorIds.contains(candidate.id);
    final isSelected = controller.isSelected(candidate.id);
    return AppPickerIosRow(
      selected: isExisting || isSelected,
      showCheckmark: true,
      enabled: !isExisting,
      onTap: () => controller.toggle(candidate),
      title: candidate.displayName,
      leading: ActorAvatar(
        imageUrl: candidate.profileImage?.origin,
        size: context.appComponentTokens.iconSize2xl,
      ),
      subtitle: null,
      trailingText: isExisting ? l10n.movieWidgetActorAlreadyInCast : null,
    );
  }
}
