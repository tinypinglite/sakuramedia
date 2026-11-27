import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets('bottom form shows the scroll cue in a drawer shell', (
    tester,
  ) async {
    await _pumpForm(tester, isDrawer: true);

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    expect(
      find.byKey(const Key('app-bottom-drawer-scroll-cue')),
      findsOneWidget,
    );
  });

  testWidgets('bottom form hides the scroll cue in a desktop dialog shell', (
    tester,
  ) async {
    await _pumpForm(tester, isDrawer: false);

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    expect(find.byKey(const Key('app-bottom-drawer-scroll-cue')), findsNothing);
  });

  testWidgets('direct bottom drawer form keeps the scroll cue', (tester) async {
    await _pumpForm(tester);

    expect(
      find.byKey(const Key('app-bottom-drawer-scroll-cue')),
      findsOneWidget,
    );
  });

  testWidgets('desktop form locks dismiss controller and renders extraAction', (
    tester,
  ) async {
    final dismissController = AppModalDismissController();
    addTearDown(dismissController.dispose);
    var submits = 0;

    Widget buildForm({required bool submitting}) => MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
      theme: sakuraDesktopThemeData,
      home: Scaffold(
        body: SizedBox(
          width: 420,
          height: 320,
          child: AppBottomFormSheet.desktop(
            formKey: GlobalKey<FormState>(),
            title: '桌面编辑表单',
            body: const SizedBox(height: 60, child: Text('正文')),
            submitKey: const Key('desktop-form-submit'),
            isSubmitting: submitting,
            dismissController: dismissController,
            extraAction: const Text('测试', key: Key('desktop-form-extra')),
            onSubmit: () => submits++,
          ),
        ),
      ),
    );

    await tester.pumpWidget(buildForm(submitting: false));
    await tester.pumpAndSettle();
    expect(dismissController.locked, isFalse);
    expect(find.byKey(const Key('desktop-form-extra')), findsOneWidget);
    expect(find.byKey(const Key('app-bottom-drawer-scroll-cue')), findsNothing);

    await tester.tap(find.byKey(const Key('desktop-form-submit')));
    await tester.pump();
    expect(submits, 1);

    await tester.pumpWidget(buildForm(submitting: true));
    await tester.pump();
    expect(dismissController.locked, isTrue);

    await tester.pumpWidget(buildForm(submitting: false));
    await tester.pump();
    expect(dismissController.locked, isFalse);
  });

  testWidgets(
    'desktop form inside showAppAdaptiveModal locks dismissController on submit transition and initial submitting without build errors',
    (tester) async {
      final dismissController = AppModalDismissController();
      addTearDown(dismissController.dispose);
      final isSubmittingNotifier = ValueNotifier<bool>(false);
      addTearDown(isSubmittingNotifier.dispose);

      await pumpWithProviders(
        tester,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open-desktop-form'),
                onPressed: () => showAppAdaptiveModal<void>(
                  context: context,
                  variant: AppAdaptiveModalVariant.dialog,
                  dismissController: dismissController,
                  builder: (_) => ValueListenableBuilder<bool>(
                    valueListenable: isSubmittingNotifier,
                    builder: (_, submitting, _) => AppBottomFormSheet.desktop(
                      formKey: GlobalKey<FormState>(),
                      title: '桌面提交测试',
                      body: const SizedBox(height: 60, child: Text('正文')),
                      isSubmitting: submitting,
                      dismissController: dismissController,
                      onSubmit: () {},
                    ),
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
        theme: sakuraDesktopThemeData,
        physicalSize: const Size(1100, 760),
      );

      await tester.tap(find.byKey(const Key('open-desktop-form')));
      await tester.pumpAndSettle();
      expect(dismissController.locked, isFalse);

      // Transition isSubmitting false -> true inside ancestor ListenableBuilder.
      isSubmittingNotifier.value = true;
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(dismissController.locked, isTrue);

      // Close button should be disabled while locked.
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(find.text('桌面提交测试'), findsOneWidget);

      // Transition back true -> false and close.
      isSubmittingNotifier.value = false;
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(dismissController.locked, isFalse);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('桌面提交测试'), findsNothing);

      // Initial mount with isSubmitting: true also synchronizes safely.
      isSubmittingNotifier.value = true;
      await tester.tap(find.byKey(const Key('open-desktop-form')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(dismissController.locked, isTrue);
    },
  );

  testWidgets(
    'unmounting AppBottomFormSheet after external dismissController dispose throws zero errors',
    (tester) async {
      final dismissController = AppModalDismissController();

      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 320,
            child: AppBottomFormSheet.desktop(
              formKey: GlobalKey<FormState>(),
              title: '释放测试',
              body: const SizedBox(height: 60, child: Text('正文')),
              isSubmitting: true,
              dismissController: dismissController,
              onSubmit: () {},
            ),
          ),
        ),
        theme: sakuraDesktopThemeData,
        physicalSize: const Size(1100, 760),
      );
      await tester.pump();
      await tester.pump();
      expect(dismissController.locked, isTrue);

      // Caller disposes dismissController before AppBottomFormSheet unmounts.
      dismissController.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpForm(WidgetTester tester, {bool? isDrawer}) async {
  final form = SizedBox(
    width: 320,
    height: 320,
    child: AppBottomFormSheet(
      formKey: GlobalKey<FormState>(),
      title: '编辑表单',
      body: Column(
        children: [
          for (var index = 0; index < 12; index++)
            SizedBox(height: 52, child: Text('表单项 $index')),
        ],
      ),
      submitKey: const Key('bottom-form-submit'),
      isSubmitting: false,
      onSubmit: () {},
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
      theme: sakuraDesktopThemeData,
      home: Scaffold(
        body: Center(
          child: isDrawer == null
              ? form
              : AppAdaptiveModalShellScope(isDrawer: isDrawer, child: form),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
