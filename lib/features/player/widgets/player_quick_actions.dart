import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/features/movies/data/movie_subtitle_dto.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/shared/data/media_thumbnail_generation_state.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';

/// 播放页「添加时刻 / 搜索画面」共享控制器。
///
/// 统一收口并发防连点锁、截帧优先与缩略图降级、幂等 Toast 反馈；
/// 由各播放页在 `State` 中持有并在 `dispose` 时释放。
class PlayerQuickActionController {
  final ValueNotifier<bool> isAddingMoment = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isSearchingFrame = ValueNotifier<bool>(false);
  bool _disposed = false;

  Future<void> addCurrentMoment({
    required BuildContext context,
    required WidgetRef ref,
    required MovieMediaThumbnailDto? Function() resolveThumbnail,
    ValueChanged<MovieMediaThumbnailDto>? onMomentSaved,
    MediaThumbnailGenerationState thumbnailGenerationState =
        MediaThumbnailGenerationState.unknown,
  }) async {
    if (_disposed || isAddingMoment.value) return;
    final l10n = AppLocalizations.of(context);
    final thumbnail = resolveThumbnail();
    if (thumbnail == null ||
        thumbnail.mediaId <= 0 ||
        thumbnail.thumbnailId <= 0) {
      showToast(
        thumbnailGenerationState == MediaThumbnailGenerationState.terminal
            ? l10n.widgetMoviePlayerMomentThumbnailFailed
            : l10n.widgetMoviePlayerMomentThumbnailUnavailable,
        tone: AppToastTone.info,
      );
      return;
    }

    isAddingMoment.value = true;
    try {
      final result = await ref
          .read(mediaApiProvider)
          .createMediaPointWithStatus(
            mediaId: thumbnail.mediaId,
            thumbnailId: thumbnail.thumbnailId,
          );
      onMomentSaved?.call(thumbnail);
      if (!context.mounted) return;
      final timecode = formatMediaTimecode(thumbnail.offsetSeconds);
      if (result.created) {
        showToast(
          l10n.widgetMoviePlayerMomentAddedAt(timecode),
          tone: AppToastTone.success,
        );
      } else {
        showToast(
          l10n.widgetMoviePlayerMomentAlreadyExistsAt(timecode),
          tone: AppToastTone.info,
        );
      }
    } catch (error) {
      if (!context.mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.widgetMediaMarkUpdateFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (!_disposed) {
        isAddingMoment.value = false;
      }
    }
  }

  Future<void> searchCurrentFrame({
    required BuildContext context,
    required WidgetRef ref,
    required Player? Function() resolvePlayer,
    required MovieMediaThumbnailDto? Function() resolveFallbackThumbnail,
    required String routePath,
    required String? Function() resolveFallbackPath,
    required String Function() resolveFileNamePrefix,
    String? Function()? resolveCurrentMovieNumber,
  }) async {
    if (_disposed || isSearchingFrame.value) return;
    if (!ref.read(imageSearchEnabledProvider)) return;

    isSearchingFrame.value = true;
    try {
      final player = resolvePlayer();
      if (player != null && player.state.playing) {
        try {
          await player.pause();
        } catch (_) {
          // 播放器已释放或不支持暂停时继续尝试取帧，避免阻断用户搜图。
        }
      }
      if (!context.mounted) return;

      final frame = await _captureCurrentFrameOrFallback(
        ref: ref,
        player: player,
        fallbackThumbnail: resolveFallbackThumbnail(),
        fileNamePrefix: resolveFileNamePrefix(),
      );
      if (!context.mounted) return;
      if (frame == null) {
        showToast(
          AppLocalizations.of(context).widgetMoviePlayerSearchFrameUnavailable,
          tone: AppToastTone.error,
        );
        return;
      }

      launchImageSearchFromBytes(
        context,
        bytes: frame.bytes,
        routePath: routePath,
        fallbackPath: resolveFallbackPath(),
        fileName: frame.fileName,
        mimeType: frame.mimeType,
        currentMovieNumber: resolveCurrentMovieNumber?.call(),
        replaceRouteStack: routePath == desktopImageSearchPath,
      );
    } finally {
      if (!_disposed) {
        isSearchingFrame.value = false;
      }
    }
  }

  Future<({Uint8List bytes, String fileName, String mimeType})?>
  _captureCurrentFrameOrFallback({
    required WidgetRef ref,
    required Player? player,
    required MovieMediaThumbnailDto? fallbackThumbnail,
    required String fileNamePrefix,
  }) async {
    if (player != null) {
      try {
        final captured = await player.screenshot(format: 'image/jpeg');
        if (captured != null && captured.isNotEmpty) {
          return (
            bytes: captured,
            fileName: '$fileNamePrefix.jpg',
            mimeType: 'image/jpeg',
          );
        }
      } catch (_) {
        // 硬件解码或平台驱动偶发截帧失败时，回退到当前进度对应的缩略图。
      }
    }

    final originUrl = fallbackThumbnail?.image.origin ?? '';
    if (fallbackThumbnail == null || originUrl.isEmpty) {
      return null;
    }
    try {
      final bytes = await ref.read(apiClientProvider).getBytes(originUrl);
      if (bytes.isEmpty) return null;
      return (
        bytes: bytes,
        fileName: '${fileNamePrefix}_${fallbackThumbnail.thumbnailId}.webp',
        mimeType: 'image/webp',
      );
    } catch (_) {
      return null;
    }
  }

  /// 按图搜开关一次组装桌面底栏按钮、移动悬浮按钮层与桌面快捷键。
  PlayerQuickActionControls buildControls({
    required bool imageSearchEnabled,
    required VoidCallback onAddMoment,
    required VoidCallback onSearchFrame,
  }) {
    final effectiveSearchFrame = imageSearchEnabled ? onSearchFrame : null;
    return PlayerQuickActionControls(
      desktopButtons: buildDesktopPlayerQuickActionButtons(
        controller: this,
        onAddMoment: onAddMoment,
        onSearchFrame: effectiveSearchFrame,
      ),
      mobilePrimaryButtonBar: buildMobilePlayerPrimaryButtonBar(
        controller: this,
        onAddMoment: onAddMoment,
        onSearchFrame: effectiveSearchFrame,
      ),
      shortcuts: buildPlayerQuickActionShortcuts(
        onAddMoment: onAddMoment,
        onSearchFrame: effectiveSearchFrame,
      ),
    );
  }

  void dispose() {
    _disposed = true;
    isAddingMoment.dispose();
    isSearchingFrame.dispose();
  }
}

/// 播放页快捷动作三件套：桌面底栏按钮、移动中央悬浮层、桌面快捷键。
class PlayerQuickActionControls {
  const PlayerQuickActionControls({
    required this.desktopButtons,
    required this.mobilePrimaryButtonBar,
    required this.shortcuts,
  });

  final List<Widget> desktopButtons;
  final List<Widget> mobilePrimaryButtonBar;
  final Map<ShortcutActivator, VoidCallback> shortcuts;
}

/// 播放页桌面端快捷动作快捷键：`B` 添加时刻，`S` 搜索画面（启用图搜时注册）。
Map<ShortcutActivator, VoidCallback> buildPlayerQuickActionShortcuts({
  required VoidCallback onAddMoment,
  VoidCallback? onSearchFrame,
}) {
  return <ShortcutActivator, VoidCallback>{
    const SingleActivator(LogicalKeyboardKey.keyB, includeRepeats: false):
        onAddMoment,
    const SingleActivator(LogicalKeyboardKey.keyS, includeRepeats: false):
        ?onSearchFrame,
  };
}

/// 桌面底栏快捷动作文字按钮（位于倍速/全屏按钮左侧）。
List<Widget> buildDesktopPlayerQuickActionButtons({
  required PlayerQuickActionController controller,
  required VoidCallback onAddMoment,
  VoidCallback? onSearchFrame,
}) {
  return <Widget>[
    _DesktopPlayerQuickActionButton(
      busyListenable: controller.isAddingMoment,
      labelBuilder: (l10n) => l10n.widgetMoviePlayerAddMomentTooltip,
      tooltipBuilder: (l10n) => l10n.widgetMoviePlayerAddMomentShortcutTooltip,
      onPressed: onAddMoment,
    ),
    if (onSearchFrame != null)
      _DesktopPlayerQuickActionButton(
        busyListenable: controller.isSearchingFrame,
        labelBuilder: (l10n) => l10n.widgetMoviePlayerSearchFrameTooltip,
        tooltipBuilder: (l10n) =>
            l10n.widgetMoviePlayerSearchFrameShortcutTooltip,
        onPressed: onSearchFrame,
      ),
  ];
}

/// 移动端中间控制层：保留居中的播控，并在右侧中部垂直悬浮快捷动作按钮，
/// 随 `MaterialVideoControls` 自动同步显隐且不遮挡空白区手势。
List<Widget> buildMobilePlayerPrimaryButtonBar({
  required PlayerQuickActionController controller,
  required VoidCallback onAddMoment,
  VoidCallback? onSearchFrame,
}) {
  return <Widget>[
    Expanded(
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Spacer(flex: 2),
              MaterialSkipPreviousButton(),
              Spacer(),
              MaterialPlayOrPauseButton(iconSize: 48.0),
              Spacer(),
              MaterialSkipNextButton(),
              Spacer(flex: 2),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _MobilePlayerSideQuickActionRail(
              controller: controller,
              onAddMoment: onAddMoment,
              onSearchFrame: onSearchFrame,
            ),
          ),
        ],
      ),
    ),
  ];
}

class _BusyTextLabel extends StatelessWidget {
  const _BusyTextLabel({
    required this.label,
    required this.style,
    required this.color,
    required this.isBusy,
  });

  final String label;
  final TextStyle style;
  final Color color;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final loaderSize = context.appComponentTokens.iconSizeXs;
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Opacity(
          opacity: isBusy ? 0 : 1,
          child: Text(label, style: style.copyWith(color: color)),
        ),
        if (isBusy)
          SizedBox(
            width: loaderSize,
            height: loaderSize,
            child: CircularProgressIndicator(strokeWidth: 2, color: color),
          ),
      ],
    );
  }
}

class _DesktopPlayerQuickActionButton extends StatelessWidget {
  const _DesktopPlayerQuickActionButton({
    required this.busyListenable,
    required this.labelBuilder,
    required this.tooltipBuilder,
    required this.onPressed,
  });

  final ValueNotifier<bool> busyListenable;
  final String Function(AppLocalizations l10n) labelBuilder;
  final String Function(AppLocalizations l10n) tooltipBuilder;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = labelBuilder(l10n);
    final tooltip = tooltipBuilder(l10n);
    final overlayTokens = context.appOverlayTokens;
    final onMedia = context.appTextPalette.onMedia;
    return ValueListenableBuilder<bool>(
      valueListenable: busyListenable,
      builder: (context, isBusy, _) {
        final content = Container(
          constraints: BoxConstraints(
            minWidth: overlayTokens.controlMinWidth,
            minHeight: overlayTokens.controlMinHeight,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: overlayTokens.controlHorizontalPadding,
            vertical: overlayTokens.controlVerticalPadding,
          ),
          alignment: Alignment.center,
          child: _BusyTextLabel(
            label: label,
            style: context.appText.body,
            color: onMedia,
            isBusy: isBusy,
          ),
        );
        return Tooltip(
          message: tooltip,
          child: AppInteractiveSurface(
            enabled: !isBusy,
            onTap: isBusy ? null : onPressed,
            child: content,
          ),
        );
      },
    );
  }
}

class _MobilePlayerSideQuickActionRail extends StatelessWidget {
  const _MobilePlayerSideQuickActionRail({
    required this.controller,
    required this.onAddMoment,
    this.onSearchFrame,
  });

  final PlayerQuickActionController controller;
  final VoidCallback onAddMoment;
  final VoidCallback? onSearchFrame;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final overlayTokens = context.appOverlayTokens;
    return Padding(
      padding: EdgeInsets.only(
        right: overlayTokens.playerControlBarHorizontalInset,
      ),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _MobilePlayerFloatingActionButton(
              busyListenable: controller.isAddingMoment,
              icon: Icons.bookmark_add_outlined,
              labelBuilder: (l10n) =>
                  l10n.widgetMoviePlayerAddMomentCompactLabel,
              tooltipBuilder: (l10n) => l10n.widgetMoviePlayerAddMomentTooltip,
              onPressed: onAddMoment,
            ),
            if (onSearchFrame != null) ...[
              SizedBox(height: spacing.sm),
              _MobilePlayerFloatingActionButton(
                busyListenable: controller.isSearchingFrame,
                icon: Icons.image_search_outlined,
                labelBuilder: (l10n) =>
                    l10n.widgetMoviePlayerSearchFrameCompactLabel,
                tooltipBuilder: (l10n) =>
                    l10n.widgetMoviePlayerSearchFrameTooltip,
                onPressed: onSearchFrame!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MobilePlayerFloatingActionButton extends StatelessWidget {
  const _MobilePlayerFloatingActionButton({
    required this.busyListenable,
    required this.icon,
    required this.labelBuilder,
    required this.tooltipBuilder,
    required this.onPressed,
  });

  final ValueNotifier<bool> busyListenable;
  final IconData icon;
  final String Function(AppLocalizations l10n) labelBuilder;
  final String Function(AppLocalizations l10n) tooltipBuilder;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = labelBuilder(l10n);
    final tooltip = tooltipBuilder(l10n);
    final spacing = context.appSpacing;
    final overlayTokens = context.appOverlayTokens;
    final componentTokens = context.appComponentTokens;
    final onMedia = context.appTextPalette.onMedia;
    final iconSize = componentTokens.iconSizeSm;
    return ValueListenableBuilder<bool>(
      valueListenable: busyListenable,
      builder: (context, isBusy, _) {
        final content = Container(
          constraints: BoxConstraints(minWidth: overlayTokens.controlMinWidth),
          padding: EdgeInsets.symmetric(
            horizontal: spacing.sm,
            vertical: spacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: context.appRadius.mdBorder,
            color: Colors.black.withValues(alpha: 0.50),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (isBusy)
                SizedBox(
                  width: iconSize,
                  height: iconSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: onMedia,
                  ),
                )
              else
                Icon(icon, size: iconSize, color: onMedia),
              SizedBox(height: spacing.xs / 2),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: context.appText.micro.copyWith(color: onMedia),
              ),
            ],
          ),
        );
        return Tooltip(
          message: tooltip,
          child: Semantics(
            button: true,
            label: tooltip,
            child: AppInteractiveSurface(
              enabled: !isBusy,
              focusRingRadius: context.appRadius.mdBorder,
              onTap: isBusy ? null : onPressed,
              child: content,
            ),
          ),
        );
      },
    );
  }
}
