import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/providers/player_subtitle_preference_provider.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/media/video/sakura_desktop_video_controls.dart';

const List<double> kMoviePlayerPlaybackRates = <double>[
  2.0,
  1.75,
  1.5,
  1.25,
  1.0,
  0.75,
  0.5,
];

/// 播放速率 label 格式化：0.5x / 1.0x / 1.75x。
String formatMoviePlayerPlaybackRateLabel(double rate) {
  final hundredths = (rate * 100).round();
  if (hundredths % 100 == 0 || hundredths % 50 == 0) {
    return '${rate.toStringAsFixed(1)}x';
  }
  return '${rate.toStringAsFixed(2)}x';
}

/// 桌面播放器底栏锚定菜单（倍速/字幕）共用的控制条显隐锁。
mixin MoviePlayerOverlayLockMixin<T extends StatefulWidget> on State<T> {
  SakuraDesktopVideoControlsOverlayLockScope? _overlayLockScope;
  bool _holdsOverlayLock = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _overlayLockScope = SakuraDesktopVideoControlsOverlayLockScope.maybeOf(
      context,
    );
  }

  @override
  void dispose() {
    releaseOverlayLock();
    super.dispose();
  }

  void acquireOverlayLock() {
    if (_holdsOverlayLock) {
      return;
    }
    _overlayLockScope?.acquire();
    _holdsOverlayLock = _overlayLockScope != null;
  }

  void releaseOverlayLock() {
    if (!_holdsOverlayLock) {
      return;
    }
    _holdsOverlayLock = false;
    _overlayLockScope?.release();
  }
}

/// 播放器底栏文字触发按钮（桌面倍速/字幕触发与移动抽屉触发共用）。
class MoviePlayerControlTextButton extends StatelessWidget {
  const MoviePlayerControlTextButton({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.enabled = true,
    this.tooltip,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;
  final bool enabled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    final button = AppInteractiveSurface(
      enabled: enabled,
      onTap: enabled ? onTap : null,
      child: Container(
        constraints: BoxConstraints(
          minWidth: overlayTokens.controlMinWidth,
          minHeight: overlayTokens.controlMinHeight,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: overlayTokens.controlHorizontalPadding,
          vertical: overlayTokens.controlVerticalPadding,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: context.appText.body.copyWith(
            color: active
                ? context.appTextPalette.accent
                : context.appTextPalette.onMedia,
          ),
        ),
      ),
    );
    if (tooltip == null || tooltip!.isEmpty) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

/// 播放器菜单 / 抽屉里的一行：左侧 label + 右侧勾选槽。
class MoviePlayerMenuItemRow extends StatelessWidget {
  const MoviePlayerMenuItemRow({
    super.key,
    required this.label,
    required this.selected,
    required this.checkColor,
    this.overflow,
    this.maxLines,
    this.trailing,
  });

  final String label;
  final bool selected;
  final Color checkColor;
  final TextOverflow? overflow;
  final int? maxLines;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    return SizedBox(
      height: overlayTokens.menuItemHeight,
      child: Row(
        children: [
          SizedBox(width: overlayTokens.controlSideGap),
          Expanded(
            child: Text(
              label,
              overflow: overflow,
              maxLines: maxLines,
              style: context.appText.body.copyWith(
                color: context.appTextPalette.colorFor(
                  selected ? AppTextTone.accent : AppTextTone.primary,
                ),
              ),
            ),
          ),
          SizedBox(
            width: overlayTokens.controlCheckSlotWidth,
            child: Center(
              child:
                  trailing ??
                  (selected
                      ? Icon(
                          Icons.check_rounded,
                          size: overlayTokens.controlCheckIconSize,
                          color: checkColor,
                        )
                      : SizedBox(
                          width: overlayTokens.controlCheckIconSize,
                          height: overlayTokens.controlCheckIconSize,
                        )),
            ),
          ),
          SizedBox(width: overlayTokens.controlTrailingGap),
        ],
      ),
    );
  }
}

/// 倍速选项列表：桌面浮层菜单与移动右侧抽屉共用。
class MoviePlayerSpeedOptionList extends StatelessWidget {
  const MoviePlayerSpeedOptionList({
    super.key,
    required this.currentRate,
    required this.onRateSelected,
    this.focusRing = true,
  });

  final double currentRate;
  final ValueChanged<double> onRateSelected;
  final bool focusRing;

  @override
  Widget build(BuildContext context) {
    final selectedColor = context.appTextPalette.colorFor(AppTextTone.accent);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final rate in kMoviePlayerPlaybackRates)
          _buildRateItem(context, rate, selectedColor),
      ],
    );
  }

  Widget _buildRateItem(
    BuildContext context,
    double rate,
    Color selectedColor,
  ) {
    return AppInteractiveSurface(
      onTap: () => onRateSelected(rate),
      focusRing: focusRing,
      focusRingRadius: focusRing ? context.appRadius.smBorder : null,
      child: MoviePlayerMenuItemRow(
        label: formatMoviePlayerPlaybackRateLabel(rate),
        selected: (currentRate - rate).abs() < 0.001,
        checkColor: selectedColor,
      ),
    );
  }
}

/// 字幕列表 + 字幕设置内联切换主体：桌面浮层与移动右侧抽屉共用。
class MoviePlayerSubtitleMenuBody extends StatefulWidget {
  const MoviePlayerSubtitleMenuBody({
    super.key,
    required this.coordinator,
    required this.onSubtitleSelected,
    this.focusRing = true,
    this.disableSettingsWhileApplying = true,
  });

  final MoviePlayerSubtitleCoordinator coordinator;
  final ValueChanged<int> onSubtitleSelected;
  final bool focusRing;
  final bool disableSettingsWhileApplying;

  @override
  State<MoviePlayerSubtitleMenuBody> createState() =>
      _MoviePlayerSubtitleMenuBodyState();
}

class _MoviePlayerSubtitleMenuBodyState
    extends State<MoviePlayerSubtitleMenuBody> {
  bool _showSettings = false;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    final coordinator = widget.coordinator;
    if (_showSettings) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: context.appSpacing.md),
        child: MoviePlayerSubtitleSettingsView(
          onBack: () => setState(() => _showSettings = false),
          coordinator: coordinator,
        ),
      );
    }
    final selectedColor = context.appTextPalette.colorFor(AppTextTone.accent);
    final onSearchOnline = coordinator.onSearchOnlineSubtitles;
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        coordinator.stateListenable,
        coordinator.isApplyingListenable,
      ]),
      builder: (context, _) {
        final subtitleState = coordinator.currentState;
        final isApplying = coordinator.isApplyingListenable.value;
        final options = subtitleState.options;
        final searchStatus = subtitleState.onlineSearchStatus;
        final isSearchingOnline =
            searchStatus == MoviePlayerOnlineSubtitleSearchStatus.searching;
        final l10n = AppLocalizations.of(context);
        final divider = Divider(
          height: overlayTokens.menuItemHeight / 2,
          color: context.appColors.divider,
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (options.isEmpty)
              SizedBox(
                height: overlayTokens.menuItemHeight,
                child: Center(
                  child: Text(
                    l10n.widgetMoviePlayerNoSubtitle,
                    style: context.appText.bodyMuted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
            else
              for (final option in options)
                AppInteractiveSurface(
                  enabled: !isApplying,
                  focusRing: widget.focusRing,
                  focusRingRadius: widget.focusRing
                      ? context.appRadius.smBorder
                      : null,
                  onTap: isApplying
                      ? null
                      : () => widget.onSubtitleSelected(option.subtitleId),
                  child: MoviePlayerMenuItemRow(
                    label: option.label,
                    selected:
                        subtitleState.selectedSubtitleId == option.subtitleId,
                    checkColor: selectedColor,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
            // 已有在线字幕时不再展示检索入口；空结果和失败可点此重试。
            if (onSearchOnline != null &&
                !options.any((item) => item.isOnline)) ...[
              divider,
              AppInteractiveSurface(
                enabled: !isSearchingOnline && !isApplying,
                focusRing: widget.focusRing,
                focusRingRadius: widget.focusRing
                    ? context.appRadius.smBorder
                    : null,
                onTap: onSearchOnline,
                child: MoviePlayerMenuItemRow(
                  label: switch (searchStatus) {
                    MoviePlayerOnlineSubtitleSearchStatus.idle =>
                      l10n.moviePlayerSubtitleSearchOnline,
                    MoviePlayerOnlineSubtitleSearchStatus.searching =>
                      l10n.moviePlayerSubtitleSearchingOnline,
                    MoviePlayerOnlineSubtitleSearchStatus.loaded =>
                      l10n.moviePlayerSubtitleOnlineEmpty,
                    MoviePlayerOnlineSubtitleSearchStatus.failed =>
                      l10n.moviePlayerSubtitleOnlineFailed,
                  },
                  selected: false,
                  checkColor: selectedColor,
                  trailing: isSearchingOnline
                      ? const AppInlineSpinner()
                      : Icon(
                          searchStatus ==
                                  MoviePlayerOnlineSubtitleSearchStatus.idle
                              ? Icons.travel_explore_rounded
                              : Icons.refresh_rounded,
                          size: overlayTokens.controlCheckIconSize,
                          color: context.appTextPalette.secondary,
                        ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ],
            divider,
            AppInteractiveSurface(
              enabled: !widget.disableSettingsWhileApplying || !isApplying,
              focusRing: widget.focusRing,
              focusRingRadius: widget.focusRing
                  ? context.appRadius.smBorder
                  : null,
              onTap: () => setState(() => _showSettings = true),
              child: MoviePlayerMenuItemRow(
                label: l10n.moviePlayerSubtitleSettingsTitle,
                selected: false,
                checkColor: selectedColor,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: overlayTokens.controlCheckIconSize,
                  color: context.appTextPalette.secondary,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 播放器字幕设置内容；桌面浮层和移动抽屉共用。
class MoviePlayerSubtitleSettingsView extends ConsumerWidget {
  const MoviePlayerSubtitleSettingsView({
    super.key,
    required this.onBack,
    required this.coordinator,
  });

  final VoidCallback onBack;
  final MoviePlayerSubtitleCoordinator coordinator;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final preference =
        ref.watch(playerSubtitlePreferenceControllerProvider).value ??
        const PlayerSubtitlePreference();
    final controller = ref.read(
      playerSubtitlePreferenceControllerProvider.notifier,
    );

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        coordinator.stateListenable,
        coordinator.offsetSecondsListenable,
      ]),
      builder: (context, _) {
        final hasSelectedSubtitle =
            coordinator.currentState.selectedSubtitleId != null;
        final offset = coordinator.currentOffsetSeconds;
        return Column(
          key: const Key('movie-player-subtitle-settings'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppIconButton(
                  key: const Key('movie-player-subtitle-settings-back'),
                  size: AppIconButtonSize.mini,
                  tooltip: l10n.commonBack,
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Text(
                    l10n.moviePlayerSubtitleSettingsTitle,
                    style: context.appText.bodyBold,
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.md),
            Column(
              key: const Key('movie-player-subtitle-settings-scale'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.moviePlayerSubtitleSizeLabel}  '
                  '${preference.scale.toStringAsFixed(2)}x',
                  style: context.appText.caption,
                ),
                Slider(
                  key: const Key('movie-player-subtitle-settings-scale-slider'),
                  value: preference.scale.clamp(
                    PlayerSubtitlePreference.minScale,
                    PlayerSubtitlePreference.maxScale,
                  ),
                  min: PlayerSubtitlePreference.minScale,
                  max: PlayerSubtitlePreference.maxScale,
                  divisions: 25,
                  onChanged: controller.setScale,
                ),
              ],
            ),
            SizedBox(height: spacing.sm),
            _buildOffsetControls(context, offset, enabled: hasSelectedSubtitle),
            SizedBox(height: spacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: AppTextButton(
                key: const Key('movie-player-subtitle-settings-reset'),
                label: l10n.moviePlayerSubtitleSettingsReset,
                size: AppTextButtonSize.small,
                onPressed: () {
                  controller.reset();
                  if (hasSelectedSubtitle || offset != 0) {
                    coordinator.setOffsetSeconds(0);
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }

  static const _offsetStepRows = [
    [(-0.5, '-0.5s'), (0.5, '+0.5s')],
    [(-10.0, '-10s'), (10.0, '+10s')],
  ];

  Widget _buildOffsetControls(
    BuildContext context,
    double offset, {
    required bool enabled,
  }) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final magnitude = offset.abs().toStringAsFixed(1);
    final status = offset == 0
        ? l10n.moviePlayerSubtitleOffsetSynced
        : offset < 0
        ? l10n.moviePlayerSubtitleOffsetEarlier(magnitude)
        : l10n.moviePlayerSubtitleOffsetLater(magnitude);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing.xs,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${l10n.moviePlayerSubtitleOffsetLabel}  $status',
                style: context.appText.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (enabled && offset != 0)
              AppTextButton(
                label: l10n.moviePlayerSubtitleOffsetReset,
                size: AppTextButtonSize.small,
                onPressed: () => coordinator.setOffsetSeconds(0),
              ),
          ],
        ),
        for (final row in _offsetStepRows)
          Row(
            spacing: spacing.xs,
            children: [
              for (final (delta, label) in row)
                Expanded(
                  child: AppButton(
                    label: label,
                    variant: AppButtonVariant.tonal,
                    size: AppButtonSize.xSmall,
                    onPressed: enabled
                        ? () => coordinator.adjustOffsetSeconds(delta)
                        : null,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
