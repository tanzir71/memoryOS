import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memoryos/app/providers.dart';
import 'package:memoryos/data/database.dart';
import 'package:memoryos/data/demo_seeder.dart';
import 'package:memoryos/engine/rules_loader.dart';
import 'package:memoryos/main.dart';

Future<void> _loadBundledFonts() async {
  final manifestJson = await rootBundle.loadString('FontManifest.json');
  final List<dynamic> manifest = jsonDecode(manifestJson) as List<dynamic>;
  for (final entry in manifest) {
    final map = entry as Map<String, dynamic>;
    final family = map['family'] as String;
    final fonts = map['fonts'] as List<dynamic>;
    final loader = FontLoader(family);
    for (final f in fonts) {
      final asset = (f as Map<String, dynamic>)['asset'] as String;
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}

Future<void> _pumpBounded(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  late EngineRules rules;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadBundledFonts();
    rules = await EngineRules.loadFromAssets();
  });

  Future<void> renderGolden(
    WidgetTester tester, {
    required String name,
    required String route,
    Future<void> Function(WidgetTester tester)? afterPump,
  }) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = MemoryDatabase.inMemory();
    await seedDemoDatabase(db, rules);

    final threads = await db.select(db.memoryThread).get();
    final people = await db.select(db.person).get();
    final series = await db.select(db.series).get();

    final resolvedRoute = route
        .replaceAll(
          ':conversationThreadId',
          '${threads.firstWhere((t) => t.title.toLowerCase().contains('quote')).id}',
        )
        .replaceAll(
          ':meetingThreadId',
          '${threads.firstWhere((t) => t.kind == 'meeting').id}',
        )
        .replaceAll(
          ':personId',
          '${people.firstWhere((p) => p.displayName.contains('Nabila')).id}',
        )
        .replaceAll(
          ':seriesId',
          '${series.firstWhere((s) => s.kind == 'recharge').id}',
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          isDemoModeProvider.overrideWithValue(true),
          referenceDateProvider.overrideWithValue(demoReferenceDate),
        ],
        child: MemoryOSApp(initialLocation: resolvedRoute),
      ),
    );
    await _pumpBounded(tester);

    if (afterPump != null) {
      await afterPump(tester);
      await _pumpBounded(tester);
    }

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await db.close();
  }

  testWidgets('01 Today golden', (tester) async {
    await renderGolden(tester, name: '01_today', route: '/today');
  });

  testWidgets('02 Thread golden', (tester) async {
    await renderGolden(
      tester,
      name: '02_thread',
      route: '/thread/:conversationThreadId',
    );
  });

  testWidgets('03 Person golden', (tester) async {
    await renderGolden(tester, name: '03_person', route: '/person/:personId');
  });

  testWidgets('04 Meeting golden', (tester) async {
    await renderGolden(
      tester,
      name: '04_meeting',
      route: '/meeting/:meetingThreadId',
    );
  });

  testWidgets('05 What MemoryOS sees golden', (tester) async {
    await renderGolden(tester, name: '05_sees', route: '/sees');
  });

  testWidgets('06 Link check sheet golden', (tester) async {
    await renderGolden(
      tester,
      name: '06_link_check',
      route: '/today',
      afterPump: (t) async {
        await t.tap(find.byKey(const Key('open_link_check_button')));
      },
    );
  });

  testWidgets('07 Threads golden', (tester) async {
    await renderGolden(tester, name: '07_threads', route: '/threads');
  });

  testWidgets('08 Ahead golden', (tester) async {
    await renderGolden(tester, name: '08_ahead', route: '/ahead');
  });

  testWidgets('09 Pattern golden', (tester) async {
    await renderGolden(
      tester,
      name: '09_pattern',
      route: '/pattern/:seriesId',
    );
  });

  testWidgets('10 History onboarding golden', (tester) async {
    await renderGolden(
      tester,
      name: '10_history',
      route: '/onboarding?step=3',
    );
  });

  testWidgets('11 Patterns golden', (tester) async {
    await renderGolden(tester, name: '11_patterns', route: '/patterns');
  });

  testWidgets('People tab golden', (tester) async {
    await renderGolden(tester, name: 'people', route: '/people');
  });

  testWidgets('Search screen golden', (tester) async {
    await renderGolden(
      tester,
      name: 'search',
      route: '/search',
      afterPump: (t) async {
        await t.enterText(find.byType(TextField), 'quote');
      },
    );
  });
}
