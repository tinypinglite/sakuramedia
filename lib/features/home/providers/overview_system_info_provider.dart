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

/// 系统概览 State；各加载腿使用 [AsyncValue]，imageSearchStatus 失败静默置 null。
@immutable
class OverviewSystemInfoState {
  const OverviewSystemInfoState({
    this.status = const AsyncLoading<StatusDto>(),
    this.imageSearchStatus = const AsyncLoading<StatusImageSearchDto?>(),
    this.insights = const AsyncLoading<StatusInsightsDto>(),
    this.watchTrend = const AsyncLoading<StatusWatchTrendDto>(),
    this.isResettingImageSearch = false,
    this.watchTrendRange = WatchTrendRange.last30Days,
  });

  final AsyncValue<StatusDto> status;
  final AsyncValue<StatusImageSearchDto?> imageSearchStatus;
  final AsyncValue<StatusInsightsDto> insights;
  final AsyncValue<StatusWatchTrendDto> watchTrend;
  final bool isResettingImageSearch;
  final WatchTrendRange watchTrendRange;

  OverviewSystemInfoState copyWith({
    AsyncValue<StatusDto>? status,
    AsyncValue<StatusImageSearchDto?>? imageSearchStatus,
    AsyncValue<StatusInsightsDto>? insights,
    AsyncValue<StatusWatchTrendDto>? watchTrend,
    bool? isResettingImageSearch,
    WatchTrendRange? watchTrendRange,
  }) {
    return OverviewSystemInfoState(
      status: status ?? this.status,
      imageSearchStatus: imageSearchStatus ?? this.imageSearchStatus,
      insights: insights ?? this.insights,
      watchTrend: watchTrend ?? this.watchTrend,
      isResettingImageSearch:
          isResettingImageSearch ?? this.isResettingImageSearch,
      watchTrendRange: watchTrendRange ?? this.watchTrendRange,
    );
  }
}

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

  AsyncValue<T> _loadingLeg<T>(AsyncValue<T> current) =>
      current.hasValue ? current : AsyncLoading<T>();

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
      status: _loadingLeg(state.status),
      imageSearchStatus: _loadingLeg(state.imageSearchStatus),
      insights: _loadingLeg(state.insights),
      watchTrend: _loadingLeg(state.watchTrend),
    );
    await load();
  }

  Future<void> loadStatus() async {
    if (!state.status.isLoading) {
      state = state.copyWith(status: _loadingLeg(state.status));
    }
    try {
      final nextStatus = await ref.read(statusApiProvider).getStatus();
      if (!ref.mounted) return;
      state = state.copyWith(status: AsyncData<StatusDto>(nextStatus));
    } catch (_, stackTrace) {
      if (!ref.mounted) return;
      state = state.copyWith(
        status: AsyncError<StatusDto>(
          ref.read(appLocalizationsProvider).overviewStatusLoadFailed,
          stackTrace,
        ),
      );
    }
  }

  Future<void> loadInsights() async {
    if (!state.insights.isLoading) {
      state = state.copyWith(insights: _loadingLeg(state.insights));
    }
    try {
      final next = await ref.read(statusApiProvider).getInsights();
      if (!ref.mounted) return;
      state = state.copyWith(insights: AsyncData<StatusInsightsDto>(next));
    } catch (_, stackTrace) {
      if (!ref.mounted) return;
      state = state.copyWith(
        insights: AsyncError<StatusInsightsDto>(
          ref.read(appLocalizationsProvider).overviewInsightsLoadFailed,
          stackTrace,
        ),
      );
    }
  }

  Future<void> loadWatchTrend() async {
    final range = state.watchTrendRange;
    final version = ++_watchTrendRequestVersion;
    if (!state.watchTrend.isLoading) {
      state = state.copyWith(watchTrend: _loadingLeg(state.watchTrend));
    }
    try {
      final next = await ref.read(statusApiProvider).getWatchTrend(range);
      if (!ref.mounted || version != _watchTrendRequestVersion) return;
      state = state.copyWith(watchTrend: AsyncData<StatusWatchTrendDto>(next));
    } catch (_, stackTrace) {
      if (!ref.mounted || version != _watchTrendRequestVersion) return;
      state = state.copyWith(
        watchTrend: AsyncError<StatusWatchTrendDto>(
          ref.read(appLocalizationsProvider).overviewWatchTrendLoadFailed,
          stackTrace,
        ),
      );
    }
  }

  Future<void> setWatchTrendRange(WatchTrendRange range) async {
    if (!ref.mounted || range == state.watchTrendRange) return;
    state = state.copyWith(
      watchTrendRange: range,
      watchTrend: _loadingLeg(state.watchTrend),
    );
    await loadWatchTrend();
  }

  Future<void> loadImageSearchStatus() async {
    try {
      final next = await ref.read(statusApiProvider).getImageSearchStatus();
      if (!ref.mounted) return;
      state = state.copyWith(
        imageSearchStatus: AsyncData<StatusImageSearchDto?>(next),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        imageSearchStatus: const AsyncData<StatusImageSearchDto?>(null),
      );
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

String? overviewLegErrorMessage(AsyncValue<Object?> value) =>
    value.hasError && !value.isLoading ? value.error.toString() : null;
