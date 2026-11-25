import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:replog/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android profile and workout persistence smoke', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create workout profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Profile name'),
      'Android Smoke',
    );
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Android Smoke'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan / log workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add exercises'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search exercises'),
      'Push-ups',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Push-ups'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm working set'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish workout'));
    await tester.pumpAndSettle();
    expect(find.text('Session complete'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View workout'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 confirmed sets'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
