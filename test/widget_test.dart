import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replog/data/store.dart';
import 'package:replog/domain/models.dart';
import 'package:replog/main.dart';

void main() {
  testWidgets('create profile, record bodyweight set, finish, view history', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = LogDatabase(NativeDatabase.memory());
    final store = LogStore(db);
    await store.load();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeProvider.overrideWithValue(store)],
        child: const RepLogApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create workout profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Profile name'),
      'Test Athlete',
    );
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(store.profiles.single.name, 'Test Athlete');
    await tester.tap(find.text('Test Athlete'));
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
    expect(find.text('Reps'), findsOneWidget);
    expect(find.textContaining('Per side'), findsNothing);
    await tester.tap(find.text('Confirm working set'));
    await tester.pumpAndSettle();
    expect(store.days.single.completedSets, 1);
    await tester.tap(find.text('Finish workout'));
    await tester.pumpAndSettle();
    expect(find.text('Session complete'), findsOneWidget);
    expect(store.days.single.status, 'completed');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
  testWidgets('narrow screen supports duration and distance controls', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = LogDatabase(NativeDatabase.memory());
    final store = LogStore(db);
    await store.load();
    final p = Profile(name: 'Runner');
    await store.saveProfile(p);
    final d = store.definitions.firstWhere((d) => d.name == 'Running');
    await store.saveWorkout(
      Workout(
        profileId: p.id,
        date: today(),
        exercises: [
          ExerciseLog.create(d, p, null)..sets = [WorkingSet()],
        ],
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeProvider.overrideWithValue(store)],
        child: const RepLogApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Runner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue workout'));
    await tester.pumpAndSettle();
    expect(find.text('Duration (seconds)'), findsOneWidget);
    expect(find.text('Distance (meters)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
