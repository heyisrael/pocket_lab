import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pocket_lab/core/entities.dart';
import 'package:pocket_lab/core/lab_controller.dart';
import 'package:pocket_lab/ui/lab_app.dart';
import 'controller_test.dart' show TestEngine;

void main() {
  for (final width in [360.0, 412.0, 768.0, 1440.0]) {
    testWidgets('All screens fit at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final c = LabController(TestEngine());
      await c.restore();
      await tester.pumpWidget(PocketLabApp(controller: c, showSplash: false));
      await tester.pump();
      expect(find.text('Your ideas.\nYour device.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final page in [1, 2, 3]) {
        c.navigate(page);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      c.chooseTask(LabTask.summarise);
      await tester.pump();
      expect(find.text('Find the key points.'), findsOneWidget);
      expect(
        find.text('Playground'),
        width < 1000 ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Try some meeting notes'));
      await tester.pump();
      expect(
        find.textContaining('Finish the design by Friday.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Conversation settings'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Compute'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
    });
  }
  testWidgets(
    'Light and dark palette, persistent theme action, no preview copy',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final c = LabController(TestEngine());
      await c.restore();
      await tester.pumpWidget(PocketLabApp(controller: c, showSplash: false));
      await tester.pump();
      await tester.tap(find.byTooltip('Switch appearance'));
      await tester.pump();
      expect(c.themeMode, ThemeMode.dark);
      expect(find.textContaining('Interactive UI preview'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
    },
  );
  testWidgets('Splash disappears and leaves the actual playground', (
    tester,
  ) async {
    final c = LabController(TestEngine());
    await tester.pumpWidget(PocketLabApp(controller: c));
    expect(find.text('cket'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('cket'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    c.dispose();
  });
}
