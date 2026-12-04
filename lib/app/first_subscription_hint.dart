import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/onboarding_store.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/actors/providers/actor_subscription_toggle_provider.dart';
import 'package:sakuramedia/features/movies/providers/mutation_events_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

/// 首次成功订阅影片或订阅女优时，各自弹一次语义说明弹窗。
///
/// 不拦截用户当前操作，但需要点击「知道了」确认，确保用户分清
/// 「女优追更同步」与「影片自动求片下载」的区别。
class FirstSubscriptionHintHost extends ConsumerStatefulWidget {
  const FirstSubscriptionHintHost({
    super.key,
    required this.onboardingStore,
    required this.platform,
    required this.navigatorKey,
    required this.onOpenDownloadSelectionPolicy,
    required this.child,
  });

  final OnboardingStore onboardingStore;
  final AppPlatform platform;
  final GlobalKey<NavigatorState> navigatorKey;
  final VoidCallback onOpenDownloadSelectionPolicy;
  final Widget child;

  @override
  ConsumerState<FirstSubscriptionHintHost> createState() =>
      _FirstSubscriptionHintHostState();
}

class _FirstSubscriptionHintHostState
    extends ConsumerState<FirstSubscriptionHintHost> {
  bool _isShowing = false;

  Future<void> _maybeShowHint({
    required bool hasSeen,
    required Future<void> Function() markSeen,
    required Key modalKey,
    required Widget Function(BuildContext modalContext) modalBuilder,
  }) async {
    if (_isShowing || hasSeen) {
      return;
    }
    final overlayContext = widget.navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null || !overlayContext.mounted) {
      return;
    }
    _isShowing = true;
    try {
      await markSeen();
      if (!mounted || !overlayContext.mounted) {
        return;
      }
      await showAppAdaptiveModal<void>(
        context: overlayContext,
        modalKey: modalKey,
        desktopWidth: 440,
        mobileMaxHeightFactor: 0.65,
        variant: widget.platform == AppPlatform.mobile
            ? AppAdaptiveModalVariant.drawer
            : AppAdaptiveModalVariant.dialog,
        builder: modalBuilder,
      );
    } finally {
      _isShowing = false;
    }
  }

  Future<void> _maybeShowMovieHint() => _maybeShowHint(
    hasSeen: widget.onboardingStore.hasSeenMovieSubscriptionHint,
    markSeen: widget.onboardingStore.markMovieSubscriptionHintSeen,
    modalKey: const Key('first-movie-subscription-hint'),
    modalBuilder: (modalContext) {
      final l10n = AppLocalizations.of(modalContext);
      return _FirstSubscriptionHintModal(
        icon: Icons.bookmark_added_outlined,
        title: l10n.firstMovieSubscriptionHintTitle,
        description: l10n.firstMovieSubscriptionHintDescription,
        points: <String>[
          l10n.firstMovieSubscriptionHintPoint1,
          l10n.firstMovieSubscriptionHintPoint2,
        ],
        secondaryActionLabel: l10n.firstMovieSubscriptionHintPolicyAction,
        secondaryActionKey: const Key('first-movie-subscription-hint-policy'),
        onSecondaryAction: () {
          Navigator.of(modalContext).pop();
          widget.onOpenDownloadSelectionPolicy();
        },
        dismissLabel: l10n.subscriptionHintDismiss,
        dismissKey: const Key('first-movie-subscription-hint-dismiss'),
        onDismiss: () => Navigator.of(modalContext).maybePop(),
      );
    },
  );

  Future<void> _maybeShowActorHint() => _maybeShowHint(
    hasSeen: widget.onboardingStore.hasSeenActorSubscriptionHint,
    markSeen: widget.onboardingStore.markActorSubscriptionHintSeen,
    modalKey: const Key('first-actor-subscription-hint'),
    modalBuilder: (modalContext) {
      final l10n = AppLocalizations.of(modalContext);
      return _FirstSubscriptionHintModal(
        icon: Icons.favorite_outline_rounded,
        title: l10n.firstActorSubscriptionHintTitle,
        description: l10n.firstActorSubscriptionHintDescription,
        points: <String>[
          l10n.firstActorSubscriptionHintPoint1,
          l10n.firstActorSubscriptionHintPoint2,
        ],
        dismissLabel: l10n.subscriptionHintDismiss,
        dismissKey: const Key('first-actor-subscription-hint-dismiss'),
        onDismiss: () => Navigator.of(modalContext).maybePop(),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(movieSubscriptionEventsProvider, (_, next) {
      final changes = next.value;
      if (changes != null && changes.any((change) => change.isSubscribed)) {
        unawaited(_maybeShowMovieHint());
      }
    });
    ref.listen(actorSubscriptionEventsProvider, (_, next) {
      if (next.value?.isSubscribed == true) {
        unawaited(_maybeShowActorHint());
      }
    });
    return widget.child;
  }
}

class _FirstSubscriptionHintModal extends StatelessWidget {
  const _FirstSubscriptionHintModal({
    required this.icon,
    required this.title,
    required this.description,
    required this.points,
    required this.dismissLabel,
    required this.dismissKey,
    required this.onDismiss,
    this.secondaryActionLabel,
    this.secondaryActionKey,
    this.onSecondaryAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final List<String> points;
  final String dismissLabel;
  final Key dismissKey;
  final VoidCallback onDismiss;
  final String? secondaryActionLabel;
  final Key? secondaryActionKey;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    final primary = Theme.of(context).colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppNoticeCard(leadingIcon: icon, title: title, description: description),
        SizedBox(height: spacing.md),
        for (var index = 0; index < points.length; index++) ...<Widget>[
          if (index > 0) SizedBox(height: spacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.only(top: spacing.xs / 2),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  size: tokens.iconSize2xs,
                  color: primary,
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  points[index],
                  style: context.appText.caption.copyWith(
                    color: context.appTextPalette.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
        SizedBox(height: spacing.lg),
        if (secondaryActionLabel != null && onSecondaryAction != null)
          Row(
            children: <Widget>[
              Expanded(
                child: AppButton(
                  key: secondaryActionKey,
                  label: secondaryActionLabel!,
                  variant: AppButtonVariant.tonal,
                  onPressed: onSecondaryAction,
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: AppButton(
                  key: dismissKey,
                  label: dismissLabel,
                  variant: AppButtonVariant.primary,
                  onPressed: onDismiss,
                ),
              ),
            ],
          )
        else
          SizedBox(
            width: double.infinity,
            child: AppButton(
              key: dismissKey,
              label: dismissLabel,
              variant: AppButtonVariant.primary,
              onPressed: onDismiss,
            ),
          ),
      ],
    );
  }
}
