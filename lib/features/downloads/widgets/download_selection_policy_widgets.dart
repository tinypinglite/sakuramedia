import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/data/download_selection_policy_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_header.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_badge.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/overlays/app_action_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';

enum DownloadSelectionRowStyle { groupCard, rankingCard, plain }

enum _PolicyRowAction { moveUp, moveDown, edit, remove }

List<String> findUnavailableIndexerNames(
  Iterable<String> names,
  Set<String>? availableLower,
) {
  if (availableLower == null) return const <String>[];
  return names
      .where((name) => !availableLower.contains(name.toLowerCase()))
      .toList(growable: false);
}

class DownloadSelectionSectionPadding extends StatelessWidget {
  const DownloadSelectionSectionPadding({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.md,
      ),
      child: child,
    );
  }
}

class DownloadSelectionStringPills extends StatelessWidget {
  const DownloadSelectionStringPills({
    super.key,
    required this.values,
    required this.emptyLabel,
    this.warningNames = const <String>{},
  });

  final List<String> values;
  final String emptyLabel;
  final Set<String> warningNames;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return Text(emptyLabel, style: context.appText.captionMuted);
    }
    return Wrap(
      spacing: context.appSpacing.sm,
      runSpacing: context.appSpacing.xs,
      children: [
        for (final value in values)
          AppPill(
            label: value,
            tone: warningNames.contains(value)
                ? AppPillTone.warning
                : AppPillTone.neutral,
            size: AppPillSize.compact,
          ),
      ],
    );
  }
}

/// 下载选源中关键字组、排序项与优先索引器共用的可排序行外壳。
///
/// 通过可空回调表达动作可用性，避免额外的 `can*` 布尔开关透传。
class DownloadSelectionPolicyRow extends StatelessWidget {
  const DownloadSelectionPolicyRow({
    super.key,
    required this.index,
    required this.actionTitle,
    required this.keyPrefix,
    required this.mobile,
    required this.child,
    this.badgeLabel,
    this.ordered = true,
    this.onMoveUp,
    this.onMoveDown,
    this.onEdit,
    this.onRemove,
    this.style = DownloadSelectionRowStyle.plain,
    this.removeIcon = Icons.delete_outline,
  });

  final int index;
  final String actionTitle;
  final String keyPrefix;
  final bool mobile;
  final Widget child;
  final String? badgeLabel;
  final bool ordered;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;
  final DownloadSelectionRowStyle style;
  final IconData removeIcon;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final row = Row(
      crossAxisAlignment: style == DownloadSelectionRowStyle.plain
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        AppBadge(
          label: badgeLabel ?? '${index + 1}',
          size: AppBadgeSize.compact,
          tone: AppBadgeTone.neutral,
        ),
        SizedBox(width: context.appSpacing.sm),
        Expanded(child: child),
        if (mobile)
          AppIconButton(
            key: Key('$keyPrefix-more-$index'),
            tooltip: MaterialLocalizations.of(context).showMenuTooltip,
            size: AppIconButtonSize.regular,
            onPressed: () => unawaited(_showActions(context)),
            icon: const Icon(Icons.more_horiz_rounded),
          )
        else ...[
          if (ordered) ...[
            AppIconButton(
              key: Key('$keyPrefix-up-$index'),
              tooltip: l10n.commonMoveUp,
              size: AppIconButtonSize.mini,
              onPressed: onMoveUp,
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
            AppIconButton(
              key: Key('$keyPrefix-down-$index'),
              tooltip: l10n.commonMoveDown,
              size: AppIconButtonSize.mini,
              onPressed: onMoveDown,
              icon: const Icon(Icons.arrow_downward_rounded),
            ),
          ],
          if (onEdit != null)
            AppIconButton(
              key: Key('$keyPrefix-edit-$index'),
              tooltip: l10n.commonEdit,
              size: AppIconButtonSize.mini,
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
          AppIconButton(
            key: Key('$keyPrefix-remove-$index'),
            tooltip: l10n.commonDelete,
            size: AppIconButtonSize.mini,
            onPressed: onRemove,
            icon: Icon(removeIcon),
          ),
        ],
      ],
    );
    return switch (style) {
      DownloadSelectionRowStyle.groupCard => Container(
        padding: EdgeInsets.all(context.appSpacing.md),
        decoration: BoxDecoration(
          color: context.appColors.surfaceMuted,
          borderRadius: context.appRadius.mdBorder,
        ),
        child: row,
      ),
      DownloadSelectionRowStyle.rankingCard => Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.appSpacing.md,
          vertical: context.appSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: context.appColors.surfaceMuted,
          borderRadius: context.appRadius.mdBorder,
        ),
        child: row,
      ),
      DownloadSelectionRowStyle.plain => Padding(
        padding: EdgeInsets.only(bottom: context.appSpacing.xs),
        child: row,
      ),
    };
  }

  Future<void> _showActions(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final action = await showAppActionMenu<_PolicyRowAction>(
      context: context,
      presentation: AppMenuPresentation.bottomDrawer,
      drawerKey: Key('$keyPrefix-actions-$index'),
      title: actionTitle,
      items: <AppMenuItem<_PolicyRowAction>>[
        AppMenuItem(
          value: _PolicyRowAction.moveUp,
          label: l10n.commonMoveUp,
          icon: Icons.arrow_upward_rounded,
          enabled: ordered && onMoveUp != null,
        ),
        AppMenuItem(
          value: _PolicyRowAction.moveDown,
          label: l10n.commonMoveDown,
          icon: Icons.arrow_downward_rounded,
          enabled: ordered && onMoveDown != null,
        ),
        if (onEdit != null)
          AppMenuItem(
            value: _PolicyRowAction.edit,
            label: l10n.commonEdit,
            icon: Icons.edit_outlined,
          ),
        AppMenuItem(
          value: _PolicyRowAction.remove,
          label: l10n.commonDelete,
          icon: Icons.delete_outline_rounded,
          tone: AppTextTone.error,
          enabled: onRemove != null,
        ),
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case _PolicyRowAction.moveUp:
        onMoveUp?.call();
      case _PolicyRowAction.moveDown:
        onMoveDown?.call();
      case _PolicyRowAction.edit:
        onEdit?.call();
      case _PolicyRowAction.remove:
        onRemove?.call();
      case null:
        break;
    }
  }
}

class DownloadSelectionKeywordGroupList extends StatelessWidget {
  const DownloadSelectionKeywordGroupList({
    super.key,
    required this.title,
    required this.description,
    required this.groups,
    required this.addLabel,
    required this.mobile,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
    this.onMove,
  });

  final String title;
  final String description;
  final List<DownloadSelectionKeywordGroupDto> groups;
  final String addLabel;
  final bool mobile;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onRemove;
  final void Function(int from, int to)? onMove;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final ordered = onMove != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: context.appText.bodyMid),
        SizedBox(height: spacing.xs),
        Text(description, style: context.appText.captionMuted),
        if (groups.isNotEmpty) SizedBox(height: spacing.sm),
        for (var index = 0; index < groups.length; index++) ...[
          if (index > 0) SizedBox(height: spacing.sm),
          _buildGroupRow(context, index, groups[index], ordered, l10n, spacing),
        ],
        SizedBox(height: spacing.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            label: addLabel,
            size: AppButtonSize.xSmall,
            icon: const Icon(Icons.add_rounded),
            onPressed: onAdd,
          ),
        ),
      ],
    );
  }

  Widget _buildGroupRow(
    BuildContext context,
    int index,
    DownloadSelectionKeywordGroupDto group,
    bool ordered,
    AppLocalizations l10n,
    AppSpacing spacing,
  ) {
    final label = group.label?.trim();
    final hasLabel = label != null && label.isNotEmpty;
    return DownloadSelectionPolicyRow(
      index: index,
      actionTitle: hasLabel
          ? label
          : l10n.downloadSelectionGroupNumber(index + 1),
      keyPrefix: 'download-selection-group',
      mobile: mobile,
      ordered: ordered,
      badgeLabel: ordered
          ? '${index + 1}'
          : l10n.downloadSelectionGroupNumber(index + 1),
      onMoveUp: ordered && index > 0 ? () => onMove!(index, index - 1) : null,
      onMoveDown: ordered && index < groups.length - 1
          ? () => onMove!(index, index + 1)
          : null,
      onEdit: () => onEdit(index),
      onRemove: () => onRemove(index),
      style: DownloadSelectionRowStyle.groupCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            hasLabel ? label : l10n.downloadSelectionUnnamedGroup,
            style: context.appText.bodyMid,
          ),
          SizedBox(height: spacing.xs),
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: [
              for (final term in group.terms)
                AppPill(label: term, size: AppPillSize.compact),
            ],
          ),
        ],
      ),
    );
  }
}

Future<List<String>?> showDownloadSelectionIndexerPicker(
  BuildContext context, {
  required String title,
  required String description,
  required List<String> availableNames,
  required List<String> selectedNames,
  bool ordered = false,
}) {
  return showAppAdaptiveModal<List<String>>(
    context: context,
    modalKey: const Key('download-selection-indexer-picker'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    mobileHeightFactor: 0.82,
    showDesktopCloseButton: true,
    builder: (_) => _DownloadSelectionIndexerPicker(
      title: title,
      description: description,
      availableNames: availableNames,
      selectedNames: selectedNames,
      ordered: ordered,
    ),
  );
}

class _DownloadSelectionIndexerPicker extends StatefulWidget {
  const _DownloadSelectionIndexerPicker({
    required this.title,
    required this.description,
    required this.availableNames,
    required this.selectedNames,
    required this.ordered,
  });

  final String title;
  final String description;
  final List<String> availableNames;
  final List<String> selectedNames;
  final bool ordered;

  @override
  State<_DownloadSelectionIndexerPicker> createState() =>
      _DownloadSelectionIndexerPickerState();
}

class _DownloadSelectionIndexerPickerState
    extends State<_DownloadSelectionIndexerPicker> {
  late final List<String> _options;
  late final List<String> _selected;
  late final Set<String> _availableLower;

  @override
  void initState() {
    super.initState();
    _availableLower = widget.availableNames
        .map((item) => item.toLowerCase())
        .toSet();
    final canonicalByLower = <String, String>{};
    for (final name in <String>[
      ...widget.selectedNames,
      ...widget.availableNames,
    ]) {
      final trimmed = name.trim();
      if (trimmed.isNotEmpty) {
        canonicalByLower.putIfAbsent(trimmed.toLowerCase(), () => trimmed);
      }
    }
    _options = canonicalByLower.values.toList(growable: false);
    _selected = <String>[
      for (final name in widget.selectedNames)
        ?canonicalByLower[name.trim().toLowerCase()],
    ];
  }

  void _toggle(String name) {
    final index = _selected.indexWhere(
      (item) => item.toLowerCase() == name.toLowerCase(),
    );
    setState(() {
      if (index >= 0) {
        _selected.removeAt(index);
      } else {
        _selected.add(name);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    final body = _options.isEmpty
        ? AppPickerIosState(message: l10n.downloadSelectionNoIndexers)
        : isDrawer
        ? AppBottomDrawerScrollRegion(
            builder: (context, controller) =>
                _buildList(context, l10n, controller),
          )
        : _buildList(context, l10n, null);
    return Column(
      mainAxisSize: isDrawer ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isDrawer) SizedBox(height: spacing.lg),
        AppPickerHeader(
          title: widget.title,
          description: widget.description,
          onDone: () => Navigator.of(context).pop(List<String>.from(_selected)),
          doneKey: const Key('download-selection-indexer-picker-done'),
        ),
        SizedBox(height: spacing.lg),
        AppPickerListFrame(isDrawer: isDrawer, child: body),
      ],
    );
  }

  Widget _buildList(
    BuildContext context,
    AppLocalizations l10n,
    ScrollController? scrollController,
  ) {
    return SingleChildScrollView(
      controller: scrollController,
      child: AppPickerIosSection(
        header: Row(
          children: [
            Expanded(
              child: Text(
                l10n.commonSelectedCount(_selected.length),
                style: context.appText.captionMuted,
              ),
            ),
            AppPickerIosActionButton(
              key: const Key('download-selection-indexer-picker-clear'),
              label: l10n.downloadSelectionClearSelection,
              onPressed: _selected.isEmpty
                  ? null
                  : () => setState(_selected.clear),
            ),
          ],
        ),
        children: [
          for (final name in _options)
            Builder(
              builder: (context) {
                final selectedIndex = _selected.indexWhere(
                  (item) => item.toLowerCase() == name.toLowerCase(),
                );
                final available = _availableLower.contains(name.toLowerCase());
                return AppPickerIosRow(
                  optionKey: Key('download-selection-indexer-option-$name'),
                  selected: selectedIndex >= 0,
                  showCheckmark: true,
                  onTap: () => _toggle(name),
                  title: available
                      ? name
                      : l10n.downloadSelectionIndexerUnavailable(name),
                  trailingText: widget.ordered && selectedIndex >= 0
                      ? '${selectedIndex + 1}'
                      : null,
                );
              },
            ),
        ],
      ),
    );
  }
}

Future<DownloadSelectionKeywordGroupDto?>
showDownloadSelectionKeywordGroupEditor(
  BuildContext context, {
  required String title,
  DownloadSelectionKeywordGroupDto? initialGroup,
}) {
  return showAppAdaptiveModal<DownloadSelectionKeywordGroupDto>(
    context: context,
    modalKey: const Key('download-selection-keyword-group-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthSm,
    mobileHeightFactor: 0.72,
    builder: (_) => _DownloadSelectionKeywordGroupEditor(
      title: title,
      initialGroup: initialGroup,
    ),
  );
}

class _DownloadSelectionKeywordGroupEditor extends StatefulWidget {
  const _DownloadSelectionKeywordGroupEditor({
    required this.title,
    this.initialGroup,
  });

  final String title;
  final DownloadSelectionKeywordGroupDto? initialGroup;

  @override
  State<_DownloadSelectionKeywordGroupEditor> createState() =>
      _DownloadSelectionKeywordGroupEditorState();
}

class _DownloadSelectionKeywordGroupEditorState
    extends State<_DownloadSelectionKeywordGroupEditor> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelController;
  late final TextEditingController _termsController;

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(
      text: widget.initialGroup?.label ?? '',
    );
    _termsController = TextEditingController(
      text: widget.initialGroup?.terms.join('\n') ?? '',
    );
  }

  @override
  void dispose() {
    _labelController.dispose();
    _termsController.dispose();
    super.dispose();
  }

  List<String> _parseTerms() {
    final seen = <String>{};
    return <String>[
      for (final line in _termsController.text.split(RegExp(r'\r?\n')))
        if (line.trim() case final term
            when term.isNotEmpty && seen.add(term.toLowerCase()))
          term,
    ];
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final label = _labelController.text.trim();
    Navigator.of(context).pop(
      DownloadSelectionKeywordGroupDto(
        label: label.isEmpty ? null : label,
        terms: _parseTerms(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: context.appText.subtitle),
          SizedBox(height: spacing.xs),
          Text(
            l10n.downloadSelectionKeywordGroupEditorHint,
            style: context.appText.captionMuted,
          ),
          SizedBox(height: spacing.lg),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    fieldKey: const Key(
                      'download-selection-keyword-group-label',
                    ),
                    controller: _labelController,
                    label: l10n.downloadSelectionKeywordGroupLabel,
                    hintText: l10n.downloadSelectionKeywordGroupLabelHint,
                    maxLines: 1,
                  ),
                  SizedBox(height: spacing.md),
                  AppTextField(
                    fieldKey: const Key(
                      'download-selection-keyword-group-terms',
                    ),
                    controller: _termsController,
                    label: l10n.downloadSelectionTermsLabel,
                    hintText: l10n.downloadSelectionTermsHint,
                    helperText: l10n.downloadSelectionTermsHelper,
                    minLines: 5,
                    maxLines: 9,
                    validator: (_) => _parseTerms().isEmpty
                        ? l10n.downloadSelectionTermsRequired
                        : null,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: spacing.lg),
          AppModalActionRow(
            submitKey: const Key('download-selection-keyword-group-save'),
            submitLabel: l10n.commonSave,
            showCancel: false,
            equalWidth: AppAdaptiveModalShellScope.maybeIsDrawer(context),
            onSubmit: _submit,
          ),
        ],
      ),
    );
  }
}
