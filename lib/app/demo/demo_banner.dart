import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:url_launcher/url_launcher.dart';

/// 在线体验模式的浮动提示条：可一键重置内存数据、跳转部署文档，或收起为右下角小胶囊。
class DemoModeOverlay extends StatefulWidget {
  const DemoModeOverlay({
    super.key,
    required this.child,
    required this.onReset,
  });

  final Widget child;
  final VoidCallback onReset;

  @override
  State<DemoModeOverlay> createState() => _DemoModeOverlayState();
}

class _DemoModeOverlayState extends State<DemoModeOverlay> {
  bool _collapsed = false;

  Future<void> _openGuide(BuildContext context) async {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final uri = Uri.parse(
      isEn
          ? 'https://tinypinglite.github.io/sakuramedia/guide/quick-start'
          : 'https://tinypinglite.github.io/sakuramedia/zh-CN/guide/quick-start',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _handleReset(BuildContext context) {
    final message = AppLocalizations.of(context).demoModeResetSuccess;
    widget.onReset();
    showToast(message, context: context, tone: AppToastTone.success);
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final radius = context.appRadius;
    final text = context.appText;
    final l10n = AppLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 820;

    return Stack(
      children: <Widget>[
        widget.child,
        Positioned(
          right: spacing.md,
          bottom: spacing.md,
          child: Focus(
            canRequestFocus: false,
            descendantsAreFocusable: false,
            child: SafeArea(
            child: Material(
              type: MaterialType.transparency,
              child: _collapsed
                  ? Semantics(
                      button: true,
                      label: l10n.demoModeExpandTooltip,
                      child: InkWell(
                        borderRadius: radius.pillBorder,
                        onTap: () => setState(() => _collapsed = false),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.md,
                            vertical: spacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: radius.pillBorder,
                            border: Border.all(color: colors.selectionBorder),
                            boxShadow: context.appShadows.panel,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.play_circle_outline_rounded,
                                size: spacing.lg,
                                color: text.palette.accent,
                              ),
                              SizedBox(width: spacing.xs),
                              Text(
                                l10n.demoModeBadge,
                                style: text.captionStrong.copyWith(
                                  color: text.palette.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.md,
                        vertical: spacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: radius.lgBorder,
                        border: Border.all(color: colors.borderStrong),
                        boxShadow: context.appShadows.panel,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: spacing.sm,
                              vertical: spacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: colors.selectionSurface,
                              borderRadius: radius.pillBorder,
                            ),
                            child: Text(
                              l10n.demoModeBadge,
                              style: text.captionStrong.copyWith(
                                color: text.palette.accent,
                              ),
                            ),
                          ),
                          if (wide) ...<Widget>[
                            SizedBox(width: spacing.sm),
                            Text(
                              l10n.demoModeDescription,
                              style: text.caption,
                            ),
                          ],
                          SizedBox(width: spacing.sm),
                          TextButton(
                            onPressed: () => _handleReset(context),
                            child: Text(
                              l10n.demoModeResetAction,
                              style: text.captionMid.copyWith(
                                color: text.palette.primary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _openGuide(context),
                            child: Text(
                              l10n.demoModeQuickStartAction,
                              style: text.captionStrong.copyWith(
                                color: text.palette.accent,
                              ),
                            ),
                          ),
                          Semantics(
                            button: true,
                            label: l10n.demoModeCollapseTooltip,
                            child: InkWell(
                              borderRadius: radius.pillBorder,
                              onTap: () => setState(() => _collapsed = true),
                              child: Padding(
                                padding: EdgeInsets.all(spacing.xs),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: spacing.lg,
                                  color: text.palette.muted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          ),
        ),
      ],
    );
  }
}
