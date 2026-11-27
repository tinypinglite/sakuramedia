import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/providers/actor_summary_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/navigation/app_sort_menu_button.dart';

/// 女优列表的搜索入口：只占一个图标位，点击就地展开搜索框。
class ActorListSearchToggle extends StatelessWidget {
  const ActorListSearchToggle({
    super.key,
    required this.isActive,
    required this.onTap,
    required this.tooltip,
  });

  final bool isActive;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return AppGlassIconButton(
      icon: Icons.search_rounded,
      tooltip: tooltip,
      semanticLabel: tooltip,
      foregroundColor: isActive ? Theme.of(context).colorScheme.primary : null,
      onPressed: onTap,
    );
  }
}

/// 女优列表就地展开的搜索输入框：插入即自动聚焦，有内容时显示清空按钮。
class ActorListSearchField extends StatefulWidget {
  const ActorListSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.fieldKey,
    this.clearButtonKey,
    this.hintText,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;
  final Key? clearButtonKey;
  final String? hintText;

  @override
  State<ActorListSearchField> createState() => _ActorListSearchFieldState();
}

class _ActorListSearchFieldState extends State<ActorListSearchField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleControllerChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppTextField(
      fieldKey: widget.fieldKey,
      controller: widget.controller,
      focusNode: _focusNode,
      hintText: widget.hintText ?? l10n.widgetActorSearchHint,
      contentPadding: EdgeInsets.symmetric(
        horizontal: context.appFormTokens.fieldHorizontalPadding,
        vertical: context.appSpacing.sm,
      ),
      tightSuffix: true,
      suffix: widget.controller.text.isEmpty
          ? null
          : AppIconButton(
              key: widget.clearButtonKey,
              icon: const Icon(Icons.close_rounded),
              tooltip: l10n.widgetActorClearSearch,
              semanticLabel: l10n.widgetActorClearSearch,
              size: AppIconButtonSize.mini,
              onPressed: () {
                widget.controller.clear();
                widget.onChanged('');
              },
            ),
      onChanged: widget.onChanged,
    );
  }
}

/// 女优列表的排序入口适配器；搜索态下按相关度排序并禁用。
class ActorSortMenuButton extends StatelessWidget {
  const ActorSortMenuButton({
    super.key,
    required this.filterState,
    required this.onChanged,
    this.useDrawer = false,
    this.glassGrouped = false,
    this.iconOnly = false,
    this.keyPrefix = 'actors',
    this.triggerKey,
    this.panelKey,
    this.drawerKey,
  });

  final ActorFilterState filterState;
  final ValueChanged<ActorFilterState> onChanged;
  final bool useDrawer;
  final bool glassGrouped;
  final bool iconOnly;
  final String keyPrefix;
  final Key? triggerKey;
  final Key? panelKey;
  final Key? drawerKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searching = filterState.isSearching;
    final relevance = filterState.usesRelevanceSort;
    return AppSortMenuButton<ActorSortField>(
      fields: ActorSortField.values,
      selectedField: filterState.sortField,
      fieldLabelBuilder: (value) => value.label(AppLocalizations.of(context)),
      onFieldChanged: (value) =>
          onChanged(filterState.copyWith(sortField: value!)),
      selectedDirection: filterState.sortDirection,
      onDirectionChanged: (value) =>
          onChanged(filterState.copyWith(sortDirection: value)),
      useDrawer: useDrawer,
      glassGrouped: glassGrouped,
      iconOnly: iconOnly,
      enabled: !searching,
      triggerLabel: relevance ? l10n.widgetActorSortRelevance : null,
      tooltip: relevance
          ? l10n.widgetActorSortRelevanceTooltip
          : (searching
                ? l10n.widgetActorSortDisabledWhileSearching
                : l10n.widgetActorSort),
      triggerKey: triggerKey,
      panelKey: panelKey,
      drawerKey: drawerKey,
      fieldKeyBuilder: (value) => Key('$keyPrefix-sort-field-${value.name}'),
      directionKeyBuilder: (value) =>
          Key('$keyPrefix-sort-direction-${value.name}'),
    );
  }
}
