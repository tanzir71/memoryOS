import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../capture/inbox_drainer.dart';
import '../data/database.dart';
import '../engine/feedback_engine.dart';
import '../engine/open_loop_engine.dart';
import '../engine/thread_actions.dart';

final databaseProvider = Provider<MemoryDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden at root.');
});

final isDemoModeProvider = Provider<bool>((ref) => false);

final referenceDateProvider = Provider<DateTime>((ref) => DateTime.now());

final inboxDrainerProvider = Provider<InboxDrainer>((ref) {
  return InboxDrainer(db: ref.watch(databaseProvider));
});

final openLoopEngineProvider = Provider<OpenLoopEngine>((ref) {
  return OpenLoopEngine(ref.watch(databaseProvider));
});

final threadActionsProvider = Provider<ThreadActions>((ref) {
  return ThreadActions(ref.watch(databaseProvider));
});

final feedbackEngineProvider = Provider<FeedbackEngine>((ref) {
  return FeedbackEngine(ref.watch(databaseProvider));
});

final keptSignalsProvider = StreamProvider<List<SignalRow>>((ref) {
  return ref.watch(databaseProvider).watchKeptSignals();
});

final setAsideSignalsProvider = StreamProvider<List<SignalRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.signal)
        ..where((t) => t.kept.equals(false) & t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
        ..limit(200))
      .watch();
});

final pausedUntilProvider = StreamProvider<DateTime?>((ref) {
  final db = ref.watch(databaseProvider);
  final refDate = ref.watch(referenceDateProvider);
  return (db.select(db.setting)
        ..where((t) => t.key.equals('capture_paused_until')))
      .watchSingleOrNull()
      .map((row) {
        final ms = int.tryParse(row?.value ?? '');
        if (ms == null || ms <= 0) return null;
        final dt = DateTime.fromMillisecondsSinceEpoch(ms);
        return dt.isAfter(refDate) || dt.isAfter(DateTime.now()) ? dt : null;
      });
});

final allThreadsProvider = StreamProvider<List<ThreadRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.memoryThread)
        ..orderBy([(t) => OrderingTerm.desc(t.lastAt)]))
      .watch();
});

final openLoopsProvider = StreamProvider<List<OpenLoopRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.openLoop)
        ..where((t) => t.state.equals('open'))
        ..orderBy([(t) => OrderingTerm.asc(t.id)]))
      .watch();
});

final allSeriesProvider = StreamProvider<List<SeriesRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.series)
        ..orderBy([(t) => OrderingTerm.asc(t.nextFrom)]))
      .watch();
});

final allPeopleProvider = StreamProvider<List<PersonRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.person).watch();
});

final pendingSuggestedLinksProvider = StreamProvider<List<LinkRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.signalLink)
        ..where((t) => t.state.equals('suggested'))
        ..orderBy([(t) => OrderingTerm.desc(t.score)]))
      .watch();
});

final daySummaryRowProvider = StreamProvider.family<DayRow?, String>((
  ref,
  dateKey,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.daySummary)..where((t) => t.date.equals(dateKey)))
      .watchSingleOrNull();
});
