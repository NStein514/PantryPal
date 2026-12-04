import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pantrypal/l10n/l10n.dart';
import 'package:pantrypal/screens/intro_screen.dart';
import '../helpers.dart';

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [const Size(320, 640), const Size(640, 320)]) {
      testWidgets('notification explanation is reachable in $locale at $size with large text', (tester) async {
        await tester.binding.setSurfaceSize(size);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(() {
          tester.binding.setSurfaceSize(null);
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });
        var completed = false;
        await tester.pumpWidget(testApp(IntroScreen(onDone: () => completed = true), locale: locale));
        await tester.pumpAndSettle();
        final strings = AppLocalizations.of(tester.element(find.byType(IntroScreen)))!;
        await tester.tap(find.text(strings.introNext));
        await tester.pumpAndSettle();
        final explanation = find.text(strings.introRemindBody);
        expect(explanation, findsOneWidget);
        await Scrollable.ensureVisible(tester.element(explanation), alignment: 1);
        await tester.pumpAndSettle();
        expect(explanation.hitTestable(at: const Alignment(0, 0.95)), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(strings.introNext));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.introStart));
        expect(completed, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
