import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/app/app_version_info_state.dart';
import 'package:sakuramedia/app/providers/app_shell_providers.dart';
import 'package:sakuramedia/app/providers/app_update_check_provider.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/config/app_release_channels.dart';
import 'package:sakuramedia/features/activity/data/announcements_api.dart';
import 'package:sakuramedia/features/settings/data/plugin_dto.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/features/activity/widgets/sidebar_version_info.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/logged_in_session_store.dart';
import '../../../support/preview_helpers.dart';
import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  testWidgets('version container wires update state and failed release links', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final sessionStore = await buildLoggedInSessionStore();
    final bundle = await createTestApiBundle(sessionStore);
    addTearDown(bundle.dispose);
    addTearDown(sessionStore.dispose);

    final openedUris = <Uri>[];
    var pluginUpdatesCount = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await pumpPreviewApp(
      tester,
      home: SidebarVersionInfo(
        onOpenPluginUpdates: () => pluginUpdatesCount += 1,
      ),
      size: const Size(304, 600),
      theme: buildSakuraMobileThemeData(),
      platform: TargetPlatform.android,
      appPlatform: AppPlatform.mobile,
      bundle: bundle,
      extraOverrides: [
        appVersionInfoProvider.overrideWith(_FixedVersionInfo.new),
        pluginsProvider.overrideWith(_PluginsWithUpdates.new),
        appUpdateCheckProvider.overrideWith(_UpdatesAvailable.new),
        externalUrlOpenerProvider.overrideWithValue((uri) async {
          openedUris.add(uri);
          return false;
        }),
      ],
    );

    final l10n = AppLocalizations.of(
      tester.element(find.byType(SidebarVersionFooter)),
    );
    await tester.tap(find.byType(SidebarVersionFooter));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sidebar-update-notice')), findsOneWidget);
    expect(find.text(l10n.shellClientReleasePage), findsOneWidget);
    expect(find.text(l10n.shellServerReleasePage), findsOneWidget);
    expect(find.text(l10n.shellViewPluginUpdates), findsOneWidget);

    await tester.tap(find.text(l10n.shellClientReleasePage));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    expect(openedUris.single, Uri.parse(AppReleaseChannels.frontendPageUrl));
    expect(find.byType(AppGlassToast), findsOneWidget);
    expect(
      tester.widget<AppGlassToast>(find.byType(AppGlassToast)).tone,
      AppToastTone.error,
    );

    dismissAllToast();
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();

    await tester.tap(find.byType(SidebarVersionFooter));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.shellViewPluginUpdates));
    await tester.pumpAndSettle();

    expect(pluginUpdatesCount, 1);
  });

  testWidgets(
    'footer hides update-only entries when current and opens unseen announcement',
    (tester) async {
      String? openedAnnouncementId;

      await pumpWithProviders(
        tester,
        mobile: true,
        home: Center(
          child: SizedBox(
            width: 300,
            child: SidebarVersionFooter(
              version: const AppVersionInfoState(
                frontendVersion: '1.2.3',
                backendVersion: 'v1.0.0',
              ),
              pluginUpdates: 0,
              updates: AppUpdateCheckState.initial,
              announcements: <AnnouncementDto>[
                AnnouncementDto(
                  id: 'notice-1',
                  level: AnnouncementLevel.warning,
                  titleI18n: const <String, String>{
                    'zh-CN': '系统维护通知',
                    'en': 'Maintenance notice',
                  },
                  bodyI18n: const <String, String>{
                    'zh-CN': '今晚进行维护',
                    'en': 'Maintenance tonight',
                  },
                  publishedAt: DateTime.utc(2026, 11, 12, 8),
                ),
              ],
              hasUnseenAnnouncements: true,
              onOpenAnnouncement: (announcement) {
                openedAnnouncementId = announcement.id;
              },
              onOpenFrontendRelease: () {},
              onOpenBackendRelease: () {},
              onOpenPluginUpdates: () {},
            ),
          ),
        ),
      );

      final l10n = AppLocalizations.of(
        tester.element(find.byType(SidebarVersionFooter)),
      );
      expect(
        find.byKey(const Key('sidebar-version-update-dot')),
        findsOneWidget,
      );

      await tester.tap(find.byType(SidebarVersionFooter));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sidebar-update-notice')), findsNothing);
      expect(find.text(l10n.shellClientReleasePage), findsNothing);
      expect(find.text(l10n.shellServerReleasePage), findsNothing);
      expect(find.text(l10n.shellViewPluginUpdates), findsNothing);
      expect(
        find.byKey(const Key('sidebar-announcements-section')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('sidebar-announcement-notice-1')));
      await tester.pumpAndSettle();
      expect(openedAnnouncementId, 'notice-1');
    },
  );

  testWidgets('footer exposes optional feature guide entry when provided', (
    tester,
  ) async {
    var featureGuideTaps = 0;

    await pumpWithProviders(
      tester,
      mobile: false,
      home: Center(
        child: SizedBox(
          width: 300,
          child: SidebarVersionFooter(
            version: const AppVersionInfoState(
              frontendVersion: '1.2.3',
              backendVersion: 'v1.0.0',
            ),
            pluginUpdates: 0,
            updates: AppUpdateCheckState.initial,
            onOpenFrontendRelease: () {},
            onOpenBackendRelease: () {},
            onOpenPluginUpdates: () {},
            onOpenFeatureGuide: () => featureGuideTaps += 1,
          ),
        ),
      ),
    );

    final l10n = AppLocalizations.of(
      tester.element(find.byType(SidebarVersionFooter)),
    );
    await tester.tap(find.byType(SidebarVersionFooter));
    await tester.pumpAndSettle();

    expect(find.text(l10n.featureGuideEntryLabel), findsOneWidget);
    await tester.tap(find.text(l10n.featureGuideEntryLabel));
    await tester.pumpAndSettle();

    expect(featureGuideTaps, 1);
  });
}

class _FixedVersionInfo extends AppVersionInfo {
  @override
  AppVersionInfoState build() => const AppVersionInfoState(
    frontendVersion: '1.2.3',
    backendVersion: 'v1.0.0',
  );
}

class _PluginsWithUpdates extends Plugins {
  @override
  Future<PluginsState> build() async {
    return const PluginsState(
      plugins: <PluginSummaryDto>[],
      updates: <String, PluginReleaseUpdate>{
        'demo_plugin': PluginReleaseUpdate(
          version: '2.0.0',
          notes: '',
          assetUrl: 'https://example.com/demo.zip',
          assetFileName: 'demo.zip',
        ),
        'another_plugin': PluginReleaseUpdate(
          version: '3.0.0',
          notes: '',
          assetUrl: 'https://example.com/another.zip',
          assetFileName: 'another.zip',
        ),
      },
    );
  }
}

class _UpdatesAvailable extends AppUpdateCheck {
  @override
  AppUpdateCheckState build() => const AppUpdateCheckState(
    frontendUpdateVersion: '1.3.0',
    backendUpdateVersion: 'v1.1.0',
  );
}
