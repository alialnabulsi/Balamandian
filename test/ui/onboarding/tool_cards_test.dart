import 'package:balamandian/ui/core/themes/app_theme.dart';
import 'package:balamandian/ui/onboarding/widgets/animated_tool_cards.dart';
import 'package:balamandian/ui/onboarding/widgets/tool_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../startup_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadStartupFonts);
  testWidgets(
    'Notes, Schedule and GPA rotate within equal, stable card bounds',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: AnimatedToolCards(compact: true),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final tiles = find.byType(ToolTile);
      final viewport = tester.getRect(find.byType(AnimatedToolCards));
      final bounds = List.generate(3, (i) => tester.getRect(tiles.at(i)));
      for (final rect in bounds) {
        expect(rect.width, closeTo(bounds.first.width, .01));
        expect(rect.height, bounds.first.height);
        expect(rect.left, greaterThanOrEqualTo(viewport.left));
        expect(rect.right, lessThanOrEqualTo(viewport.right + .01));
        expect(rect.top, viewport.top);
        expect(rect.bottom, viewport.bottom);
      }
      List<ToolTile> cards() => tester.widgetList<ToolTile>(tiles).toList();
      expect(cards()[1].label, 'Notes');
      await tester.pump(const Duration(milliseconds: 1900));
      expect(cards()[1].contentOpacity, lessThan(1));
      expect(List.generate(3, (i) => tester.getRect(tiles.at(i))), bounds);
      await tester.pump(const Duration(milliseconds: 500));
      expect(cards()[1].label, 'Schedule');
      await tester.pump(const Duration(milliseconds: 2400));
      expect(cards()[1].label, 'GPA');
      await tester.pump(const Duration(milliseconds: 2400));
      expect(cards()[1].label, 'Notes');
      expect(List.generate(3, (i) => tester.getRect(tiles.at(i))), bounds);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Tool motion pauses offscreen and stops for reduced motion', (
    tester,
  ) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: ValueListenableBuilder(
          valueListenable: visible,
          builder: (context, value, child) =>
              TickerMode(enabled: value, child: child!),
          child: const Center(
            child: SizedBox(width: 380, child: AnimatedToolCards()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1900));
    visible.value = false;
    await tester.pump();
    final card = find.byType(ToolTile).at(1);
    final paused = tester.widget<ToolTile>(card);
    await tester.pump(const Duration(seconds: 4));
    expect(tester.widget<ToolTile>(card).label, paused.label);
    expect(tester.widget<ToolTile>(card).contentOpacity, paused.contentOpacity);
    visible.value = true;
    await tester.pump();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect(tester.widget<ToolTile>(card).label, 'Notes');
    expect(tester.widget<ToolTile>(card).contentOpacity, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
