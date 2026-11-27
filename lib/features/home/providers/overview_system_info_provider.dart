import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';

/// 单个媒体库的容量拆分：SakuraMedia 占用 / 其他占用 / 空闲。
typedef StorageUsageBreakdown = ({
  int sakuraBytes,
  int otherBytes,
  int freeBytes,
});

/// provider 容量可用时拆分三段；总量或已用量缺失、总量无效时返回 null。
StorageUsageBreakdown? storageUsageBreakdown(MediaLibraryUsageDto library) {
  final totalBytes = library.spaceTotalBytes;
  final usedBytes = library.spaceUsedBytes;
  if (totalBytes == null || totalBytes <= 0 || usedBytes == null) {
    return null;
  }
  final used = usedBytes.clamp(0, totalBytes).toInt();
  final sakuraBytes = library.totalSizeBytes.clamp(0, used).toInt();
  return (
    sakuraBytes: sakuraBytes,
    otherBytes: used - sakuraBytes,
    freeBytes: totalBytes - used,
  );
}

String embeddingServiceHealthLabel(
  StatusImageSearchDto? status,
  AppLocalizations l10n,
) {
  if (status?.enabled == false) return l10n.systemMaintenanceDisabled;
  if (status == null) return l10n.overviewStatusUnavailable;
  return status.embeddingService.healthy
      ? l10n.overviewStatusHealthy
      : l10n.overviewStatusAbnormal;
}

AppTextTone embeddingServiceHealthTone(StatusImageSearchDto? status) {
  if (status == null || !status.enabled) return AppTextTone.muted;
  return status.embeddingService.healthy
      ? AppTextTone.success
      : AppTextTone.error;
}

/// 待索引缩略图数；未启用或状态不可用时为 0。
int pendingIndexCount(StatusImageSearchDto? status) {
  if (status == null || !status.enabled) return 0;
  return status.indexing.pendingThumbnails;
}

String imageSearchIndexSpaceLabel(
  StatusImageSearchDto? status,
  AppLocalizations l10n,
) {
  if (status?.enabled == false) return l10n.systemMaintenanceDisabled;
  if (status == null) return l10n.overviewStatusUnavailable;
  if (status.indexSpace.isRebuilding) return l10n.systemMaintenanceRebuilding;
  return switch (status.indexSpace.state) {
    'ready' => l10n.overviewIndexSpaceReady,
    'rebuild_required' => l10n.overviewIndexSpaceRebuildRequired,
    'uninitialized' => l10n.overviewIndexSpaceUninitialized,
    'unavailable' => l10n.overviewStatusUnavailable,
    _ => l10n.commonUnknown,
  };
}

AppTextTone imageSearchIndexSpaceTone(StatusImageSearchDto? status) {
  if (status == null || !status.enabled) return AppTextTone.muted;
  if (status.indexSpace.isRebuilding) return AppTextTone.info;
  return switch (status.indexSpace.state) {
    'ready' => AppTextTone.success,
    'rebuild_required' => AppTextTone.warning,
    _ => AppTextTone.muted,
  };
}

String watchTrendRangePeriodLabel(
  WatchTrendRange range,
  AppLocalizations l10n,
) => switch (range) {
  WatchTrendRange.last7Days => l10n.overviewRangeLast7Days,
  WatchTrendRange.last30Days => l10n.overviewRangeLast30Days,
  WatchTrendRange.last90Days => l10n.overviewRangeLast90Days,
  WatchTrendRange.lastYear => l10n.overviewRangeLastYear,
  WatchTrendRange.all => l10n.overviewRangeAllTime,
};

String watchTrendRangeShortLabel(
  WatchTrendRange range,
  AppLocalizations l10n,
) => switch (range) {
  WatchTrendRange.last7Days => l10n.overviewRangeLast7DaysShort,
  WatchTrendRange.last30Days => l10n.overviewRangeLast30DaysShort,
  WatchTrendRange.last90Days => l10n.overviewRangeLast90DaysShort,
  WatchTrendRange.lastYear => l10n.overviewRangeLastYearShort,
  WatchTrendRange.all => l10n.overviewRangeAllTimeShort,
};

/// 系统概览 State；各加载腿错误语义刻意不同：imageSearchStatus 失败静默置 null。
@immutable
class OverviewSystemInfoState {
  const OverviewSystemInfoState({
    this.isLoadingStatus = true,
    this.isLoadingImageSearchStatus = true,
    this.isLoadingInsights = true,
    this.isLoadingWatchTrend = true,
    this.isResettingImageSearch = false,
    this.status,
    this.imageSearchStatus,
    this.insights,
    this.watchTrend,
    this.statusError,
    this.insightsError,
    this.watchTrendError,
    this.watchTrendRange = WatchTrendRange.last30Days,
  });

  final bool isLoadingStatus;
  final bool isLoadingImageSearchStatus;
  final bool isLoadingInsights;
  final bool isLoadingWatchTrend;
  final bool isResettingImageSearch;
  final StatusDto? status;
  final StatusImageSearchDto? imageSearchStatus;
  final StatusInsightsDto? insights;
  final StatusWatchTrendDto? watchTrend;
  final String? statusError;
  final String? insightsError;
  final String? watchTrendError;
  final WatchTrendRange watchTrendRange;

  OverviewSystemInfoState copyWith({
    bool? isLoadingStatus,
    bool? isLoadingImageSearchStatus,
    bool? isLoadingInsights,
    bool? isLoadingWatchTrend,
    bool? isResettingImageSearch,
    StatusDto? status,
    Object? imageSearchStatus = _unset,
    StatusInsightsDto? insights,
    StatusWatchTrendDto? watchTrend,
    Object? statusError = _unset,
    Object? insightsError = _unset,
    Object? watchTrendError = _unset,
    WatchTrendRange? watchTrendRange,
  }) {
    return OverviewSystemInfoState(
      isLoadingStatus: isLoadingStatus ?? this.isLoadingStatus,
      isLoadingImageSearchStatus:
          isLoadingImageSearchStatus ?? this.isLoadingImageSearchStatus,
      isLoadingInsights: isLoadingInsights ?? this.isLoadingInsights,
      isLoadingWatchTrend: isLoadingWatchTrend ?? this.isLoadingWatchTrend,
      isResettingImageSearch:
          isResettingImageSearch ?? this.isResettingImageSearch,
      status: status ?? this.status,
      imageSearchStatus: identical(imageSearchStatus, _unset)
          ? this.imageSearchStatus
          : imageSearchStatus as StatusImageSearchDto?,
      insights: insights ?? this.insights,
      watchTrend: watchTrend ?? this.watchTrend,
      statusError: identical(statusError, _unset)
          ? this.statusError
          : statusError as String?,
      insightsError: identical(insightsError, _unset)
          ? this.insightsError
          : insightsError as String?,
      watchTrendError: identical(watchTrendError, _unset)
          ? this.watchTrendError
          : watchTrendError as String?,
      watchTrendRange: watchTrendRange ?? this.watchTrendRange,
    );
  }
}

const Object _unset = Object();

/// 系统概览（一次性加载 + 手动刷新与索引重置）。
final overviewSystemInfoProvider =
    NotifierProvider.autoDispose<OverviewSystemInfo, OverviewSystemInfoState>(
      OverviewSystemInfo.new,
    );

class OverviewSystemInfo extends Notifier<OverviewSystemInfoState> {
  int _watchTrendRequestVersion = 0;

  @override
  OverviewSystemInfoState build() {
    Future<void>.microtask(load);
    return const OverviewSystemInfoState();
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    ref.invalidate(serverCapabilitiesProvider);
    await Future.wait<void>([
      loadStatus(),
      loadImageSearchStatus(),
      loadInsights(),
      loadWatchTrend(),
    ]);
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    state = state.copyWith(
      isLoadingStatus: true,
      isLoadingImageSearchStatus: true,
      isLoadingInsights: true,
      isLoadingWatchTrend: true,
      statusError: null,
      insightsError: null,
      watchTrendError: null,
    );
    await load();
  }

  Future<void> loadStatus() async {
    try {
      final nextStatus = await ref.read(statusApiProvider).getStatus();
      if (!ref.mounted) return;
      state = state.copyWith(status: nextStatus, statusError: null);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        statusError: ref
            .read(appLocalizationsProvider)
            .overviewStatusLoadFailed,
      );
    } finally {
      if (ref.mounted) state = state.copyWith(isLoadingStatus: false);
    }
  }

  Future<void> loadInsights() async {
    try {
      final next = await ref.read(statusApiProvider).getInsights();
      if (!ref.mounted) return;
      state = state.copyWith(insights: next, insightsError: null);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        insightsError: ref
            .read(appLocalizationsProvider)
            .overviewInsightsLoadFailed,
      );
    } finally {
      if (ref.mounted) state = state.copyWith(isLoadingInsights: false);
    }
  }

  Future<void> loadWatchTrend() async {
    final range = state.watchTrendRange;
    final version = ++_watchTrendRequestVersion;
    try {
      final next = await ref.read(statusApiProvider).getWatchTrend(range);
      if (!ref.mounted || version != _watchTrendRequestVersion) return;
      state = state.copyWith(watchTrend: next, watchTrendError: null);
    } catch (_) {
      if (!ref.mounted || version != _watchTrendRequestVersion) return;
      state = state.copyWith(
        watchTrendError: ref
            .read(appLocalizationsProvider)
            .overviewWatchTrendLoadFailed,
      );
    } finally {
      if (ref.mounted && version == _watchTrendRequestVersion) {
        state = state.copyWith(isLoadingWatchTrend: false);
      }
    }
  }

  Future<void> setWatchTrendRange(WatchTrendRange range) async {
    if (!ref.mounted || range == state.watchTrendRange) return;
    state = state.copyWith(
      watchTrendRange: range,
      isLoadingWatchTrend: true,
      watchTrendError: null,
    );
    await loadWatchTrend();
  }

  Future<void> loadImageSearchStatus() async {
    try {
      final next = await ref.read(statusApiProvider).getImageSearchStatus();
      if (!ref.mounted) return;
      state = state.copyWith(imageSearchStatus: next);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(imageSearchStatus: null);
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isLoadingImageSearchStatus: false);
      }
    }
  }

  Future<void> resetImageSearch() async {
    if (!ref.mounted || state.isResettingImageSearch) return;
    state = state.copyWith(isResettingImageSearch: true);
    try {
      await ref.read(statusApiProvider).resetImageSearch();
      await loadImageSearchStatus();
    } finally {
      if (ref.mounted) state = state.copyWith(isResettingImageSearch: false);
    }
  }
}
