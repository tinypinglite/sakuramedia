import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';

const double _kShortcutDialogMaxWidth = 640;
const double _kShortcutDialogMaxHeight = 520;
const double _kShortcutTwoColumnBreakpoint = 460;

/// 打开 / 关闭快捷键说明弹窗共用的激活器列表。
const List<ShortcutActivator> kDesktopShortcutHelpActivators =
    <ShortcutActivator>[
      CharacterActivator('?', includeRepeats: false),
      SingleActivator(LogicalKeyboardKey.question, includeRepeats: false),
      SingleActivator(
        LogicalKeyboardKey.slash,
        shift: true,
        includeRepeats: false,
      ),
    ];

/// 桌面播放器向顶栏注入快捷键说明弹窗触发入口。
///
/// 仅在桌面控制层存在；移动端返回 `null`，顶栏按钮自动隐藏。
class SakuraDesktopShortcutHelpScope extends InheritedWidget {
  const SakuraDesktopShortcutHelpScope({
    super.key,
    required this.openHelp,
    required super.child,
  });

  final VoidCallback openHelp;

  static SakuraDesktopShortcutHelpScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<SakuraDesktopShortcutHelpScope>();
  }

  @override
  bool updateShouldNotify(SakuraDesktopShortcutHelpScope oldWidget) {
    return openHelp != oldWidget.openHelp;
  }
}

/// 首次进入桌面播放页时的一次性快捷键 Toast 提示认领作用域。
class SakuraDesktopShortcutHintScope extends InheritedWidget {
  const SakuraDesktopShortcutHintScope({
    super.key,
    required this.claimHint,
    required super.child,
  });

  final bool Function() claimHint;

  static SakuraDesktopShortcutHintScope? maybeRead(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<SakuraDesktopShortcutHintScope>();
  }

  @override
  bool updateShouldNotify(SakuraDesktopShortcutHintScope oldWidget) {
    return claimHint != oldWidget.claimHint;
  }
}

/// 桌面播放页顶栏右侧的快捷键入口按钮；移动端自动隐去。
class MoviePlayerShortcutsButton extends StatelessWidget {
  const MoviePlayerShortcutsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = SakuraDesktopShortcutHelpScope.maybeOf(context);
    if (scope == null) {
      return const SizedBox.shrink();
    }
    final overlayTokens = context.appOverlayTokens;
    final button = AppInteractiveSurface(
      onTap: scope.openHelp,
      child: SizedBox(
        width: overlayTokens.playerBackBadgeMinHeight,
        height: overlayTokens.playerBackBadgeMinHeight,
        child: Icon(
          Icons.keyboard_outlined,
          size: context.appComponentTokens.iconSizeSm,
          color: context.appTextPalette.onMedia,
        ),
      ),
    );
    return Tooltip(
      message: appL10n(context).widgetMoviePlayerShortcutsTooltip,
      child: button,
    );
  }
}

Future<void> showSakuraDesktopShortcutHelpDialog(
  BuildContext context, {
  required bool canAddMoment,
  required bool canSearchFrame,
  required bool canScrollVolume,
}) {
  return showAppDialog<void>(
    context: context,
    builder: (dialogContext) => _SakuraDesktopShortcutHelpDialog(
      canAddMoment: canAddMoment,
      canSearchFrame: canSearchFrame,
      canScrollVolume: canScrollVolume,
    ),
  );
}

typedef _ShortcutEntry = ({String description, List<String> keys});

class _SakuraDesktopShortcutHelpDialog extends StatelessWidget {
  const _SakuraDesktopShortcutHelpDialog({
    required this.canAddMoment,
    required this.canSearchFrame,
    required this.canScrollVolume,
  });

  final bool canAddMoment;
  final bool canSearchFrame;
  final bool canScrollVolume;

  KeyEventResult _handleKeyEvent(BuildContext context, KeyEvent event) {
    final matchesHelpKey = kDesktopShortcutHelpActivators.any(
      (activator) => activator.accepts(event, HardwareKeyboard.instance),
    );
    if (!matchesHelpKey) {
      return KeyEventResult.ignored;
    }
    Navigator.of(context).maybePop();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final spacing = context.appSpacing;

    final playbackItems = <_ShortcutEntry>[
      (
        description: l10n.widgetMoviePlayerShortcutPlayPause,
        keys: <String>[l10n.widgetMoviePlayerShortcutKeySpace],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutFullscreen,
        keys: const <String>['F'],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutExitFullscreen,
        keys: const <String>['Esc'],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutHelp,
        keys: const <String>['?'],
      ),
    ];

    final seekingItems = <_ShortcutEntry>[
      (
        description: l10n.widgetMoviePlayerShortcutSeekFine,
        keys: const <String>['←', '→'],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutSeekCoarse,
        keys: const <String>['J', 'L'],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutSeekPercent,
        keys: <String>[l10n.widgetMoviePlayerShortcutKeyDigits],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutStepFrame,
        keys: const <String>[',', '.'],
      ),
    ];

    final audioSpeedItems = <_ShortcutEntry>[
      (
        description: l10n.widgetMoviePlayerShortcutVolume,
        keys: const <String>['↑', '↓'],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutMute,
        keys: const <String>['M'],
      ),
      (
        description: l10n.widgetMoviePlayerShortcutRate,
        keys: const <String>['[', ']'],
      ),
    ];

    final actionMouseItems = <_ShortcutEntry>[
      if (canAddMoment)
        (
          description: l10n.widgetMoviePlayerAddMomentTooltip,
          keys: const <String>['B'],
        ),
      if (canSearchFrame)
        (
          description: l10n.widgetMoviePlayerSearchFrameTooltip,
          keys: const <String>['S'],
        ),
      if (canScrollVolume)
        (
          description: l10n.widgetMoviePlayerShortcutScrollVolume,
          keys: <String>[l10n.widgetMoviePlayerShortcutKeyScroll],
        ),
      (
        description: l10n.widgetMoviePlayerShortcutFullscreen,
        keys: <String>[l10n.widgetMoviePlayerShortcutKeyDoubleClick],
      ),
    ];

    final leftColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _ShortcutSection(
          title: l10n.widgetMoviePlayerShortcutsGroupPlayback,
          items: playbackItems,
        ),
        SizedBox(height: spacing.lg),
        _ShortcutSection(
          title: l10n.widgetMoviePlayerShortcutsGroupSeeking,
          items: seekingItems,
        ),
      ],
    );

    final rightColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _ShortcutSection(
          title: l10n.widgetMoviePlayerShortcutsGroupAudioSpeed,
          items: audioSpeedItems,
        ),
        SizedBox(height: spacing.lg),
        _ShortcutSection(
          title: l10n.widgetMoviePlayerShortcutsGroupActionsMouse,
          items: actionMouseItems,
        ),
      ],
    );

    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) => _handleKeyEvent(context, event),
      child: AppDesktopDialog(
        key: const Key('movie-player-shortcuts-dialog'),
        constraints: const BoxConstraints(
          maxWidth: _kShortcutDialogMaxWidth,
          maxHeight: _kShortcutDialogMaxHeight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.only(right: spacing.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.widgetMoviePlayerShortcutsDialogTitle,
                    style: context.appText.title,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    l10n.widgetMoviePlayerShortcutsDialogSubtitle,
                    style: context.appText.caption,
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.lg),
            Flexible(
              child: SingleChildScrollView(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= _kShortcutTwoColumnBreakpoint) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(child: leftColumn),
                          SizedBox(width: spacing.xl),
                          Expanded(child: rightColumn),
                        ],
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        leftColumn,
                        SizedBox(height: spacing.lg),
                        rightColumn,
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutSection extends StatelessWidget {
  const _ShortcutSection({required this.title, required this.items});

  final String title;
  final List<_ShortcutEntry> items;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: context.appText.subtitleMid.copyWith(
            color: context.appTextPalette.primary,
          ),
        ),
        SizedBox(height: spacing.sm),
        for (var i = 0; i < items.length; i++) ...[
          _ShortcutItemRow(item: items[i]),
          if (i != items.length - 1) SizedBox(height: spacing.sm),
        ],
      ],
    );
  }
}

class _ShortcutItemRow extends StatelessWidget {
  const _ShortcutItemRow({required this.item});

  final _ShortcutEntry item;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Text(
            item.description,
            style: context.appText.body.copyWith(
              color: context.appTextPalette.secondary,
            ),
          ),
        ),
        SizedBox(width: spacing.md),
        Wrap(
          spacing: spacing.xs,
          runSpacing: spacing.xs,
          children: <Widget>[
            for (final keyLabel in item.keys)
              _ShortcutKeyBadge(label: keyLabel),
          ],
        ),
      ],
    );
  }
}

class _ShortcutKeyBadge extends StatelessWidget {
  const _ShortcutKeyBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: context.appRadius.xsBorder,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        child: Text(
          label,
          style: context.appText.caption.copyWith(
            color: context.appTextPalette.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
