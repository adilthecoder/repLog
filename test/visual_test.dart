import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replog/data/store.dart';
import 'package:replog/domain/models.dart';
import 'package:replog/main.dart';

void main() {
  testWidgets('render primary screens with real bundled typography', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final font = FontLoader('Manrope')
      ..addFont(rootBundle.load('assets/fonts/Manrope-400.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final db = LogDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = LogStore(db);
    await store.load();
    final p = Profile(name: 'My Training', mode: 'Expert');
    final bench = store.definitions.firstWhere((d) => d.name == 'Bench Press');
    p.pins = [bench.id];
    await store.saveProfile(p);
    for (var i = 3; i >= 1; i--) {
      final date = dateKey(DateTime.now().subtract(Duration(days: i * 7)));
      final e = ExerciseLog.create(bench, p, null)
        ..sets = [
          WorkingSet(
            complete: true,
            segments: [
              Segment(weight: toMg(15 + (3 - i) * 2.5, 'kg'), reps: 10),
            ],
          ),
        ];
      await store.saveWorkout(
        Workout(profileId: p.id, date: date, exercises: [e])..finish(),
      );
    }
    final e = ExerciseLog.create(bench, p, null)
      ..sets = [
        WorkingSet(segments: [Segment(weight: 20000000, reps: 10)]),
        WorkingSet(segments: [Segment(weight: 20000000, reps: 8)]),
      ];
    await store.saveWorkout(
      Workout(profileId: p.id, date: today(), exercises: [e]),
    );
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [storeProvider.overrideWithValue(store)],
          child: const RepLogApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('work').create(recursive: true);
        await File(
          'work/qa-$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    }

    await capture('profiles');
    await tester.tap(find.text('My Training'));
    await tester.pumpAndSettle();
    await capture('today');
    await tester.tap(find.text('Continue workout'));
    await tester.pumpAndSettle();
    await capture('workout');
    await tester.tap(find.byTooltip('Back to profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    await capture('progress');
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await capture('more');
    await tester.tap(find.text('Profile preferences'));
    await tester.pumpAndSettle();
    await capture('profile-setup');
    await tester.pumpWidget(const SizedBox());
  });
}
