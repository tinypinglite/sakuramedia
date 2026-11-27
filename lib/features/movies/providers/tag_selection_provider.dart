import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/tags_api.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/listing/movie_filter_state.dart';

/// 标签页选择区的 family 身份。
///
/// 根页面与从影片详情跳入的预选标签页使用不同 [instanceKey]，避免临时选择覆盖一级入口。
@immutable
class TagSelectionScope {
  const TagSelectionScope._({
    required this.instanceKey,
    this.actorId,
    this.initialSelectedTagIds = const <int>[],
    this.initialMatchMode = TagMatchMode.or,
    this.preload = true,
  });

  const TagSelectionScope.desktopRoot()
    : this._(instanceKey: 'desktop:tags:list');

  const TagSelectionScope.mobileRoot()
    : this._(instanceKey: 'mobile:tags:list');

  /// 女优详情作品区的标签筛选：只加载该女优的作品标签，首次打开面板时懒加载。
  TagSelectionScope.actor({required int actorId})
    : this._(
        instanceKey: 'actor:tags:$actorId',
        actorId: actorId,
        preload: false,
      );

  const TagSelectionScope.custom({
    required String instanceKey,
    List<int> initialSelectedTagIds = const <int>[],
    TagMatchMode initialMatchMode = TagMatchMode.or,
    bool preload = true,
  }) : this._(
         instanceKey: instanceKey,
         initialSelectedTagIds: initialSelectedTagIds,
         initialMatchMode: initialMatchMode,
         preload: preload,
       );

  TagSelectionScope.desktopDetail({required int initialTagId})
    : this._(
        instanceKey: 'desktop:tags:detail:$initialTagId',
        initialSelectedTagIds: <int>[initialTagId],
      );

  TagSelectionScope.mobileDetail({required int initialTagId})
    : this._(
        instanceKey: 'mobile:tags:detail:$initialTagId',
        initialSelectedTagIds: <int>[initialTagId],
      );

  final String instanceKey;

  /// 非空时从该女优的作品标签接口拉取并按作品数倒序，而非全站标签。
  final int? actorId;
  final List<int> initialSelectedTagIds;
  final TagMatchMode initialMatchMode;

  /// 构建时是否立即拉取全量标签。标签页依赖它保证面板打开即有数据；
  /// 影片库等把目录标签作为附加筛选的页面传 `false`，等面板真正打开再加载。
  final bool preload;

  @override
  bool operator ==(Object other) {
    return other is TagSelectionScope &&
        other.instanceKey == instanceKey &&
        other.actorId == actorId &&
        listEquals(other.initialSelectedTagIds, initialSelectedTagIds) &&
        other.initialMatchMode == initialMatchMode &&
        other.preload == preload;
  }

  @override
  int get hashCode => Object.hash(
    instanceKey,
    actorId,
    Object.hashAll(initialSelectedTagIds),
    initialMatchMode,
    preload,
  );
}

const Object _tagSelectionUnset = Object();

@immutable
class TagSelectionState {
  const TagSelectionState({
    this.allTags = const <TagListItemDto>[],
    this.selectedTagIds = const <int>[],
    this.isLoading = false,
    this.hasLoadedOnce = false,
    this.errorMessage,
    this.searchQuery = '',
    this.expanded = false,
    this.matchMode = TagMatchMode.or,
  });

  final List<TagListItemDto> allTags;
  final List<int> selectedTagIds;
  final bool isLoading;
  final bool hasLoadedOnce;
  final String? errorMessage;
  final String searchQuery;
  final bool expanded;
  final TagMatchMode matchMode;

  bool get isSearching => searchQuery.trim().isNotEmpty;
  int get selectedCount => selectedTagIds.length;
  bool get hasSelection => selectedTagIds.isNotEmpty;
  bool isSelected(int tagId) => selectedTagIds.contains(tagId);

  List<TagListItemDto> get selectedTags {
    final byId = <int, TagListItemDto>{
      for (final tag in allTags) tag.tagId: tag,
    };
    return List<TagListItemDto>.unmodifiable(
      selectedTagIds.map((id) => byId[id]).whereType<TagListItemDto>(),
    );
  }

  /// 按搜索词过滤后的标签云数据，不做数量截断；收起态由面板按数量裁剪。
  List<TagListItemDto> get filteredTags {
    final keyword = searchQuery.trim().toLowerCase();
    if (keyword.isEmpty) {
      return allTags;
    }
    return List<TagListItemDto>.unmodifiable(
      allTags.where((tag) => tag.name.toLowerCase().contains(keyword)),
    );
  }

  TagSelectionState copyWith({
    List<TagListItemDto>? allTags,
    List<int>? selectedTagIds,
    bool? isLoading,
    bool? hasLoadedOnce,
    Object? errorMessage = _tagSelectionUnset,
    String? searchQuery,
    bool? expanded,
    TagMatchMode? matchMode,
  }) {
    return TagSelectionState(
      allTags: List<TagListItemDto>.unmodifiable(allTags ?? this.allTags),
      selectedTagIds: List<int>.unmodifiable(
        selectedTagIds ?? this.selectedTagIds,
      ),
      isLoading: isLoading ?? this.isLoading,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      errorMessage: identical(errorMessage, _tagSelectionUnset)
          ? this.errorMessage
          : errorMessage as String?,
      searchQuery: searchQuery ?? this.searchQuery,
      expanded: expanded ?? this.expanded,
      matchMode: matchMode ?? this.matchMode,
    );
  }
}

/// 标签云及选择草稿（同步 Notifier，保留旧数据 + loading/error 复合态）。
final tagSelectionProvider = NotifierProvider.autoDispose
    .family<TagSelection, TagSelectionState, TagSelectionScope>(
      TagSelection.new,
    );

class TagSelection extends Notifier<TagSelectionState> {
  TagSelection(this.scope);

  final TagSelectionScope scope;

  @override
  TagSelectionState build() {
    if (scope.preload) {
      Future<void>.microtask(load);
    }
    return TagSelectionState(
      selectedTagIds: scope.initialSelectedTagIds,
      matchMode: scope.initialMatchMode,
    );
  }

  Future<void> load() async {
    final actorId = scope.actorId;
    if (state.isLoading || (actorId != null && state.hasLoadedOnce)) {
      return;
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final List<TagListItemDto> tags;
      if (actorId != null) {
        final raw = await ref
            .read(actorsApiProvider)
            .getActorTags(actorId: actorId);
        tags = List<TagListItemDto>.of(raw)
          ..sort((left, right) {
            final countOrder = right.movieCount.compareTo(left.movieCount);
            return countOrder != 0
                ? countOrder
                : left.name.compareTo(right.name);
          });
      } else {
        tags = await ref.read(tagsApiProvider).getTags();
      }
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        allTags: tags,
        isLoading: false,
        hasLoadedOnce: true,
        errorMessage: null,
      );
    } catch (error) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: ref.apiErrorMessage(
          error,
          fallback: ref.read(appLocalizationsProvider).errorTagLoadFailed,
        ),
      );
    }
  }

  Future<void> retry() => load();

  void setQuery(String value) {
    if (state.searchQuery != value) {
      state = state.copyWith(searchQuery: value);
    }
  }

  void toggleExpanded() => state = state.copyWith(expanded: !state.expanded);

  void setMatchMode(TagMatchMode mode) {
    if (state.matchMode != mode) {
      state = state.copyWith(matchMode: mode);
    }
  }

  void toggle(int tagId) {
    final next = List<int>.of(state.selectedTagIds);
    if (!next.remove(tagId)) {
      next.add(tagId);
    }
    state = state.copyWith(selectedTagIds: next);
  }

  void remove(int tagId) {
    final next = List<int>.of(state.selectedTagIds);
    if (next.remove(tagId)) {
      state = state.copyWith(selectedTagIds: next);
    }
  }

  void clear() {
    if (state.hasSelection) {
      state = state.copyWith(selectedTagIds: const <int>[]);
    }
  }

  /// 恢复一组已应用的选择；浏览态取消时用它回滚草稿。
  void replaceSelection(List<int> tagIds, {TagMatchMode? matchMode}) {
    state = state.copyWith(selectedTagIds: tagIds, matchMode: matchMode);
  }
}
