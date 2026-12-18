import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/app/web_usage_notice.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/auth/widgets/login_form_card.dart';
import 'package:sakuramedia/features/player/providers/movie_player_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_coordinators.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_surface_support.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('WebUsageNoticeHost displays modal and opens wiki download link', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    Uri? openedUri;

    await _pumpHost(
      tester,
      enabled: true,
      locale: const Locale('zh'),
      navigatorKey: navigatorKey,
      onOpenUrl: (uri) async {
        openedUri = uri;
        return true;
      },
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('web-usage-notice-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('web-usage-notice-download-button')));
    await tester.pump();
    expect(
      openedUri?.toString(),
      'https://tinypinglite.github.io/sakuramedia/zh-CN/download',
    );

    await tester.tap(find.byKey(const Key('web-usage-notice-continue-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('web-usage-notice-dialog')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WebUsageNoticeHost uses English wiki download link', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    Uri? openedUri;

    await _pumpHost(
      tester,
      enabled: true,
      locale: const Locale('en'),
      navigatorKey: navigatorKey,
      onOpenUrl: (uri) async {
        openedUri = uri;
        return true;
      },
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('web-usage-notice-download-button')));
    await tester.pump();
    expect(
      openedUri?.toString(),
      'https://tinypinglite.github.io/sakuramedia/download',
    );
  });

  testWidgets('WebUsageNoticeHost stays hidden when disabled', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();

    await _pumpHost(
      tester,
      enabled: false,
      locale: const Locale('zh'),
      navigatorKey: navigatorKey,
      onOpenUrl: (_) async => true,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('web-usage-notice-dialog')), findsNothing);
  });

  test('resolveInitialLoginBaseUrl prefills origin on web when empty', () {
    expect(
      resolveInitialLoginBaseUrl(
        savedBaseUrl: '',
        isWeb: true,
        baseUri: Uri.parse('http://192.168.1.10:38000/#/login'),
      ),
      'http://192.168.1.10:38000',
    );
    expect(
      resolveInitialLoginBaseUrl(
        savedBaseUrl: 'https://saved.example.com',
        isWeb: true,
        baseUri: Uri.parse('http://192.168.1.10:38000/#/login'),
      ),
      'https://saved.example.com',
    );
    expect(
      resolveInitialLoginBaseUrl(
        savedBaseUrl: '',
        isWeb: false,
        baseUri: Uri.parse('http://192.168.1.10:38000/#/login'),
      ),
      '',
    );
  });

  test('isWebAutoplayBlockedError matches browser autoplay rejections', () {
    expect(
      isWebAutoplayBlockedError(
        "NotAllowedError: play() failed because the user didn't interact with the document first.",
      ),
      isTrue,
    );
    expect(
      isWebAutoplayBlockedError(
        'The request is not allowed by the user agent or the current platform.',
      ),
      isTrue,
    );
    expect(isWebAutoplayBlockedError('MEDIA_ELEMENT_ERROR: Format error'), isFalse);
  });

  test('MoviePlayerSubtitleCoordinator ignores calls when disabled', () async {
    var loadCalls = 0;
    var applyCalls = 0;
    final coordinator = MoviePlayerSubtitleCoordinator(
      enabled: false,
      initialState: const MoviePlayerSubtitleState(
        options: <MoviePlayerSubtitleOption>[
          MoviePlayerSubtitleOption(
            subtitleId: 1,
            label: 'zh',
            resolvedUrl: '/files/subtitles/1',
          ),
        ],
        selectedSubtitleId: 1,
        isLoading: false,
        fetchStatus: 'completed',
        errorMessage: null,
      ),
      setSubtitleTrack: (SubtitleTrack _) async {
        applyCalls++;
      },
      loadSubtitleText: (_) async {
        loadCalls++;
        return 'subtitle';
      },
      onError: () {},
      onApplied: (_) {},
    );
    addTearDown(coordinator.dispose);

    coordinator.maybeApplySelected(isSurfaceReady: true);
    await coordinator.select(1);

    expect(loadCalls, 0);
    expect(applyCalls, 0);
  });
}

Future<void> _pumpHost(
  WidgetTester tester, {
  required bool enabled,
  required Locale locale,
  required GlobalKey<NavigatorState> navigatorKey,
  required ExternalUrlOpener onOpenUrl,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [externalUrlOpenerProvider.overrideWithValue(onOpenUrl)],
      child: WebUsageNoticeHost(
        enabled: enabled,
        platform: AppPlatform.desktop,
        navigatorKey: navigatorKey,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: sakuraDesktopThemeData,
          locale: locale,
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          home: const Scaffold(body: Text('home')),
        ),
      ),
    ),
  );
}
