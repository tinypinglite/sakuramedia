import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/providers/player_subtitle_preference_provider.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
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

String moviePlayerRateKey(double rate) => rate.toString().replaceAll('.', '_');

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
    this.textKey,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;
  final bool enabled;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    return AppInteractiveSurface(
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
          key: textKey,
          style: context.appText.body.copyWith(
            color: active
                ? context.appTextPalette.accent
                : context.appTextPalette.onMedia,
          ),
        ),
      ),
    );
  }
}

/// 播放器菜单 / 抽屉里的一行：左侧 label + 右侧勾选槽。
class MoviePlayerMenuItemRow extends StatelessWidget {
  const MoviePlayerMenuItemRow({
    super.key,
    required this.label,
    required this.selected,
    required this.checkColor,
    this.labelKey,
    this.checkKey,
    this.checkSlotKey,
    this.overflow,
    this.maxLines,
    this.background,
    this.trailing,
    this.labelTone = AppTextTone.primary,
  });

  final String label;
  final bool selected;
  final Color checkColor;
  final Key? labelKey;
  final Key? checkKey;
  final Key? checkSlotKey;
  final TextOverflow? overflow;
  final int? maxLines;
  final Color? background;
  final Widget? trailing;
  final AppTextTone labelTone;

  @override
  Widget build(BuildContext context) {
    final overlayTokens = context.appOverlayTokens;
    return SizedBox(
      height: overlayTokens.menuItemHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(color: background),
        child: Row(
          children: [
            SizedBox(width: overlayTokens.controlSideGap),
            Expanded(
              child: Text(
                label,
                key: labelKey,
                overflow: overflow,
                maxLines: maxLines,
                style: context.appText.body.copyWith(
                  color: context.appTextPalette.colorFor(
                    selected ? AppTextTone.accent : labelTone,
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
                            key: checkKey,
                            size: overlayTokens.controlCheckIconSize,
                            color: checkColor,
                          )
                        : SizedBox(
                            key: checkSlotKey,
                            width: overlayTokens.controlCheckIconSize,
                            height: overlayTokens.controlCheckIconSize,
                          )),
              ),
            ),
            SizedBox(width: overlayTokens.controlTrailingGap),
          ],
        ),
      ),
    );
  }
}

/// 倍速选项列表：桌面浮层菜单与移动右侧抽屉共用。
class MoviePlayerSpeedOptionList extends StatelessWidget {
  const MoviePlayerSpeedOptionList({
    super.key,
    required this.keyPrefix,
    required this.currentRate,
    required this.onRateSelected,
    this.focusRing = true,
    this.includeLabelKeys = false,
  });

  final String keyPrefix;
  final double currentRate;
  final ValueChanged<double> onRateSelected;
  final bool focusRing;
  final bool includeLabelKeys;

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
    final rateKey = moviePlayerRateKey(rate);
    return AppInteractiveSurface(
      key: Key('$keyPrefix-item-$rateKey'),
      onTap: () => onRateSelected(rate),
      focusRing: focusRing,
      focusRingRadius: focusRing ? context.appRadius.smBorder : null,
      child: MoviePlayerMenuItemRow(
        label: formatMoviePlayerPlaybackRateLabel(rate),
        selected: (currentRate - rate).abs() < 0.001,
        checkColor: selectedColor,
        labelKey: includeLabelKeys
            ? Key('$keyPrefix-item-label-$rateKey')
            : null,
        checkKey: Key('$keyPrefix-item-check-$rateKey'),
        checkSlotKey: Key('$keyPrefix-item-check-slot-$rateKey'),
      ),
    );
  }
}

/// 字幕列表 + 字幕设置内联切换主体：桌面浮层与移动右侧抽屉共用。
class MoviePlayerSubtitleMenuBody extends StatefulWidget {
  const MoviePlayerSubtitleMenuBody({
    super.key,
    required this.keyPrefix,
    this.subtitleStateListenable,
    this.subtitleState,
    required this.isApplyingListenable,
    required this.onSubtitleSelected,
    this.focusRing = true,
    this.disableSettingsWhileApplying = true,
  }) : assert(
         subtitleStateListenable != null || subtitleState != null,
         'Either subtitleStateListenable or subtitleState must be provided.',
       );

  final String keyPrefix;
  final ValueListenable<MoviePlayerSubtitleState>? subtitleStateListenable;
  final MoviePlayerSubtitleState? subtitleState;
  final ValueListenable<bool> isApplyingListenable;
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
    if (_showSettings) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: context.appSpacing.md),
        child: MoviePlayerSubtitleSettingsView(
          onBack: () => setState(() => _showSettings = false),
        ),
      );
    }
    final selectedColor = context.appTextPalette.colorFor(AppTextTone.accent);
    final keyPrefix = widget.keyPrefix;
    final listenables = <Listenable>[
      ?widget.subtitleStateListenable,
      widget.isApplyingListenable,
    ];
    return AnimatedBuilder(
      animation: Listenable.merge(listenables),
      builder: (context, _) {
        final subtitleState =
            widget.subtitleStateListenable?.value ?? widget.subtitleState!;
        final isApplying = widget.isApplyingListenable.value;
        final options = subtitleState.options;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (options.isEmpty)
              SizedBox(
                key: Key('$keyPrefix-empty'),
                height: overlayTokens.menuItemHeight,
                child: Center(
                  child: Text(
                    AppLocalizations.of(context).widgetMoviePlayerNoSubtitle,
                    key: Key('$keyPrefix-empty-label'),
                    style: context.appText.bodyMuted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
            else
              for (final option in options)
                AppInteractiveSurface(
                  key: Key('$keyPrefix-item-${option.subtitleId}'),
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
                    labelKey: Key('$keyPrefix-item-label-${option.subtitleId}'),
                    checkKey: Key('$keyPrefix-item-check-${option.subtitleId}'),
                    checkSlotKey: Key(
                      '$keyPrefix-item-check-slot-${option.subtitleId}',
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
            Divider(
              height: overlayTokens.menuItemHeight / 2,
              color: context.appColors.divider,
            ),
            AppInteractiveSurface(
              key: Key('$keyPrefix-settings'),
              enabled: !widget.disableSettingsWhileApplying || !isApplying,
              focusRing: widget.focusRing,
              focusRingRadius: widget.focusRing
                  ? context.appRadius.smBorder
                  : null,
              onTap: () => setState(() => _showSettings = true),
              child: MoviePlayerMenuItemRow(
                label: AppLocalizations.of(
                  context,
                ).moviePlayerSubtitleSettingsTitle,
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
  const MoviePlayerSubtitleSettingsView({super.key, required this.onBack});

  final VoidCallback onBack;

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
        _SubtitleSettingSlider(
          key: const Key('movie-player-subtitle-settings-scale'),
          sliderKey: const Key('movie-player-subtitle-settings-scale-slider'),
          label:
              '${l10n.moviePlayerSubtitleSizeLabel}  '
              '${preference.scale.toStringAsFixed(2)}x',
          value: preference.scale,
          min: PlayerSubtitlePreference.minScale,
          max: PlayerSubtitlePreference.maxScale,
          divisions: 25,
          onChanged: controller.setScale,
        ),
        SizedBox(height: spacing.md),
        Align(
          alignment: Alignment.centerLeft,
          child: AppTextButton(
            key: const Key('movie-player-subtitle-settings-reset'),
            label: l10n.moviePlayerSubtitleSettingsReset,
            size: AppTextButtonSize.small,
            onPressed: controller.reset,
          ),
        ),
      ],
    );
  }
}

class _SubtitleSettingSlider extends StatefulWidget {
  const _SubtitleSettingSlider({
    super.key,
    required this.sliderKey,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  State<_SubtitleSettingSlider> createState() => _SubtitleSettingSliderState();
}

class _SubtitleSettingSliderState extends State<_SubtitleSettingSlider> {
  late double _value;

  @override
  void initState() {
    super.initState();
    _value = widget.value;
  }

  @override
  void didUpdateWidget(covariant _SubtitleSettingSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: context.appText.caption),
        Slider(
          key: widget.sliderKey,
          value: _value.clamp(widget.min, widget.max),
          min: widget.min,
          max: widget.max,
          divisions: widget.divisions,
          onChanged: (value) {
            setState(() => _value = value);
            widget.onChanged(value);
          },
        ),
      ],
    );
  }
}
