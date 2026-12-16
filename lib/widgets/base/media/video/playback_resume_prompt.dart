import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

const Duration defaultPlaybackResumePromptTimeout = Duration(seconds: 8);

/// 播放开始后悬浮在控制栏上方的非阻塞续播提示。
///
/// 用户不操作时继续从头播放；超时只负责回调，由父级移除本组件并解除进度上报冻结。
class PlaybackResumePrompt extends StatefulWidget {
  const PlaybackResumePrompt({
    super.key,
    required this.position,
    required this.onResume,
    required this.onStartOver,
    this.autoDismissAfter = defaultPlaybackResumePromptTimeout,
  });

  final Duration position;
  final VoidCallback onResume;
  final VoidCallback onStartOver;
  final Duration autoDismissAfter;

  @override
  State<PlaybackResumePrompt> createState() => _PlaybackResumePromptState();
}

class _PlaybackResumePromptState extends State<PlaybackResumePrompt> {
  Timer? _dismissTimer;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    _armDismissTimer();
  }

  @override
  void didUpdateWidget(covariant PlaybackResumePrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position != widget.position ||
        oldWidget.autoDismissAfter != widget.autoDismissAfter) {
      _resolved = false;
      _armDismissTimer();
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }

  void _armDismissTimer() {
    _dismissTimer?.cancel();
    _dismissTimer = Timer(
      widget.autoDismissAfter,
      () => _resolve(widget.onStartOver),
    );
  }

  void _resolve(VoidCallback callback) {
    if (_resolved) {
      return;
    }
    _resolved = true;
    _dismissTimer?.cancel();
    callback();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final spacing = context.appSpacing;
    final componentTokens = context.appComponentTokens;
    return Semantics(
      container: true,
      label: l10n.baseResumePromptSemantic,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: context.appLayoutTokens.dialogWidthSm,
        ),
        child: AppSurface(
          borderRadius: context.appRadius.lgBorder,
          role: AppSurfaceRole.overlay,
          padding: EdgeInsets.symmetric(
            horizontal: spacing.lg,
            vertical: spacing.md,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: componentTokens.buttonHeightSm,
                height: componentTokens.buttonHeightSm,
                decoration: BoxDecoration(
                  color: context.appColors.surfaceMuted,
                  borderRadius: context.appRadius.mdBorder,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.history_rounded,
                  size: componentTokens.iconSizeSm,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              SizedBox(width: spacing.md),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${l10n.baseResumeLastWatched} '),
                      TextSpan(
                        text: formatMediaTimecode(widget.position.inSeconds),
                        style: context.appText.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: context.appTextPalette.accent,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.body,
                ),
              ),
              SizedBox(width: spacing.md),
              AppButton(
                label: l10n.baseResumeContinue,
                size: AppButtonSize.xSmall,
                variant: AppButtonVariant.primary,
                onPressed: () => _resolve(widget.onResume),
              ),
              SizedBox(width: spacing.xs),
              AppTextButton(
                label: l10n.baseResumeStartOver,
                size: AppTextButtonSize.xSmall,
                onPressed: () => _resolve(widget.onStartOver),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 将续播提示放到播放器控制栏上方，桌面与触摸端统一靠左。
class PlaybackResumePromptOverlay extends StatelessWidget {
  const PlaybackResumePromptOverlay({
    super.key,
    required this.position,
    required this.onResume,
    required this.onStartOver,
  });

  final Duration position;
  final VoidCallback onResume;
  final VoidCallback onStartOver;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            overlayTokens.playerControlBarHorizontalInset,
            0,
            overlayTokens.playerControlBarHorizontalInset,
            overlayTokens.playerSeekBarBottomInset + context.appSpacing.xl,
          ),
          child: PlaybackResumePrompt(
            position: position,
            onResume: onResume,
            onStartOver: onStartOver,
          ),
        ),
      ),
    );
  }
}

/// 续播提示状态机：surface 就绪后询问是否回到历史位置，用户拖动进度条时自动收起。
class PlaybackResumePromptCoordinator extends ChangeNotifier {
  PlaybackResumePromptCoordinator({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  bool _visible = false;
  bool _resolved = true;
  Duration? _lastPosition;
  DateTime? _lastPositionAt;

  bool get isVisible => _visible;
  bool get isResolved => _resolved;

  void beginSession({required bool hasResumePosition}) {
    _visible = false;
    _resolved = !hasResumePosition;
    _lastPosition = null;
    _lastPositionAt = null;
    notifyListeners();
  }

  void cancel() {
    _visible = false;
    _resolved = true;
    notifyListeners();
  }

  void rearm({required bool surfaceReady, required Duration currentPosition}) {
    _resolved = false;
    if (surfaceReady) {
      show(currentPosition);
    } else {
      notifyListeners();
    }
  }

  void show(Duration currentPosition) {
    _lastPosition = currentPosition;
    _lastPositionAt = _now();
    _visible = true;
    notifyListeners();
  }

  /// 位置推进超容差时自动收起并返回 `true`。
  bool onPosition(Duration position, {double playbackRate = 1.0}) {
    if (!_visible || _resolved) return false;
    final previousPosition = _lastPosition;
    final previousAt = _lastPositionAt;
    final now = _now();
    _lastPosition = position;
    _lastPositionAt = now;
    if (previousPosition == null || previousAt == null) return false;
    final elapsedMs = now.difference(previousAt).inMilliseconds;
    final expectedForwardMs = (elapsedMs * playbackRate).round() + 2000;
    final deltaMs = position.inMilliseconds - previousPosition.inMilliseconds;
    if (deltaMs < -2000 || deltaMs > expectedForwardMs) {
      return resolve();
    }
    return false;
  }

  bool resolve() {
    if (_resolved) return false;
    _resolved = true;
    _visible = false;
    notifyListeners();
    return true;
  }

  void markResumed() {
    _resolved = true;
    _visible = false;
    notifyListeners();
  }
}

/// 执行续播跳转并恢复播放；不论成功与否，结束后若仍有效则回调 [onResolved]。
Future<void> resumePlaybackToPosition({
  required Player player,
  required Duration position,
  required VoidCallback onResolved,
  required bool Function() isActive,
}) async {
  try {
    if (player is ThrottlingPlayer) {
      await player.seek(position, immediate: true);
    } else {
      await player.seek(position);
    }
    await player.play();
  } finally {
    if (isActive()) onResolved();
  }
}
