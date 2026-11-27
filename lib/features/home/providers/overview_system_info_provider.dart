import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/language/providers/app_localizations_provider.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';

/// 千分位计数：`1286` → `1,286`。
String formatCount(int value) => formatAppCount(value);

/// 比例格式化：`0.049` → `4.9%`，跟随当前语言的小数符号。
String formatPercent(double value) => formatAppPercent(value);

/// 订阅率；分母为 0 时显示 `0.0%`。
String formatSubscriptionRate(int subscribed, int total) {
  return total <= 0 ? formatPercent(0) : formatPercent(subscribed / total);
}

/// 单个媒体库的容量拆分：SakuraMedia 占用 / 其他占用 / 空闲。
class StorageUsageBreakdown {
  const StorageUsageBreakdown({
    required this.sakuraBytes,
    required this.otherBytes,
    required this.freeBytes,
  });

  final int sakuraBytes;
  final int otherBytes;
  final int freeBytes;
}

/// provider 容量可用时拆分三段；总量或已用量缺失、总量无效时返回 null。
StorageUsageBreakdown? storageUsageBreakdown(MediaLibraryUsageDto library) {
  final totalBytes = library.spaceTotalBytes;
  final usedBytes = library.spaceUsedBytes;
  if (totalBytes == null || totalBytes <= 0 || usedBytes == null) {
    return null;
  }
  final used = usedBytes.clamp(0, totalBytes).toInt();
  final sakuraBytes = library.totalSizeBytes.clamp(0, used).toInt();
  return StorageUsageBreakdown(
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
    Object? status = _kSentinel,
    Object? imageSearchStatus = _kSentinel,
    Object? insights = _kSentinel,
    Object? watchTrend = _kSentinel,
    Object? statusError = _kSentinel,
    Object? insightsError = _kSentinel,
    Object? watchTrendError = _kSentinel,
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
      status: identical(status, _kSentinel)
          ? this.status
          : status as StatusDto?,
      imageSearchStatus: identical(imageSearchStatus, _kSentinel)
          ? this.imageSearchStatus
          : imageSearchStatus as StatusImageSearchDto?,
      insights: identical(insights, _kSentinel)
          ? this.insights
          : insights as StatusInsightsDto?,
      watchTrend: identical(watchTrend, _kSentinel)
          ? this.watchTrend
          : watchTrend as StatusWatchTrendDto?,
      statusError: identical(statusError, _kSentinel)
          ? this.statusError
          : statusError as String?,
      insightsError: identical(insightsError, _kSentinel)
          ? this.insightsError
          : insightsError as String?,
      watchTrendError: identical(watchTrendError, _kSentinel)
          ? this.watchTrendError
          : watchTrendError as String?,
      watchTrendRange: watchTrendRange ?? this.watchTrendRange,
    );
  }
}

const Object _kSentinel = Object();

/// 系统概览（一次性加载 + 手动刷新与索引重置）。
final overviewSystemInfoProvider =
    NotifierProvider.autoDispose<OverviewSystemInfo, OverviewSystemInfoState>(
      OverviewSystemInfo.new,
    );

class OverviewSystemInfo extends Notifier<OverviewSystemInfoState> {
  bool _disposed = false;
  int _watchTrendRequestVersion = 0;

  @override
  OverviewSystemInfoState build() {
    ref.onDispose(() => _disposed = true);
    Future<void>.microtask(load);
    return const OverviewSystemInfoState();
  }

  Future<void> load() async {
    ref.invalidate(serverCapabilitiesProvider);
    await Future.wait<void>([
      loadStatus(),
      loadImageSearchStatus(),
      loadInsights(),
      loadWatchTrend(),
    ]);
  }

  Future<void> refresh() async {
    if (_disposed) return;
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
      if (_disposed) return;
      state = state.copyWith(status: nextStatus, statusError: null);
    } catch (_) {
      if (_disposed) return;
      state = state.copyWith(
        statusError: ref
            .read(appLocalizationsProvider)
            .overviewStatusLoadFailed,
      );
    } finally {
      if (!_disposed) state = state.copyWith(isLoadingStatus: false);
    }
  }

  Future<void> loadInsights() async {
    try {
      final next = await ref.read(statusApiProvider).getInsights();
      if (_disposed) return;
      state = state.copyWith(insights: next, insightsError: null);
    } catch (_) {
      if (_disposed) return;
      state = state.copyWith(
        insightsError: ref
            .read(appLocalizationsProvider)
            .overviewInsightsLoadFailed,
      );
    } finally {
      if (!_disposed) state = state.copyWith(isLoadingInsights: false);
    }
  }

  Future<void> loadWatchTrend() async {
    final range = state.watchTrendRange;
    final version = ++_watchTrendRequestVersion;
    try {
      final next = await ref.read(statusApiProvider).getWatchTrend(range);
      if (_disposed || version != _watchTrendRequestVersion) return;
      state = state.copyWith(watchTrend: next, watchTrendError: null);
    } catch (_) {
      if (_disposed || version != _watchTrendRequestVersion) return;
      state = state.copyWith(
        watchTrendError: ref
            .read(appLocalizationsProvider)
            .overviewWatchTrendLoadFailed,
      );
    } finally {
      if (!_disposed && version == _watchTrendRequestVersion) {
        state = state.copyWith(isLoadingWatchTrend: false);
      }
    }
  }

  Future<void> setWatchTrendRange(WatchTrendRange range) async {
    if (_disposed || range == state.watchTrendRange) return;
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
      if (_disposed) return;
      state = state.copyWith(imageSearchStatus: next);
    } catch (_) {
      if (_disposed) return;
      state = state.copyWith(imageSearchStatus: null);
    } finally {
      if (!_disposed) state = state.copyWith(isLoadingImageSearchStatus: false);
    }
  }

  Future<void> resetImageSearch() async {
    if (_disposed || state.isResettingImageSearch) return;
    state = state.copyWith(isResettingImageSearch: true);
    try {
      await ref.read(statusApiProvider).resetImageSearch();
      await loadImageSearchStatus();
    } finally {
      if (!_disposed) state = state.copyWith(isResettingImageSearch: false);
    }
  }
}
