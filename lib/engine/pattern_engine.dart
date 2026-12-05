import 'dart:convert';
import 'package:drift/drift.dart';
import '../data/database.dart';
import 'cycle_math.dart';
import 'rules_loader.dart';
import 'series_classifier.dart';

class PatternEngine {
  PatternEngine(this.db, this.rules);

  final MemoryDatabase db;
  final EngineRules rules;

  Future<void> rebuildAll({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final signals = await (db.select(db.signal)
          ..where((t) => t.deletedAt.isNull() & t.kept.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.occurredAt)]))
        .get();

    final buckets = <String, SeriesBucket>{};
    for (final sig in signals) {
      final key = await SeriesClassifier.classify(db, sig);
      if (key == null) continue;
      buckets
          .putIfAbsent(key.compositeKey, () => SeriesBucket(key))
          .signals
          .add(sig);
    }

    for (final bucket in buckets.values) {
      await _upsertBucket(bucket, current);
    }
    await evaluateStates(current);
  }

  Future<void> updateForSignal(SignalRow sig, {DateTime? now}) async {
    if (!sig.kept || sig.deletedAt != null) return;
    final key = await SeriesClassifier.classify(db, sig);
    if (key == null) return;

    final existing = await (db.select(db.series)
          ..where(
            (t) =>
                t.family.equals(key.family) &
                t.kind.equals(key.kind) &
                t.counterpartKey.equals(key.counterpartKey),
          ))
        .getSingleOrNull();

    final allBucketSignals = <SignalRow>[sig];
    if (existing != null) {
      final links = await (db.select(db.seriesSignal)
            ..where((t) => t.seriesId.equals(existing.id)))
          .get();
      final ids =
          links.map((l) => l.signalId).where((id) => id != sig.id).toList();
      if (ids.isNotEmpty) {
        allBucketSignals.addAll(
          await (db.select(db.signal)..where((t) => t.id.isIn(ids))).get(),
        );
      }
      allBucketSignals.sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    }

    final bucket = SeriesBucket(key)..signals.addAll(allBucketSignals);
    await _upsertBucket(bucket, now ?? DateTime.now());
  }

  Future<void> evaluateStates(DateTime now) async {
    final nowMs = now.millisecondsSinceEpoch;
    final all = await (db.select(db.series)
          ..where((t) => t.tracking.equals(true)))
        .get();

    for (final s in all) {
      final cycle = SeriesClassifier.parseJsonMap(s.cycleJson);
      final intervalDays = (cycle['interval_days'] as num?)?.toInt() ?? 30;
      final nextState = CycleMath.evaluateState(
        nowMs: nowMs,
        nextFrom: s.nextFrom,
        nextTo: s.nextTo,
        intervalDays: intervalDays,
      );
      if (nextState != s.state) {
        await (db.update(db.series)..where((t) => t.id.equals(s.id))).write(
          SeriesCompanion(state: Value(nextState)),
        );
      }
      if (nextState == 'late' &&
          (s.decision == 'show' || s.decision == 'quiet')) {
        await _ensureLateOpenLoop(s);
      }
    }
  }

  Future<void> _upsertBucket(SeriesBucket bucket, DateTime now) async {
    final key = bucket.key;
    final sigs = bucket.signals;
    if (sigs.isEmpty) return;

    final suppressed =
        await _isSuppressed(key.family, key.kind, key.counterpartKey);
    final existing = await (db.select(db.series)
          ..where(
            (t) =>
                t.family.equals(key.family) &
                t.kind.equals(key.kind) &
                t.counterpartKey.equals(key.counterpartKey),
          ))
        .getSingleOrNull();

    final existingCycle = existing != null
        ? SeriesClassifier.parseJsonMap(existing.cycleJson)
        : const <String, dynamic>{};
    if (existing != null && existingCycle['user_fixed'] == true) {
      final intervalDays =
          (existingCycle['interval_days'] as num?)?.toInt() ?? 30;
      final lastMs = sigs.last.occurredAt;
      final nextMs = lastMs + intervalDays * 24 * 60 * 60 * 1000;
      await (db.update(db.series)..where((t) => t.id.equals(existing.id)))
          .write(
            SeriesCompanion(
              lastEventAt: Value(lastMs),
              nextFrom: Value(nextMs),
              nextTo: Value(nextMs),
              state: const Value('expected'),
            ),
          );
      await _linkSignals(existing.id, sigs);
      return;
    }

    if (key.family == 'chat' && key.kind == 'group_chat') {
      final groupResult = await _evaluateChatGroup(sigs);
      if (groupResult == null) return;
      final decision =
          existing?.decision ?? (suppressed ? 'drop' : 'undecided');
      final tracking = existing?.tracking ?? !suppressed;
      final seriesId = await _saveSeries(
        existing: existing,
        key: key,
        title: key.title,
        cycleJson: jsonEncode(groupResult),
        certainty: 'learned',
        decision: decision,
        tracking: tracking,
        lastEventAt: sigs.last.occurredAt,
        nextFrom: null,
        nextTo: null,
        state: 'expected',
      );
      await _linkSignals(seriesId, sigs);
      return;
    }

    final filteredSigs = SeriesClassifier.filterByAmountBand(sigs);
    final latestExtras =
        SeriesClassifier.parseJsonMap(filteredSigs.last.extrasJson);
    final computed = CycleMath.compute(
      kind: key.kind,
      timestampsMs: filteredSigs.map((s) => s.occurredAt).toList(),
      priors: rules.priors,
      dueDateRaw: latestExtras['due_date']?.toString(),
      validUntilRaw: latestExtras['valid_until']?.toString(),
      validDays: int.tryParse(latestExtras['valid_days']?.toString() ?? ''),
      rrule: latestExtras['rrule']?.toString(),
      now: now,
    );
    if (computed == null) return;

    final cycleData = Map<String, dynamic>.from(computed.cycleData);
    cycleData['basis'] = computed.basisLabel;

    final amounts = filteredSigs
        .map(
          (s) => double.tryParse(
            (SeriesClassifier.parseJsonMap(s.extrasJson)['amount']
                        ?.toString() ??
                    '')
                .replaceAll(',', ''),
          ),
        )
        .whereType<double>()
        .toList();
    if (amounts.isNotEmpty) {
      cycleData['usual_amount'] = CycleMath.median(amounts);
    }

    if (key.family == 'calendar') {
      final overrun = await _computeMeetingOverrun(filteredSigs);
      if (overrun != null) cycleData.addAll(overrun);
    }

    final isNewsletter = key.family == 'email' && key.kind == 'newsletter';
    final initialDecision = suppressed
        ? 'drop'
        : isNewsletter
            ? 'quiet'
            : 'undecided';
    final decision = existing?.decision ?? initialDecision;
    final tracking = existing?.tracking ?? !suppressed;

    final intervalDays = (cycleData['interval_days'] as num?)?.toInt() ?? 30;
    final state = CycleMath.evaluateState(
      nowMs: now.millisecondsSinceEpoch,
      nextFrom: computed.nextFrom,
      nextTo: computed.nextTo,
      intervalDays: intervalDays,
    );

    final seriesId = await _saveSeries(
      existing: existing,
      key: key,
      title: key.title,
      cycleJson: jsonEncode(cycleData),
      certainty: computed.certainty,
      decision: decision,
      tracking: tracking,
      lastEventAt: filteredSigs.last.occurredAt,
      nextFrom: computed.nextFrom,
      nextTo: computed.nextTo,
      state: state,
    );
    await _linkSignals(seriesId, filteredSigs);
  }

  Future<int> _saveSeries({
    required SeriesRow? existing,
    required SeriesKey key,
    required String title,
    required String cycleJson,
    required String certainty,
    required String decision,
    required bool tracking,
    required int lastEventAt,
    required int? nextFrom,
    required int? nextTo,
    required String state,
  }) async {
    if (existing != null) {
      await (db.update(db.series)..where((t) => t.id.equals(existing.id)))
          .write(
            SeriesCompanion(
              title: Value(title),
              cycleJson: Value(cycleJson),
              certainty: Value(certainty),
              lastEventAt: Value(lastEventAt),
              nextFrom: Value(nextFrom),
              nextTo: Value(nextTo),
              state: Value(state),
            ),
          );
      return existing.id;
    }
    return db.into(db.series).insert(
      SeriesCompanion.insert(
        family: key.family,
        kind: key.kind,
        counterpartKey: key.counterpartKey,
        title: title,
        cycleJson: Value(cycleJson),
        certainty: Value(certainty),
        decision: Value(decision),
        tracking: Value(tracking),
        lastEventAt: lastEventAt,
        nextFrom: Value(nextFrom),
        nextTo: Value(nextTo),
        state: Value(state),
      ),
    );
  }

  Future<void> _linkSignals(int seriesId, List<SignalRow> sigs) async {
    for (final s in sigs) {
      await db.into(db.seriesSignal).insertOnConflictUpdate(
        SeriesSignalCompanion.insert(seriesId: seriesId, signalId: s.id),
      );
    }
  }

  Future<Map<String, dynamic>?> _evaluateChatGroup(List<SignalRow> sigs) async {
    final ids = sigs.map((s) => s.id).toList();
    final asks = await (db.select(db.signalIntent)
          ..where((t) => t.signalId.isIn(ids) & t.type.equals('asks_you')))
        .get();
    var totalMessages = 0;
    var spanDays = 1;
    for (final s in sigs) {
      final ex = SeriesClassifier.parseJsonMap(s.extrasJson);
      totalMessages += (ex['dailyMessageCount'] as num?)?.toInt() ?? 1;
    }
    if (sigs.length >= 2) {
      spanDays =
          ((sigs.last.occurredAt - sigs.first.occurredAt) / (24 * 60 * 60 * 1000))
              .round()
              .clamp(1, 365);
    }
    final avgPerDay = totalMessages / spanDays;
    if (spanDays >= 25 && avgPerDay >= 20 && asks.isEmpty) {
      return {
        'mode': 'noisy_group',
        'suggested_drop': true,
        'messages_per_day': avgPerDay.round(),
        'days_observed': spanDays,
        'asks_count': 0,
        'basis':
            '${avgPerDay.round()} messages/day for $spanDays days, no asks.',
      };
    }
    return null;
  }

  Future<Map<String, dynamic>?> _computeMeetingOverrun(
    List<SignalRow> calSigs,
  ) async {
    final overruns = <int>[];
    for (final cal in calSigs) {
      if (cal.endedAt == null) continue;
      final ts = await (db.select(db.threadSignal)
            ..where((t) => t.signalId.equals(cal.id)))
          .getSingleOrNull();
      if (ts == null) continue;
      final siblings = await (db.select(db.threadSignal)
            ..where((t) => t.threadId.equals(ts.threadId)))
          .get();
      final sibSigs = await (db.select(db.signal)
            ..where((t) => t.id.isIn(siblings.map((e) => e.signalId))))
          .get();
      for (final other in sibSigs) {
        if (other.signalClass == 'call' && other.endedAt != null) {
          final diffMin = ((other.endedAt! - cal.endedAt!) / 60000).round();
          if (diffMin > 0) overruns.add(diffMin);
        }
      }
    }
    if (overruns.isEmpty) return null;
    final avgOver = overruns.reduce((a, b) => a + b) ~/ overruns.length;
    return {'usually_runs_long_min': avgOver};
  }

  Future<bool> _isSuppressed(String family, String kind, String cpKey) async {
    final rules = await (db.select(db.suppressRule)
          ..where((t) => t.family.equals(family) & t.kind.equals(kind)))
        .get();
    return rules.any(
      (r) => r.counterpartKey == null || r.counterpartKey == cpKey,
    );
  }

  Future<void> _ensureLateOpenLoop(SeriesRow s) async {
    final title = '${s.title}: usually done by now';
    final existing = await (db.select(db.openLoop)
          ..where((t) => t.title.equals(title) & t.state.equals('open')))
        .get();
    if (existing.isNotEmpty) return;

    final latestLink = await (db.select(db.seriesSignal)
          ..where((t) => t.seriesId.equals(s.id)))
        .get();
    int? threadId;
    if (latestLink.isNotEmpty) {
      final ts = await (db.select(db.threadSignal)
            ..where((t) => t.signalId.equals(latestLink.last.signalId)))
          .getSingleOrNull();
      threadId = ts?.threadId;
    }
    threadId ??= await db.into(db.memoryThread).insert(
      MemoryThreadCompanion.insert(
        title: s.title,
        kind: const Value('payment'),
        startedAt: s.lastEventAt,
        lastAt: s.lastEventAt,
      ),
    );
    await db.into(db.openLoop).insert(
      OpenLoopCompanion.insert(
        threadId: threadId,
        owner: 'me',
        title: title,
        dueAt: Value(s.nextTo),
      ),
    );
  }
}
