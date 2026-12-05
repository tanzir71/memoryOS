import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memoryos/app/providers.dart';
import 'package:memoryos/data/database.dart';
import 'package:memoryos/data/demo_seeder.dart';
import 'package:memoryos/engine/rules_loader.dart';
import 'package:memoryos/main.dart';

Future<void> _pumpBounded(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 80));
  await tester.pump(const Duration(milliseconds: 80));
}

Future<void> _teardownApp(WidgetTester tester, MemoryDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await db.close();
}

void main() {
  late EngineRules rules;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    rules = await EngineRules.loadFromAssets();
  });

  testWidgets('Today: tapping done marks an open loop closed in DB', (
    tester,
  ) async {
    final db = MemoryDatabase.inMemory();
    await seedDemoDatabase(db, rules);

    final openBefore = await (db.select(db.openLoop)
          ..where((t) => t.owner.equals('me') & t.state.equals('open')))
        .get();
    expect(openBefore, isNotEmpty);
    final targetId = openBefore.first.id;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          isDemoModeProvider.overrideWithValue(true),
          referenceDateProvider.overrideWithValue(demoReferenceDate),
        ],
        child: const MemoryOSApp(initialLocation: '/today'),
      ),
    );
    await _pumpBounded(tester);

    final doneBtn = find.byKey(Key('done_loop_$targetId'));
    expect(doneBtn, findsOneWidget);
    await tester.ensureVisible(doneBtn);
    await tester.tap(doneBtn);
    await _pumpBounded(tester);

    final after = await (db.select(db.openLoop)
          ..where((t) => t.id.equals(targetId)))
        .getSingle();
    expect(after.state, 'done');

    await _teardownApp(tester, db);
  });

  testWidgets('Link check sheet: Yes adds to thread and No keeps separate', (
    tester,
  ) async {
    final db = MemoryDatabase.inMemory();
    await seedDemoDatabase(db, rules);

    final suggested = await (db.select(db.signalLink)
          ..where((t) => t.state.equals('suggested')))
        .get();
    expect(suggested, isNotEmpty);
    final link = suggested.first;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          isDemoModeProvider.overrideWithValue(true),
          referenceDateProvider.overrideWithValue(demoReferenceDate),
        ],
        child: const MemoryOSApp(initialLocation: '/today'),
      ),
    );
    await _pumpBounded(tester);

    final linkBtn = find.byKey(const Key('open_link_check_button'));
    expect(linkBtn, findsOneWidget);
    await tester.tap(linkBtn);
    await _pumpBounded(tester);

    expect(find.text('One reason only, so asking'), findsOneWidget);
    expect(find.text('Yes, add it'), findsOneWidget);
    expect(find.text('No, keep separate'), findsOneWidget);

    await tester.tap(find.text('Yes, add it'));
    await _pumpBounded(tester);

    final updated = await (db.select(db.signalLink)
          ..where((t) => t.id.equals(link.id)))
        .getSingle();
    expect(updated.state, 'linked');

    await _teardownApp(tester, db);
  });

  testWidgets('Link check sheet: No rejects suggested link', (tester) async {
    final db = MemoryDatabase.inMemory();
    await seedDemoDatabase(db, rules);

    final suggested = await (db.select(db.signalLink)
          ..where((t) => t.state.equals('suggested')))
        .get();
    final link = suggested.first;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          isDemoModeProvider.overrideWithValue(true),
          referenceDateProvider.overrideWithValue(demoReferenceDate),
        ],
        child: const MemoryOSApp(initialLocation: '/today'),
      ),
    );
    await _pumpBounded(tester);

    await tester.tap(find.byKey(const Key('open_link_check_button')));
    await _pumpBounded(tester);
    await tester.tap(find.text('No, keep separate'));
    await _pumpBounded(tester);

    final updated = await (db.select(db.signalLink)
          ..where((t) => t.id.equals(link.id)))
        .getSingle();
    expect(updated.state, 'rejected');

    await _teardownApp(tester, db);
  });

  testWidgets('Patterns: DecisionControl updates series decision in DB', (
    tester,
  ) async {
    final db = MemoryDatabase.inMemory();
    await seedDemoDatabase(db, rules);

    final undecidedBefore = await (db.select(db.series)
          ..where((t) => t.decision.equals('undecided')))
        .get();
    expect(undecidedBefore, isNotEmpty);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          isDemoModeProvider.overrideWithValue(true),
          referenceDateProvider.overrideWithValue(demoReferenceDate),
        ],
        child: const MemoryOSApp(initialLocation: '/patterns'),
      ),
    );
    await _pumpBounded(tester);

    final dropFinder = find.text('Drop').first;
    await tester.ensureVisible(dropFinder);
    await tester.tap(dropFinder);
    await _pumpBounded(tester);

    final dropped = await (db.select(db.series)
          ..where((t) => t.decision.equals('drop')))
        .get();
    expect(dropped, isNotEmpty);

    await _teardownApp(tester, db);
  });

  testWidgets('What MemoryOS sees: Pause 1 hour sets pause and flips pill', (
    tester,
  ) async {
    final db = MemoryDatabase.inMemory();
    await seedDemoDatabase(db, rules);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          isDemoModeProvider.overrideWithValue(true),
          referenceDateProvider.overrideWithValue(demoReferenceDate),
        ],
        child: const MemoryOSApp(initialLocation: '/sees'),
      ),
    );
    await _pumpBounded(tester);

    expect(find.text('Capturing'), findsOneWidget);
    expect(find.text('Pause 1 hour'), findsOneWidget);

    await tester.tap(find.text('Pause 1 hour'));
    await _pumpBounded(tester);

    expect(find.text('Resume'), findsOneWidget);
    final saved = await db.getSetting('capture_paused_until');
    expect(int.tryParse(saved ?? '0'), greaterThan(0));

    await _teardownApp(tester, db);
  });
}
