import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/configuration/data/dto/indexer_settings_dto.dart';
import 'package:sakuramedia/features/configuration/presentation/providers/indexer_settings_provider.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_dto.dart';
import 'package:sakuramedia/features/downloads/providers/download_selection_policy_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/download_selection_policy_widgets.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_switch.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

/// 下载选源策略的「关键词匹配」与「排序规则」两个配置分组。
///
/// 与数值输入解耦，直接读写 [downloadSelectionPolicyProvider]。
class DownloadSelectionRuleSections extends ConsumerWidget {
  const DownloadSelectionRuleSections({
    super.key,
    required this.mobile,
    required this.showRuleErrors,
  });

  final bool mobile;
  final bool showRuleErrors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policyState = ref.watch(downloadSelectionPolicyProvider).value;
    if (policyState == null) return const SizedBox.shrink();
    final rules = policyState.draft;

    final indexerAsync = ref.watch(indexerSettingsProvider);
    final availableNames =
        (indexerAsync.value?.saved.indexers ?? const <IndexerEntryDto>[])
            .map((item) => item.name)
            .toList(growable: false);
    final availableLower =
        indexerAsync.hasValue &&
            !indexerAsync.isLoading &&
            !indexerAsync.hasError
        ? availableNames.map((item) => item.toLowerCase()).toSet()
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildKeywordSection(context, ref, rules),
        SizedBox(height: context.appSpacing.lg),
        _buildRankingSection(
          context,
          ref,
          rules,
          availableNames: availableNames,
          availableLower: availableLower,
        ),
      ],
    );
  }

  void _mutate(
    WidgetRef ref,
    DownloadSelectionRulesDto Function(DownloadSelectionRulesDto rules)
    transform,
  ) {
    final current = ref.read(downloadSelectionPolicyProvider).value;
    if (current == null) return;
    ref
        .read(downloadSelectionPolicyProvider.notifier)
        .updateDraft(transform(current.draft));
  }

  Widget _buildKeywordSection(
    BuildContext context,
    WidgetRef ref,
    DownloadSelectionRulesDto rules,
  ) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final matchError =
        showRuleErrors && !rules.matchTitle && !rules.matchDescription;
    return AppSettingsGroup(
      key: const Key('download-selection-keyword-section'),
      header: l10n.downloadSelectionKeywordSection,
      children: [
        AppSettingCell(
          title: l10n.downloadSelectionMatchTitle,
          subtitle: l10n.downloadSelectionMatchTitleHint,
          trailing: AppSwitch(
            key: const Key('download-selection-match-title'),
            value: rules.matchTitle,
            onChanged: rules.matchDescription
                ? (value) => _mutate(ref, (r) => r.copyWith(matchTitle: value))
                : null,
          ),
        ),
        AppSettingCell(
          title: l10n.downloadSelectionMatchDescription,
          subtitle: l10n.downloadSelectionMatchDescriptionHint,
          trailing: AppSwitch(
            key: const Key('download-selection-match-description'),
            value: rules.matchDescription,
            onChanged: rules.matchTitle
                ? (value) =>
                      _mutate(ref, (r) => r.copyWith(matchDescription: value))
                : null,
          ),
        ),
        if (matchError)
          DownloadSelectionSectionPadding(
            child: Text(
              l10n.downloadSelectionMatchFieldRequired,
              style: context.appText.captionWarning,
            ),
          ),
        DownloadSelectionSectionPadding(
          child: DownloadSelectionKeywordGroupList(
            key: const Key('download-selection-required-groups'),
            title: l10n.downloadSelectionRequiredGroups,
            description: l10n.downloadSelectionRequiredGroupsHint,
            groups: rules.requiredGroups,
            addLabel: l10n.downloadSelectionAddRequiredGroup,
            mobile: mobile,
            onAdd: () => unawaited(_editGroup(context, ref, required: true)),
            onEdit: (index) => unawaited(
              _editGroup(context, ref, required: true, index: index),
            ),
            onRemove: (index) => _mutate(
              ref,
              (r) => r.copyWith(
                requiredGroups: _removedAt(r.requiredGroups, index),
              ),
            ),
          ),
        ),
        DownloadSelectionSectionPadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.downloadSelectionExcludedTerms,
                          style: context.appText.bodyMid,
                        ),
                        SizedBox(height: spacing.xs),
                        Text(
                          l10n.downloadSelectionExcludedTermsHint,
                          style: context.appText.captionMuted,
                        ),
                      ],
                    ),
                  ),
                  AppTextButton(
                    key: const Key('download-selection-excluded-terms-edit'),
                    label: l10n.commonEdit,
                    size: AppTextButtonSize.xSmall,
                    emphasis: AppTextButtonEmphasis.accent,
                    onPressed: () =>
                        unawaited(_editExcludedTerms(context, ref, rules)),
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              DownloadSelectionStringPills(
                values: rules.excludedTerms,
                emptyLabel: l10n.downloadSelectionNoExcludedTerms,
              ),
            ],
          ),
        ),
        DownloadSelectionSectionPadding(
          child: DownloadSelectionKeywordGroupList(
            key: const Key('download-selection-preferred-groups'),
            title: l10n.downloadSelectionPreferredGroups,
            description: l10n.downloadSelectionPreferredGroupsHint,
            groups: rules.preferredGroups,
            addLabel: l10n.downloadSelectionAddPreferredGroup,
            mobile: mobile,
            onAdd: () => unawaited(_editGroup(context, ref, required: false)),
            onEdit: (index) => unawaited(
              _editGroup(context, ref, required: false, index: index),
            ),
            onRemove: (index) => _mutate(
              ref,
              (r) => r.copyWith(
                preferredGroups: _removedAt(r.preferredGroups, index),
              ),
            ),
            onMove: (from, to) => _mutate(
              ref,
              (r) => r.copyWith(
                preferredGroups: _moved(r.preferredGroups, from, to),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRankingSection(
    BuildContext context,
    WidgetRef ref,
    DownloadSelectionRulesDto rules, {
    required List<String> availableNames,
    required Set<String>? availableLower,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final hasIndexerPriority = rules.ranking.contains(
      DownloadSelectionRanking.indexerPriority,
    );
    final unknownPriorityNames = findUnavailableIndexerNames(
      rules.indexerPriorityNames,
      availableLower,
    );
    return AppSettingsGroup(
      key: const Key('download-selection-ranking-section'),
      header: l10n.downloadSelectionRankingSection,
      footer: l10n.downloadSelectionRankingHint,
      children: [
        DownloadSelectionSectionPadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < rules.ranking.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: i == rules.ranking.length - 1 ? 0 : spacing.sm,
                  ),
                  child: DownloadSelectionPolicyRow(
                    index: i,
                    actionTitle: _rankingLabel(l10n, rules.ranking[i]),
                    keyPrefix: 'download-selection-ranking',
                    mobile: mobile,
                    onMoveUp: i > 0
                        ? () => _mutate(
                            ref,
                            (r) => r.copyWith(
                              ranking: _moved(r.ranking, i, i - 1),
                            ),
                          )
                        : null,
                    onMoveDown: i < rules.ranking.length - 1
                        ? () => _mutate(
                            ref,
                            (r) => r.copyWith(
                              ranking: _moved(r.ranking, i, i + 1),
                            ),
                          )
                        : null,
                    onRemove: rules.ranking.length > 1
                        ? () => _mutate(
                            ref,
                            (r) =>
                                r.copyWith(ranking: _removedAt(r.ranking, i)),
                          )
                        : null,
                    style: DownloadSelectionRowStyle.rankingCard,
                    removeIcon: Icons.close_rounded,
                    child: Text(
                      _rankingLabel(l10n, rules.ranking[i]),
                      style: context.appText.body,
                    ),
                  ),
                ),
              if (rules.ranking.length <
                  DownloadSelectionRanking.values.length) ...[
                SizedBox(height: spacing.md),
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.xs,
                  children: [
                    for (final ranking in DownloadSelectionRanking.values)
                      if (!rules.ranking.contains(ranking))
                        AppPillButton(
                          key: Key(
                            'download-selection-ranking-add-${ranking.apiValue}',
                          ),
                          label: '+ ${_rankingLabel(l10n, ranking)}',
                          onTap: () => _mutate(
                            ref,
                            (r) => r.copyWith(
                              ranking: <DownloadSelectionRanking>[
                                ...r.ranking,
                                ranking,
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ],
              if (showRuleErrors &&
                  hasIndexerPriority &&
                  rules.indexerPriorityNames.isEmpty) ...[
                SizedBox(height: spacing.sm),
                Text(
                  l10n.downloadSelectionIndexerPriorityRequired,
                  style: context.appText.captionWarning,
                ),
              ],
            ],
          ),
        ),
        if (hasIndexerPriority)
          DownloadSelectionSectionPadding(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.downloadSelectionPriorityIndexers,
                        style: context.appText.caption,
                      ),
                    ),
                    AppTextButton(
                      key: const Key(
                        'download-selection-priority-indexers-edit',
                      ),
                      label: l10n.commonEdit,
                      size: AppTextButtonSize.xSmall,
                      emphasis: AppTextButtonEmphasis.accent,
                      onPressed: () => unawaited(
                        _pickPriorityIndexers(
                          context,
                          ref,
                          rules,
                          availableNames,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: spacing.sm),
                if (rules.indexerPriorityNames.isEmpty)
                  Text(
                    l10n.downloadSelectionNoPriorityIndexers,
                    style: context.appText.captionMuted,
                  )
                else
                  for (var i = 0; i < rules.indexerPriorityNames.length; i++)
                    DownloadSelectionPolicyRow(
                      index: i,
                      actionTitle: rules.indexerPriorityNames[i],
                      keyPrefix: 'download-selection-priority-indexer',
                      mobile: mobile,
                      onMoveUp: i > 0
                          ? () => _mutate(
                              ref,
                              (r) => r.copyWith(
                                indexerPriorityNames: _moved(
                                  r.indexerPriorityNames,
                                  i,
                                  i - 1,
                                ),
                              ),
                            )
                          : null,
                      onMoveDown: i < rules.indexerPriorityNames.length - 1
                          ? () => _mutate(
                              ref,
                              (r) => r.copyWith(
                                indexerPriorityNames: _moved(
                                  r.indexerPriorityNames,
                                  i,
                                  i + 1,
                                ),
                              ),
                            )
                          : null,
                      onRemove: () => _mutate(
                        ref,
                        (r) => r.copyWith(
                          indexerPriorityNames: _removedAt(
                            r.indexerPriorityNames,
                            i,
                          ),
                        ),
                      ),
                      removeIcon: Icons.close_rounded,
                      child: Text(
                        rules.indexerPriorityNames[i],
                        overflow: TextOverflow.ellipsis,
                        style: context.appText.body,
                      ),
                    ),
                if (unknownPriorityNames.isNotEmpty) ...[
                  SizedBox(height: spacing.sm),
                  Text(
                    l10n.downloadSelectionIndexerUnavailableWarning(
                      unknownPriorityNames.join(', '),
                    ),
                    style: context.appText.captionWarning,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _editGroup(
    BuildContext context,
    WidgetRef ref, {
    required bool required,
    int? index,
  }) async {
    final l10n = AppLocalizations.of(context);
    final current = ref.read(downloadSelectionPolicyProvider).value;
    if (current == null) return;
    final groups = required
        ? current.draft.requiredGroups
        : current.draft.preferredGroups;
    final initial = index != null && index >= 0 && index < groups.length
        ? groups[index]
        : null;
    if (index != null && initial == null) return;
    final group = await showDownloadSelectionKeywordGroupEditor(
      context,
      title: index != null
          ? l10n.downloadSelectionEditKeywordGroup
          : required
          ? l10n.downloadSelectionAddRequiredGroup
          : l10n.downloadSelectionAddPreferredGroup,
      initialGroup: initial,
    );
    if (group == null) return;
    _mutate(ref, (r) {
      final next = List<DownloadSelectionKeywordGroupDto>.of(
        required ? r.requiredGroups : r.preferredGroups,
      );
      if (index == null) {
        next.add(group);
      } else if (index < next.length) {
        next[index] = group;
      }
      return required
          ? r.copyWith(requiredGroups: next)
          : r.copyWith(preferredGroups: next);
    });
  }

  Future<void> _editExcludedTerms(
    BuildContext context,
    WidgetRef ref,
    DownloadSelectionRulesDto rules,
  ) async {
    final group = await showDownloadSelectionKeywordGroupEditor(
      context,
      title: AppLocalizations.of(context).downloadSelectionExcludedTerms,
      initialGroup: DownloadSelectionKeywordGroupDto(
        terms: rules.excludedTerms,
      ),
    );
    if (group != null) {
      _mutate(ref, (r) => r.copyWith(excludedTerms: group.terms));
    }
  }

  Future<void> _pickPriorityIndexers(
    BuildContext context,
    WidgetRef ref,
    DownloadSelectionRulesDto rules,
    List<String> availableNames,
  ) async {
    final l10n = AppLocalizations.of(context);
    final result = await showDownloadSelectionIndexerPicker(
      context,
      title: l10n.downloadSelectionPriorityIndexers,
      description: l10n.downloadSelectionPriorityIndexersHint,
      availableNames: availableNames,
      selectedNames: rules.indexerPriorityNames,
      ordered: true,
    );
    if (result != null) {
      _mutate(ref, (r) => r.copyWith(indexerPriorityNames: result));
    }
  }

  static String _rankingLabel(
    AppLocalizations l10n,
    DownloadSelectionRanking ranking,
  ) => switch (ranking) {
    DownloadSelectionRanking.sizeDesc => l10n.downloadSelectionRankingSize,
    DownloadSelectionRanking.seedersDesc =>
      l10n.downloadSelectionRankingSeeders,
    DownloadSelectionRanking.publishedAtDesc =>
      l10n.downloadSelectionRankingPublishedAt,
    DownloadSelectionRanking.indexerPriority =>
      l10n.downloadSelectionRankingIndexerPriority,
  };

  static List<T> _moved<T>(List<T> source, int from, int to) {
    final next = List<T>.of(source);
    next.insert(to, next.removeAt(from));
    return next;
  }

  static List<T> _removedAt<T>(List<T> source, int index) =>
      List<T>.of(source)..removeAt(index);
}
