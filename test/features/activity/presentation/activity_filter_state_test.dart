import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/format/sort_direction.dart';
import 'package:sakuramedia/features/activity/providers/activity_center_provider.dart';

void main() {
  group('ActivityTaskFilterState 排序与筛选分离', () {
    test('默认排序状态', () {
      const state = ActivityTaskFilterState.initial;
      expect(state.sortField, ActivityTaskSortField.startedAt);
      expect(state.sortDirection, SortDirection.desc);
      expect(state.sortApiValue, 'started_at:desc');
      expect(state.hasActiveFilters, isFalse);
    });

    test('只改排序不算已筛选', () {
      final state = ActivityTaskFilterState.initial.copyWith(
        sortDirection: SortDirection.asc,
      );
      expect(state.hasActiveFilters, isFalse);
      expect(state.sortDirection, SortDirection.asc);
    });

    test('字段与方向可以组合成完整排序值', () {
      final state = ActivityTaskFilterState.initial.copyWith(
        sortField: ActivityTaskSortField.updatedAt,
        sortDirection: SortDirection.asc,
      );
      expect(state.sortApiValue, 'updated_at:asc');
    });

    test('resetFilters 保留排序', () {
      final state = ActivityTaskFilterState.initial.copyWith(
        sortField: ActivityTaskSortField.createdAt,
        state: 'failed',
        taskKey: 'movie_import',
      );
      final reset = state.resetFilters();
      expect(reset.hasActiveFilters, isFalse);
      expect(reset.sortApiValue, 'created_at:desc');
    });
  });
}
