import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replog/data/store.dart';
import 'package:replog/domain/models.dart';
import 'package:replog/main.dart';
import 'package:replog/ui/workout.dart';

void main() {
  testWidgets(
    'future workout stays a plan and advanced tools remain reachable',
    (tester) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = LogDatabase(NativeDatabase.memory());
      final store = LogStore(db);
      await store.load();
      final p = Profile(name: 'Planner', mode: 'Expert');
      await store.saveProfile(p);
      final date = dateKey(DateTime.now().add(const Duration(days: 1)));
      final bench = store.definitions.firstWhere(
        (d) => d.name == 'Bench Press',
      );
      await store.saveWorkout(
        Workout(
          profileId: p.id,
          date: date,
          exercises: [
            ExerciseLog.create(bench, p, null)..sets = [WorkingSet()],
          ],
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [storeProvider.overrideWithValue(store)],
          child: MaterialApp(
            home: WorkoutScreen(profileId: p.id, date: date),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Finish workout'), findsNothing);
      expect(find.text('Save for later'), findsOneWidget);
      expect(find.text('Group exercises'), findsNothing);
      await tester.tap(find.byTooltip('Workout options'));
      await tester.pumpAndSettle();
      expect(find.text('Group exercises'), findsOneWidget);
      // Dismiss the menu and verify future performance remains prohibited.
      await tester.tapAt(const Offset(20, 450));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Confirm working set'));
      await tester.tap(find.text('Confirm working set'));
      await tester.pumpAndSettle();
      expect(store.days.single.completedSets, 0);
      expect(store.days.single.status, 'planned');
      expect(find.textContaining('not performed yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );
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
    expect(find.text('Training mode'), findsNothing);
    expect(find.text('Training preferences'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Profile name'),
      'Test Athlete',
    );
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(store.profiles.single.name, 'Test Athlete');
    await tester.tap(find.text('Test Athlete'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.text('Rest day'), findsNothing);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Add membership'), findsNothing);
    await tester.tap(find.text('Exercise library'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back to More'));
    await tester.pumpAndSettle();
    expect(find.text('Profile preferences'), findsOneWidget);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start workout'));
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
    expect(find.byTooltip('Increase Reps'), findsNothing);
    await tester.tap(find.text('Recorded · tap to edit'));
    await tester.pumpAndSettle();
    expect(store.days.single.completedSets, 0);
    await tester.tap(find.byTooltip('Increase Reps'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm working set'));
    await tester.pumpAndSettle();
    expect(
      store.days.single.exercises.single.sets.single.segments.single.reps,
      11,
    );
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
