import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 正式 Web 端每次打开或刷新页面时弹出一次客户端推荐提示（不持久化）。
class WebUsageNoticeHost extends StatefulWidget {
  const WebUsageNoticeHost({
    super.key,
    required this.enabled,
    required this.platform,
    required this.navigatorKey,
    required this.child,
  });

  final bool enabled;
  final AppPlatform platform;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<WebUsageNoticeHost> createState() => _WebUsageNoticeHostState();
}

class _WebUsageNoticeHostState extends State<WebUsageNoticeHost> {
  bool _hasScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleIfNeeded();
  }

  @override
  void didUpdateWidget(covariant WebUsageNoticeHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.enabled && widget.enabled) {
      _scheduleIfNeeded();
    }
  }

  void _scheduleIfNeeded() {
    if (!widget.enabled || _hasScheduled) {
      return;
    }
    _hasScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showWhenReady());
    });
  }

  Future<void> _showWhenReady() async {
    BuildContext? overlayContext;
    for (var attempt = 0; attempt < 30; attempt++) {
      if (!mounted || !widget.enabled) {
        return;
      }
      overlayContext = widget.navigatorKey.currentState?.overlay?.context;
      if (overlayContext != null && overlayContext.mounted) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!mounted ||
        !widget.enabled ||
        overlayContext == null ||
        !overlayContext.mounted) {
      return;
    }
    await showAppAdaptiveModal<void>(
      context: overlayContext,
      modalKey: const Key('web-usage-notice-dialog'),
      desktopWidth: 440,
      mobileMaxHeightFactor: 0.65,
      variant: widget.platform == AppPlatform.mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      builder: (_) => const WebUsageNoticeDialog(),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class WebUsageNoticeDialog extends ConsumerWidget {
  const WebUsageNoticeDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppNoticeCard(
          leadingIcon: Icons.devices_outlined,
          title: l10n.webUsageNoticeTitle,
          description: l10n.webUsageNoticeDescription,
        ),
        SizedBox(height: spacing.lg),
        AppButton(
          key: const Key('web-usage-notice-download-button'),
          label: l10n.webUsageNoticeDownloadClient,
          icon: const Icon(Icons.open_in_new_rounded),
          variant: AppButtonVariant.primary,
          onPressed: () => openWikiGuide(context, ref, 'download'),
        ),
        SizedBox(height: spacing.sm),
        AppButton(
          key: const Key('web-usage-notice-continue-button'),
          label: l10n.webUsageNoticeContinue,
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
