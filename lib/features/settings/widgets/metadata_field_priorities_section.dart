import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/settings/data/config_api.dart';
import 'package:sakuramedia/features/settings/providers/settings_providers.dart';
import 'package:sakuramedia/features/settings/widgets/advanced_settings_cards.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_mobile_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_section_error.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';

/// 6 槽位元数据字段优先源配置卡片（实时生效，无需重启）。
class MetadataFieldPrioritiesSection extends ConsumerStatefulWidget {
  const MetadataFieldPrioritiesSection({
    super.key,
    required this.sources,
    this.mobile,
    this.onDirtyChanged,
    this.onSavingChanged,
  });

  final List<MetadataSourceDto> sources;
  final bool? mobile;
  final ValueChanged<bool>? onDirtyChanged;
  final ValueChanged<bool>? onSavingChanged;

  @override
  ConsumerState<MetadataFieldPrioritiesSection> createState() =>
      _MetadataFieldPrioritiesSectionState();
}

class _MetadataFieldPrioritiesSectionState
    extends ConsumerState<MetadataFieldPrioritiesSection> {
  Map<MetadataFieldGroup, String?>? _draft;
  bool _saving = false;
  bool _reportedDirty = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);
  bool get _dirty => _draft != null;

  void _reportDirty(bool dirty) {
    if (_reportedDirty == dirty) return;
    _reportedDirty = dirty;
    widget.onDirtyChanged?.call(dirty);
  }

  List<MetadataSourceDto> _eligibleSources(MetadataFieldGroup group) {
    return widget.sources
        .where((source) => source.supportsFieldGroup(group))
        .toList();
  }

  String? _availablePluginId(String? pluginId, MetadataFieldGroup group) {
    if (pluginId == null || pluginId.isEmpty) return null;
    final eligible = _eligibleSources(group);
    return eligible.any((source) => source.pluginId == pluginId)
        ? pluginId
        : null;
  }

  void _selectSlot(
    MetadataFieldGroup group,
    String? pluginId,
    MetadataFieldPrioritiesDto saved,
  ) {
    final next = Map<MetadataFieldGroup, String?>.of(
      _draft ??
          <MetadataFieldGroup, String?>{
            for (final slot in MetadataFieldGroup.values)
              slot: _availablePluginId(saved.preferredPluginIdFor(slot), slot),
          },
    );
    next[group] = pluginId;
    final isChanged = MetadataFieldGroup.values.any(
      (slot) => next[slot] != saved.preferredPluginIdFor(slot),
    );
    setState(() => _draft = isChanged ? next : null);
    _reportDirty(isChanged);
  }

  Future<void> _save() async {
    final draft = _draft;
    if (_saving || draft == null) return;
    setState(() => _saving = true);
    widget.onSavingChanged?.call(true);

    final payload = MetadataFieldPrioritiesDto(
      priorities: <MetadataFieldGroup, List<String>>{
        for (final group in MetadataFieldGroup.values)
          group: switch (_availablePluginId(draft[group], group)) {
            final pluginId? => <String>[pluginId],
            null => const <String>[],
          },
      },
    );

    try {
      await ref.read(metadataFieldPrioritiesProvider.notifier).save(payload);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _draft = null;
      });
      widget.onSavingChanged?.call(false);
      _reportDirty(false);
      showToast(_l10n.metadataFieldPrioritiesSaved, tone: AppToastTone.success);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      widget.onSavingChanged?.call(false);
      showToast(
        apiErrorMessage(
          error,
          fallback: _l10n.metadataFieldPrioritiesSaveFailed,
          l10n: _l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<MetadataFieldPrioritiesDto>>(
      metadataFieldPrioritiesProvider,
      (prev, next) {
        if (next is AsyncLoading && _draft != null) {
          setState(() => _draft = null);
          _reportDirty(false);
        }
      },
    );

    final asyncPriorities = ref.watch(metadataFieldPrioritiesProvider);
    if (asyncPriorities.hasError && !asyncPriorities.hasValue) {
      final isMobile =
          widget.mobile ??
          AppPlatformScope.maybeOf(context) == AppPlatform.mobile;
      final message = apiErrorMessage(
        asyncPriorities.error!,
        fallback: _l10n.metadataFieldPrioritiesLoadFailed,
        l10n: _l10n,
      );
      Future<void> retry() =>
          ref.read(metadataFieldPrioritiesProvider.notifier).reload();
      return isMobile
          ? AppMobileSectionError(
              title: _l10n.metadataFieldPrioritiesTitle,
              message: message,
              onRetry: retry,
            )
          : AppSectionError(
              title: _l10n.metadataFieldPrioritiesTitle,
              message: message,
              onRetry: retry,
            );
    }

    final isLoading = asyncPriorities.isLoading && !asyncPriorities.hasValue;
    final saved = asyncPriorities.value ?? const MetadataFieldPrioritiesDto();

    return AppSkeletonizer(
      enabled: isLoading,
      child: _buildCard(context, saved: saved, loading: isLoading),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required MetadataFieldPrioritiesDto saved,
    required bool loading,
  }) {
    final spacing = context.appSpacing;
    final unavailableWarnings = <String>[
      for (final group in MetadataFieldGroup.values)
        if (saved.preferredPluginIdFor(group) case final pluginId?
            when _availablePluginId(pluginId, group) == null)
          _l10n.metadataFieldPrioritiesSourceUnavailable(
            _slotLabel(group, _l10n),
            pluginId,
          ),
    ];

    return AppContentCard(
      key: const Key('metadata-field-priorities-card'),
      title: _l10n.metadataFieldPrioritiesTitle,
      headerTrailing: _dirty
          ? AppPill(label: _l10n.configUnsavedBadge, tone: AppPillTone.warning)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _l10n.metadataFieldPrioritiesDescription,
            style: context.appText.caption,
          ),
          SizedBox(height: spacing.md),
          if (!loading && widget.sources.isEmpty)
            AppEmptyState(
              icon: Icons.extension_off_outlined,
              message: _l10n.metadataFieldPrioritiesEmpty,
            )
          else ...[
            for (final warning in unavailableWarnings) ...[
              Text(warning, style: context.appText.captionWarning),
              SizedBox(height: spacing.sm),
            ],
            AdvancedSettingsFieldGrid(
              children: [
                for (final group in MetadataFieldGroup.values)
                  _buildSlotPicker(
                    group: group,
                    saved: saved,
                    loading: loading,
                  ),
              ],
            ),
            SizedBox(height: spacing.lg),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(
                label: _l10n.metadataFieldPrioritiesSave,
                variant: AppButtonVariant.primary,
                isLoading: _saving,
                onPressed: _dirty && !loading && !_saving ? _save : null,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSlotPicker({
    required MetadataFieldGroup group,
    required MetadataFieldPrioritiesDto saved,
    required bool loading,
  }) {
    final eligible = _eligibleSources(group);
    final label = _slotLabel(group, _l10n);
    if (eligible.isEmpty) {
      return AppSelectField<String?>(
        label: label,
        value: null,
        onChanged: null,
        items: <DropdownMenuItem<String?>>[
          DropdownMenuItem<String?>(
            value: null,
            child: Text(_l10n.metadataFieldPrioritiesNoEligibleSource),
          ),
        ],
      );
    }

    final currentValue = _draft != null
        ? _availablePluginId(_draft![group], group)
        : _availablePluginId(saved.preferredPluginIdFor(group), group);
    return AppSelectField<String?>(
      label: label,
      value: currentValue,
      onChanged: loading || _saving
          ? null
          : (next) => _selectSlot(group, next, saved),
      items: <DropdownMenuItem<String?>>[
        DropdownMenuItem<String?>(
          value: null,
          child: Text(_l10n.metadataFieldPrioritiesFollowGlobal),
        ),
        for (final source in eligible)
          DropdownMenuItem<String?>(
            value: source.pluginId,
            child: Text(source.displayName),
          ),
      ],
    );
  }
}

String _slotLabel(MetadataFieldGroup group, AppLocalizations l10n) {
  return switch (group) {
    MetadataFieldGroup.base => l10n.metadataFieldPrioritiesSlotBase,
    MetadataFieldGroup.title => l10n.metadataFieldPrioritiesSlotTitle,
    MetadataFieldGroup.summary => l10n.metadataFieldPrioritiesSlotSummary,
    MetadataFieldGroup.images => l10n.metadataFieldPrioritiesSlotImages,
    MetadataFieldGroup.actors => l10n.metadataFieldPrioritiesSlotActors,
    MetadataFieldGroup.tags => l10n.metadataFieldPrioritiesSlotTags,
  };
}
