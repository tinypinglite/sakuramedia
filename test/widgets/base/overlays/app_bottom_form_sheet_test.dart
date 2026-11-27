import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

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
