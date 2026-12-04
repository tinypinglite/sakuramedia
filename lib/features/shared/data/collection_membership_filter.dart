import 'package:sakuramedia/l10n/app_localizations.dart';

/// 跨合集域的「是否已加入合集」筛选条件（时刻 / 切片列表共用）。
enum CollectionMembershipFilter {
  all(apiValue: null),
  collected(apiValue: true),
  uncollected(apiValue: false);

  const CollectionMembershipFilter({required this.apiValue});

  /// 对应后端 `in_collection` 查询参数；`null` 表示不传（全部）。
  final bool? apiValue;

  bool get isFiltered => this != CollectionMembershipFilter.all;

  String label(AppLocalizations l10n) => switch (this) {
    CollectionMembershipFilter.all => l10n.collectionFilterAll,
    CollectionMembershipFilter.collected => l10n.collectionFilterCollected,
    CollectionMembershipFilter.uncollected => l10n.collectionFilterUncollected,
  };
}
