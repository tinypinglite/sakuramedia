import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/features/movies/presentation/controllers/listing/movie_filter_state.dart';
import 'package:sakuramedia/features/tags/data/tag_list_item_dto.dart';
import 'package:sakuramedia/features/tags/presentation/providers/tag_selection_scope.dart';
import 'package:sakuramedia/features/tags/presentation/providers/tag_selection_state.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';

/// 标签云及选择草稿。
///
/// 使用同步 Notifier 保留旧控制器的复合态（旧数据 + loading/error），根页面按
/// scope 的 cacheKey 交给 RiverpodPageCache 限量保活；详情预选页则 autoDispose。
final tagSelectionProvider = NotifierProvider.autoDispose
    .family<TagSelection, TagSelectionState, TagSelectionScope>(
      TagSelection.new,
    );

class TagSelection extends Notifier<TagSelectionState> {
  TagSelection(this.scope);

  final TagSelectionScope scope;

  KeepAliveLink? _cacheLink;
  bool _disposed = false;

  KeepAliveLink? get cacheLink => _cacheLink;

  @override
  TagSelectionState build() {
    if (scope.cacheKey != null) {
      _cacheLink ??= ref.keepAlive();
    }
    ref.onDispose(() => _disposed = true);
    final initial = TagSelectionState(
      selectedTagIds: scope.initialSelectedTagIds,
      matchMode: scope.initialMatchMode,
    );
    if (scope.preload) {
      Future<void>.microtask(load);
    }
    return initial;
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
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        allTags: tags,
        isLoading: false,
        hasLoadedOnce: true,
        errorMessage: null,
      );
    } catch (error) {
      if (_disposed) {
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
    if (state.searchQuery == value) {
      return;
    }
    state = state.copyWith(searchQuery: value);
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
    final next = List<int>.of(state.selectedTagIds)..remove(tagId);
    if (next.length != state.selectedTagIds.length) {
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
    state = state.copyWith(
      selectedTagIds: List<int>.unmodifiable(tagIds),
      matchMode: matchMode,
    );
  }
}
