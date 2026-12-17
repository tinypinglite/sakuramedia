import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_list_section.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/download-clients',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movie-subscriptions',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 20,
        'total': 0,
      },
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'mobile MovieSubscriptionListSection shows policy and docs actions inside rules drawer',
    (tester) async {
      final openedUris = <Uri>[];

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: true,
        overrides: [
          externalUrlOpenerProvider.overrideWithValue((uri) async {
            openedUris.add(uri);
            return true;
          }),
        ],
        home: const MovieSubscriptionListSection(mobile: true),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppNoticeCard), findsNothing);
      final rulesButton = find.byKey(
        const Key('movie-subscriptions-rules-button'),
      );
      expect(rulesButton, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(rulesButton));

      await tester.tap(rulesButton);
      await tester.pumpAndSettle();

      final drawerFinder = find.byKey(
        const Key('movie-subscriptions-rules-drawer'),
      );
      expect(drawerFinder, findsOneWidget);

      final policyInDrawer = find.descendant(
        of: drawerFinder,
        matching: find.text(l10n.subscriptionConfigureSelectionPolicyAction),
      );
      final docsInDrawer = find.descendant(
        of: drawerFinder,
        matching: find.text(l10n.featureGuideDocsAction),
      );
      expect(policyInDrawer, findsOneWidget);
      expect(docsInDrawer, findsOneWidget);

      await tester.tap(docsInDrawer);
      await tester.pumpAndSettle();

      expect(
        openedUris.single.toString(),
        'https://tinypinglite.github.io/sakuramedia/zh-CN/manual/subscriptions',
      );
    },
  );

  testWidgets(
    'desktop MovieSubscriptionListSection shows policy and docs actions inside rules popover',
    (tester) async {
      final openedUris = <Uri>[];

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [
          externalUrlOpenerProvider.overrideWithValue((uri) async {
            openedUris.add(uri);
            return true;
          }),
        ],
        home: const MovieSubscriptionListSection(mobile: false),
      );
      await tester.pumpAndSettle();

      final rulesButton = find.byKey(
        const Key('movie-subscriptions-rules-button'),
      );
      expect(rulesButton, findsOneWidget);
      final l10n = AppLocalizations.of(tester.element(rulesButton));

      await tester.tap(rulesButton);
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.subscriptionConfigureSelectionPolicyAction),
        findsNWidgets(2),
      );
      expect(find.text(l10n.featureGuideDocsAction), findsOneWidget);

      await tester.tap(find.text(l10n.featureGuideDocsAction));
      await tester.pumpAndSettle();

      expect(
        openedUris.single.toString(),
        'https://tinypinglite.github.io/sakuramedia/zh-CN/manual/subscriptions',
      );
    },
  );

  testWidgets(
    'desktop rules popover docs fallback uses mounted outer context after close',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        overrides: [
          externalUrlOpenerProvider.overrideWithValue((_) async => false),
        ],
        home: const MovieSubscriptionListSection(mobile: false),
      );
      await tester.pumpAndSettle();

      final rulesButton = find.byKey(
        const Key('movie-subscriptions-rules-button'),
      );
      final l10n = AppLocalizations.of(tester.element(rulesButton));
      await tester.tap(rulesButton);
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.featureGuideDocsAction));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(l10n.shellBrowserOpenFailedCopied), findsOneWidget);
      dismissAllToast();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
