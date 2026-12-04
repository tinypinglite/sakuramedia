import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/moments/data/moment_listing_models.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_choice_section.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

/// 弹出移动端时刻筛选底部抽屉，即时生效，支持重置筛选条件（保留当前排序）。
Future<void> showMobileMomentFilterDrawer(
  BuildContext context, {
  required MomentsFilter current,
  required ValueChanged<MomentsFilter> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    maxHeightFactor: 0.65,
    builder: (sheetContext) => AppMobileFilterDrawer<MomentsFilter>(
      current: current,
      initial: (
        sortOrder: current.sortOrder,
        kindFilter: MomentKindFilter.jav,
        collectionMembership: CollectionMembershipFilter.all,
      ),
      resetBuilder: (local) => (
        sortOrder: local.sortOrder,
        kindFilter: MomentKindFilter.jav,
        collectionMembership: CollectionMembershipFilter.all,
      ),
      isDefault: (value) =>
          value.kindFilter == MomentKindFilter.jav &&
          !value.collectionMembership.isFiltered,
      onChanged: onChanged,
      contentBuilder: (context, local, onApply) {
        final l10n = AppLocalizations.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppFilterOptionSection<MomentKindFilter>(
              title: l10n.momentFilterKindTitle,
              options: MomentKindFilter.values,
              selectedValue: local.kindFilter,
              labelBuilder: (value) => value.label(l10n),
              onSelected: (next) => onApply((
                sortOrder: local.sortOrder,
                kindFilter: next,
                collectionMembership: local.collectionMembership,
              )),
            ),
            SizedBox(height: context.appSpacing.lg),
            AppFilterOptionSection<CollectionMembershipFilter>(
              title: l10n.collectionFilterSectionTitle,
              options: CollectionMembershipFilter.values,
              selectedValue: local.collectionMembership,
              labelBuilder: (value) => value.label(l10n),
              onSelected: (next) => onApply((
                sortOrder: local.sortOrder,
                kindFilter: local.kindFilter,
                collectionMembership: next,
              )),
            ),
            SizedBox(height: context.appSpacing.lg),
            AppFilterOptionSection<MomentSortOrder>(
              title: l10n.momentFilterSortTitle,
              options: MomentSortOrder.values,
              selectedValue: local.sortOrder,
              labelBuilder: (value) => value.label(l10n),
              onSelected: (next) => onApply((
                sortOrder: next,
                kindFilter: local.kindFilter,
                collectionMembership: local.collectionMembership,
              )),
            ),
          ],
        );
      },
    ),
  );
}
