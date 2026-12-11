import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/data/actors_api.dart';
import 'package:sakuramedia/features/actors/providers/actor_search_selection_controller.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/movies/data/recent_views_api.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';

class ActorMergeResult {
  const ActorMergeResult({required this.actor, required this.sourceActorIds});

  final ActorDetailDto actor;
  final List<int> sourceActorIds;
}

Future<ActorMergeResult?> showActorMergeDialog(
  BuildContext context, {
  required ActorDetailDto actor,
  required ActorsApi api,
  RecentViewsApi? recentViewsApi,
}) {
  return showAppAdaptiveModal<ActorMergeResult>(
    context: context,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) => ActorMergeDialog(
      actor: actor,
      api: api,
      recentViewsApi: recentViewsApi,
    ),
  );
}

Future<ActorMergeResult?> showActorMergeSelectionDialog(
  BuildContext context, {
  required List<ActorListItemDto> selectedActors,
  required ActorsApi api,
}) {
  return showAppAdaptiveModal<ActorMergeResult>(
    context: context,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) => ActorMergeDialog.fromSelection(
      selectedActors: selectedActors,
      api: api,
    ),
  );
}

class ActorMergeDialog extends StatefulWidget {
  const ActorMergeDialog({
    super.key,
    required ActorDetailDto this.actor,
    required this.api,
    this.recentViewsApi,
  }) : selectedActors = null;

  const ActorMergeDialog.fromSelection({
    super.key,
    required List<ActorListItemDto> this.selectedActors,
    required this.api,
  }) : actor = null,
       recentViewsApi = null;

  final ActorDetailDto? actor;
  final List<ActorListItemDto>? selectedActors;
  final ActorsApi api;
  final RecentViewsApi? recentViewsApi;

  @override
  State<ActorMergeDialog> createState() => _ActorMergeDialogState();
}

class _ActorMergeDialogState extends State<ActorMergeDialog> {
  final _formKey = GlobalKey<FormState>();
  final Map<int, ActorListItemDto> _participants = <int, ActorListItemDto>{};
  late int _targetActorId;

  ActorSearchSelectionController? _search;
  bool _loadingSuggestions = false;
  List<ActorMergeCandidateDto> _suggestedCandidates =
      const <ActorMergeCandidateDto>[];
  List<ActorMergeCandidateDto> _recentCandidates =
      const <ActorMergeCandidateDto>[];

  bool _isSubmitting = false;
  String? _submitErrorMessage;

  bool get _isSelectionMode => widget.selectedActors != null;
  int? get _anchorActorId => widget.actor?.summary.id;

  @override
  void initState() {
    super.initState();
    final selected = widget.selectedActors;
    if (selected != null && selected.isNotEmpty) {
      for (final item in selected) {
        _participants[item.id] = item;
      }
      _targetActorId = _pickPreferredTarget(selected).id;
    } else {
      final anchor = widget.actor!.summary;
      _participants[anchor.id] = anchor;
      _targetActorId = anchor.id;
      _search = ActorSearchSelectionController(
        api: widget.api,
        l10n: () => AppLocalizations.of(context),
        searchFailedMessage: (l10n) => l10n.actorMergeSearchFailed,
        excludedActorIds: <int>{anchor.id},
      );
      _loadSuggestions(anchor.id);
    }
  }

  @override
  void dispose() {
    _search?.dispose();
    super.dispose();
  }

  ActorListItemDto _pickPreferredTarget(List<ActorListItemDto> items) {
    final sorted = List<ActorListItemDto>.of(items)
      ..sort((left, right) {
        if (left.isSubscribed != right.isSubscribed) {
          return left.isSubscribed ? -1 : 1;
        }
        if (left.movieCount != right.movieCount) {
          return right.movieCount.compareTo(left.movieCount);
        }
        return left.id.compareTo(right.id);
      });
    return sorted.first;
  }

  Future<void> _loadSuggestions(int anchorId) async {
    setState(() => _loadingSuggestions = true);
    List<ActorMergeCandidateDto> suggested = const <ActorMergeCandidateDto>[];
    List<ActorMergeCandidateDto> recent = const <ActorMergeCandidateDto>[];

    try {
      suggested = await widget.api.getMergeCandidates(actorId: anchorId);
    } catch (_) {
      // 智能候选接口降级时保留空列表，仍允许搜索合并。
    }

    final recentApi = widget.recentViewsApi;
    if (recentApi != null) {
      try {
        final entries = await recentApi.list();
        final seenIds = <int>{
          anchorId,
          ...suggested.map((item) => item.actor.id),
        };
        recent = entries
            .where((entry) => entry.entityType == RecentViewEntityType.actor)
            .map((entry) => entry.actor)
            .whereType<ActorListItemDto>()
            .where((actor) => actor.id > 0 && seenIds.add(actor.id))
            .take(8)
            .map(
              (actor) => ActorMergeCandidateDto(
                actor: actor,
                reasons: const <ActorMergeCandidateReason>[
                  ActorMergeCandidateReason.recentView,
                ],
              ),
            )
            .toList();
      } catch (_) {
        // 最近浏览读取失败不影响合并弹窗主体功能。
      }
    }

    if (!mounted) return;
    setState(() {
      _loadingSuggestions = false;
      _suggestedCandidates = suggested;
      _recentCandidates = recent;
    });
  }

  void _toggleParticipant(ActorListItemDto actor) {
    setState(() {
      if (_participants.containsKey(actor.id)) {
        if (actor.id == _anchorActorId) return;
        if (_isSelectionMode && _participants.length <= 2) return;
        _participants.remove(actor.id);
        if (_targetActorId == actor.id) {
          _targetActorId = _anchorActorId ?? _participants.keys.first;
        }
      } else {
        _participants[actor.id] = actor;
      }
      _submitErrorMessage = null;
    });
  }

  void _selectTarget(int actorId) {
    if (!_participants.containsKey(actorId)) return;
    setState(() => _targetActorId = actorId);
  }

  Future<void> _submit() async {
    if (_isSubmitting || _participants.length < 2) return;
    final sourceActorIds = _participants.keys
        .where((id) => id != _targetActorId)
        .toList();
    if (sourceActorIds.isEmpty) return;

    setState(() {
      _isSubmitting = true;
      _submitErrorMessage = null;
    });
    try {
      final merged = await widget.api.mergeActors(
        actorId: _targetActorId,
        sourceActorIds: sourceActorIds,
      );
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(ActorMergeResult(actor: merged, sourceActorIds: sourceActorIds));
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isSubmitting = false;
        _submitErrorMessage = apiErrorMessage(
          error,
          fallback: l10n.actorMergeFailed,
          l10n: l10n,
        );
      });
    }
  }

  Widget _buildSheet(BuildContext context, AppLocalizations l10n) {
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final sourceCount = math.max(0, _participants.length - 1);
    final submitLabel = sourceCount == 0
        ? l10n.actorMergeSubmitLabel
        : l10n.actorMergeSubmitLabelWithCount(sourceCount);
    final body = _buildBody(context, l10n, showSubtitle: !isDrawer);

    if (isDrawer) {
      return AppBottomFormSheet(
        formKey: _formKey,
        title: l10n.actorMergeTitle,
        subtitle: l10n.actorMergeSubtitle,
        submitLabel: submitLabel,
        isSubmitting: _isSubmitting,
        submitDisabled: _participants.length < 2,
        onSubmit: _submit,
        body: body,
      );
    }
    return AppBottomFormSheet.desktop(
      formKey: _formKey,
      title: l10n.actorMergeTitle,
      submitLabel: submitLabel,
      isSubmitting: _isSubmitting,
      submitDisabled: _participants.length < 2,
      onSubmit: _submit,
      body: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final search = _search;
    if (search == null) {
      return _buildSheet(context, l10n);
    }
    return ListenableBuilder(
      listenable: search,
      builder: (context, _) => _buildSheet(context, l10n),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n, {
    required bool showSubtitle,
  }) {
    final spacing = context.appSpacing;
    final search = _search;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSubtitle) ...[
          Text(l10n.actorMergeSubtitle, style: context.appText.caption),
          SizedBox(height: spacing.md),
        ],
        if (_participants.length >= 2) ...[
          _buildParticipantsSection(context, l10n),
          SizedBox(height: spacing.md),
          _buildPreviewBanner(context, l10n),
          if (!_isSelectionMode) SizedBox(height: spacing.lg),
        ],
        if (search != null) ...[
          AppTextField(
            controller: search.searchController,
            label: l10n.actorMergeSearchLabel,
            hintText: l10n.actorMergeSearchHint,
            textInputAction: TextInputAction.search,
            onChanged: search.onQueryChanged,
            onFieldSubmitted: search.submitSearch,
          ),
          SizedBox(height: spacing.md),
          _buildCandidateArea(context, search, l10n),
        ],
        if (_submitErrorMessage != null) ...[
          SizedBox(height: spacing.sm),
          Text(_submitErrorMessage!, style: context.appText.captionError),
        ],
      ],
    );
  }

  Widget _buildParticipantsSection(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.actorMergeParticipantsTitle,
          style: context.appText.captionMid,
        ),
        SizedBox(height: spacing.sm),
        AppPickerIosSection(
          dividerIndent: tokens.iconSize2xl + spacing.md + spacing.lg,
          children: [
            for (final actor in _participants.values)
              _buildParticipantRow(context, actor, l10n, colors),
          ],
        ),
      ],
    );
  }

  Widget _buildParticipantRow(
    BuildContext context,
    ActorListItemDto actor,
    AppLocalizations l10n,
    AppColors colors,
  ) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final isTarget = actor.id == _targetActorId;
    final canRemove = _isSelectionMode
        ? _participants.length > 2
        : actor.id != _anchorActorId;
    final subtitleParts = <String>[
      l10n.actorMergeMovieCount(actor.movieCount),
      if (actor.secondaryAliases.isNotEmpty)
        actor.secondaryAliases.take(2).join(' / '),
    ];

    return AppInteractiveSurface(
      enabled: !_isSubmitting,
      onTap: () => _selectTarget(actor.id),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm,
        ),
        child: Row(
          children: [
            Icon(
              isTarget
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: tokens.iconSizeSm,
              color: isTarget
                  ? Theme.of(context).colorScheme.primary
                  : context.appTextPalette.muted,
            ),
            SizedBox(width: spacing.sm),
            ActorAvatar(
              imageUrl: actor.profileImage?.origin,
              size: tokens.iconSize2xl,
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          actor.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.appText.bodyBold,
                        ),
                      ),
                      if (actor.isSubscribed) ...[
                        SizedBox(width: spacing.xs),
                        Icon(
                          Icons.favorite_rounded,
                          size: tokens.iconSize2xs,
                          color: colors.subscriptionHeartIcon,
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: spacing.xs / 2),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.captionMuted,
                  ),
                ],
              ),
            ),
            SizedBox(width: spacing.sm),
            AppBadge(
              label: isTarget
                  ? l10n.actorMergeKeepBadge
                  : l10n.actorMergeIntoBadge,
              tone: isTarget ? AppBadgeTone.primary : AppBadgeTone.neutral,
              size: AppBadgeSize.compact,
            ),
            if (canRemove) ...[
              SizedBox(width: spacing.xs),
              AppIconButton(
                icon: const Icon(Icons.close_rounded),
                size: AppIconButtonSize.mini,
                iconColor: context.appTextPalette.muted,
                tooltip: l10n.commonDelete,
                semanticLabel: l10n.commonDelete,
                onPressed: _isSubmitting
                    ? null
                    : () => _toggleParticipant(actor),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewBanner(BuildContext context, AppLocalizations l10n) {
    final target = _participants[_targetActorId]!;
    final sources = _participants.values
        .where((actor) => actor.id != _targetActorId)
        .toList();
    final approxMovies =
        target.movieCount +
        sources.fold<int>(0, (sum, actor) => sum + actor.movieCount);
    final sourceNames = sources
        .map((actor) => actor.displayName)
        .join(l10n.listSeparator);

    return AppNoticeCard(
      leadingIcon: Icons.info_outline_rounded,
      description: l10n.actorMergePreviewSummary(
        target.displayName,
        sources.length,
        sourceNames,
        approxMovies,
      ),
    );
  }

  Widget _buildCandidateArea(
    BuildContext context,
    ActorSearchSelectionController search,
    AppLocalizations l10n,
  ) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final dividerIndent = tokens.iconSize2xl + spacing.md + spacing.lg;

    if (search.isSearching) {
      return const AppPickerIosState(loading: true);
    }
    if (search.searchErrorMessage != null) {
      return AppPickerIosState(
        message: search.searchErrorMessage,
        onRetry: () => search.submitSearch(search.searchController.text),
      );
    }
    if (search.hasSearched) {
      if (search.candidates.isEmpty) {
        return AppPickerIosState(message: l10n.actorMergeEmptyResult);
      }
      return AppPickerIosSection(
        dividerIndent: dividerIndent,
        children: [
          for (final actor in search.candidates)
            _buildCandidateRow(context, actor, const [], l10n),
        ],
      );
    }

    if (_loadingSuggestions) {
      return const AppPickerIosState(loading: true);
    }
    if (_suggestedCandidates.isEmpty && _recentCandidates.isEmpty) {
      return Text(
        l10n.actorMergeSuggestionsEmpty,
        style: context.appText.captionMuted,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_suggestedCandidates.isNotEmpty)
          AppPickerIosSection(
            header: Text(l10n.actorMergeSuggestionsTitle),
            dividerIndent: dividerIndent,
            children: [
              for (final candidate in _suggestedCandidates)
                _buildCandidateRow(
                  context,
                  candidate.actor,
                  candidate.reasons,
                  l10n,
                ),
            ],
          ),
        if (_recentCandidates.isNotEmpty) ...[
          if (_suggestedCandidates.isNotEmpty) SizedBox(height: spacing.md),
          AppPickerIosSection(
            header: Text(l10n.actorMergeRecentViewsTitle),
            dividerIndent: dividerIndent,
            children: [
              for (final candidate in _recentCandidates)
                _buildCandidateRow(
                  context,
                  candidate.actor,
                  candidate.reasons,
                  l10n,
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCandidateRow(
    BuildContext context,
    ActorListItemDto actor,
    List<ActorMergeCandidateReason> reasons,
    AppLocalizations l10n,
  ) {
    final isPicked = _participants.containsKey(actor.id);
    final reasonLabels = reasons
        .map((reason) => _reasonLabel(reason, l10n))
        .join(' · ');
    final subtitleParts = <String>[
      l10n.actorMergeMovieCount(actor.movieCount),
      if (actor.secondaryAliases.isNotEmpty)
        actor.secondaryAliases.take(2).join(' / '),
      if (reasonLabels.isNotEmpty) reasonLabels,
    ];
    return AppPickerIosRow(
      selected: isPicked,
      showCheckmark: true,
      enabled: !_isSubmitting,
      onTap: () => _toggleParticipant(actor),
      title: actor.displayName,
      subtitle: subtitleParts.join(' · '),
      leading: ActorAvatar(
        imageUrl: actor.profileImage?.origin,
        size: context.appComponentTokens.iconSize2xl,
      ),
    );
  }

  String _reasonLabel(
    ActorMergeCandidateReason reason,
    AppLocalizations l10n,
  ) => switch (reason) {
    ActorMergeCandidateReason.gfriendsAlias => l10n.actorMergeReasonGfriends,
    ActorMergeCandidateReason.similarName => l10n.actorMergeReasonSimilarName,
    ActorMergeCandidateReason.sameBirthday => l10n.actorMergeReasonSameBirthday,
    ActorMergeCandidateReason.recentView => l10n.actorMergeReasonRecentView,
  };
}
