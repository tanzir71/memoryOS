import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import '../data/database.dart';
import 'extractor.dart';
import 'linker_scoring.dart';
import 'topic_utils.dart';

class LinkOutcome {
  const LinkOutcome({
    required this.threadId,
    required this.state,
    required this.score,
    required this.reasons,
    this.suggestedThreadId,
  });

  final int? threadId;
  final String state;
  final double score;
  final List<String> reasons;
  final int? suggestedThreadId;
}

class ThreadLinker {
  ThreadLinker(this.db);

  final MemoryDatabase db;

  static const _activeWindowMs = 14 * 24 * 60 * 60 * 1000;
  static const _threadableClasses = {
    'conversation',
    'call',
    'email',
    'calendar',
    'transaction',
    'order',
  };

  Future<LinkOutcome> linkSignal({
    required SignalRow sig,
    required ExtractionResult extraction,
  }) async {
    if (!sig.kept) {
      return const LinkOutcome(
        threadId: null,
        state: 'standalone',
        score: 0,
        reasons: [],
      );
    }

    final extras = LinkerScorer.parseJsonMap(sig.extrasJson);
    final isMeetingInstance =
        sig.source == 'calendar' && extras['isInvite'] != true;

    if (isMeetingInstance) {
      final meetingThreadId = await _createThreadForSignal(
        sig: sig,
        extraction: extraction,
        kindOverride: 'meeting',
        titleOverride: sig.title.isNotEmpty ? sig.title : 'Meeting',
      );
      await LinkerScorer.backfillMeetingThread(
        db: db,
        meetingThreadId: meetingThreadId,
        calSig: sig,
        calExtras: extras,
      );
      return LinkOutcome(
        threadId: meetingThreadId,
        state: 'new_thread',
        score: 1.0,
        reasons: const ['calendar_instance'],
      );
    }

    final minLastAt = sig.occurredAt - _activeWindowMs;
    final candidates = await (db.select(db.memoryThread)
          ..where((t) => t.lastAt.isBiggerOrEqualValue(minLastAt))
          ..orderBy([(t) => OrderingTerm.desc(t.lastAt)]))
        .get();

    final meetingHit = await _findMatchingMeetingThread(sig, candidates);
    if (meetingHit != null) {
      final (meetingThread, reasons) = meetingHit;
      await _attachToThread(
        thread: meetingThread,
        sig: sig,
        extraction: extraction,
        reasons: reasons,
        score: 1.0,
      );
      return LinkOutcome(
        threadId: meetingThread.id,
        state: 'linked',
        score: 1.0,
        reasons: reasons,
      );
    }

    ThreadRow? bestThread;
    var bestScore = 0.0;
    var bestReasons = <String>[];
    var bestHasRef = false;

    for (final thread in candidates) {
      if (thread.kind == 'meeting') continue;
      if (await _isRejectedPair(thread.id, sig.id)) continue;

      final threadSignals = await _signalsForThread(thread.id);
      final eval = LinkerScorer.scoreAgainstThread(
        thread: thread,
        sig: sig,
        threadSignals: threadSignals,
        extraction: extraction,
      );
      if (eval.score > bestScore) {
        bestScore = eval.score;
        bestThread = thread;
        bestReasons = eval.reasons;
        bestHasRef = eval.hasReference;
      }
    }

    final meetsAutoLink =
        bestThread != null &&
        bestScore >= 0.8 &&
        (bestReasons.length >= 2 || bestHasRef);

    if (meetsAutoLink) {
      await _attachToThread(
        thread: bestThread,
        sig: sig,
        extraction: extraction,
        reasons: bestReasons,
        score: bestScore,
      );
      return LinkOutcome(
        threadId: bestThread.id,
        state: 'linked',
        score: bestScore,
        reasons: bestReasons,
      );
    }

    int? suggestedId;
    if (bestThread != null && bestScore >= 0.3) {
      final pendingCount = await _countPendingSuggestions();
      if (pendingCount < 3 && !await _hasLinkPair(bestThread.id, sig.id)) {
        await db.into(db.signalLink).insert(
          SignalLinkCompanion.insert(
            threadId: bestThread.id,
            signalId: sig.id,
            reasonsJson: Value(jsonEncode(bestReasons)),
            score: Value(bestScore),
            state: const Value('suggested'),
            decidedBy: const Value('rule'),
          ),
        );
        suggestedId = bestThread.id;
      }
    }

    if (!_threadableClasses.contains(sig.signalClass)) {
      return LinkOutcome(
        threadId: null,
        state: suggestedId != null ? 'suggested' : 'standalone',
        score: bestScore,
        reasons: bestReasons,
        suggestedThreadId: suggestedId,
      );
    }

    final newThreadId = await _createThreadForSignal(
      sig: sig,
      extraction: extraction,
    );
    return LinkOutcome(
      threadId: newThreadId,
      state: suggestedId != null ? 'suggested' : 'new_thread',
      score: bestScore,
      reasons: bestReasons,
      suggestedThreadId: suggestedId,
    );
  }

  Future<(ThreadRow, List<String>)?> _findMatchingMeetingThread(
    SignalRow sig,
    List<ThreadRow> candidates,
  ) async {
    for (final mt in candidates.where((t) => t.kind == 'meeting')) {
      final mtSignals = await _signalsForThread(mt.id);
      final calSig = mtSignals.where((s) => s.source == 'calendar').firstOrNull;
      if (calSig == null) continue;
      final reasons = LinkerScorer.matchMeetingSignal(
        meetingThread: mt,
        calSig: calSig,
        sig: sig,
      );
      if (reasons != null) return (mt, reasons);
    }
    return null;
  }

  Future<int> _createThreadForSignal({
    required SignalRow sig,
    required ExtractionResult extraction,
    String? kindOverride,
    String? titleOverride,
  }) async {
    final kind = kindOverride ?? _threadKindForSignal(sig);
    final title =
        titleOverride ?? await _computeInitialTitle(sig, extraction, kind);
    final threadId = await db.into(db.memoryThread).insert(
      MemoryThreadCompanion.insert(
        title: title,
        kind: Value(kind),
        personId: Value(sig.personId),
        startedAt: sig.occurredAt,
        lastAt: sig.endedAt ?? sig.occurredAt,
      ),
    );
    await db.into(db.threadSignal).insert(
      ThreadSignalCompanion.insert(threadId: threadId, signalId: sig.id),
    );
    await _indexThreadFts(threadId);
    return threadId;
  }

  Future<void> _attachToThread({
    required ThreadRow thread,
    required SignalRow sig,
    required ExtractionResult extraction,
    required List<String> reasons,
    required double score,
  }) async {
    await db.into(db.threadSignal).insertOnConflictUpdate(
      ThreadSignalCompanion.insert(threadId: thread.id, signalId: sig.id),
    );
    await db.into(db.signalLink).insert(
      SignalLinkCompanion.insert(
        threadId: thread.id,
        signalId: sig.id,
        reasonsJson: Value(jsonEncode(reasons)),
        score: Value(score),
        state: const Value('linked'),
        decidedBy: const Value('rule'),
      ),
    );

    final nextStart =
        sig.occurredAt < thread.startedAt ? sig.occurredAt : thread.startedAt;
    final sigEnd = sig.endedAt ?? sig.occurredAt;
    final nextLast = sigEnd > thread.lastAt ? sigEnd : thread.lastAt;

    String? refinedTitle;
    if (!thread.userEdited &&
        thread.kind == 'conversation' &&
        sig.signalClass == 'email') {
      final subjectLine =
          sig.body.isNotEmpty ? sig.body.split('\n').first : sig.title;
      refinedTitle = extractTopicPhrase(subjectLine);
    }

    await (db.update(db.memoryThread)..where((t) => t.id.equals(thread.id)))
        .write(
          MemoryThreadCompanion(
            startedAt: Value(nextStart),
            lastAt: Value(nextLast),
            title: refinedTitle != null
                ? Value(refinedTitle)
                : const Value.absent(),
          ),
        );
    await _indexThreadFts(thread.id);
  }

  Future<String> _computeInitialTitle(
    SignalRow sig,
    ExtractionResult extraction,
    String kind,
  ) async {
    if (kind == 'order' || kind == 'payment') {
      return extraction.fields['item'] ??
          extraction.fields['merchant'] ??
          (sig.title.isNotEmpty ? sig.title : 'Order');
    }
    if (kind == 'meeting') {
      return sig.title.isNotEmpty ? sig.title : 'Meeting';
    }
    if (sig.signalClass == 'email') {
      final subject =
          sig.body.isNotEmpty ? sig.body.split('\n').first : sig.title;
      final phrase = extractTopicPhrase(subject);
      if (phrase != null) return phrase;
    }
    if (sig.personId != null) {
      final p = await (db.select(db.person)
            ..where((t) => t.id.equals(sig.personId!)))
          .getSingleOrNull();
      if (p != null) {
        final dateStr = DateFormat('d MMM').format(
          DateTime.fromMillisecondsSinceEpoch(sig.occurredAt),
        );
        return '${p.displayName}, $dateStr';
      }
    }
    return sig.title.isNotEmpty ? sig.title : 'Thread';
  }

  String _threadKindForSignal(SignalRow sig) => switch (sig.signalClass) {
    'order' => 'order',
    'transaction' => 'payment',
    'calendar' => 'meeting',
    'conversation' || 'call' || 'email' => 'conversation',
    _ => 'other',
  };

  Future<List<SignalRow>> _signalsForThread(int threadId) async {
    final links = await (db.select(db.threadSignal)
          ..where((t) => t.threadId.equals(threadId)))
        .get();
    if (links.isEmpty) return const [];
    final ids = links.map((l) => l.signalId).toList();
    return (db.select(db.signal)..where((t) => t.id.isIn(ids))).get();
  }

  Future<bool> _isRejectedPair(int threadId, int signalId) async {
    final row = await (db.select(db.signalLink)
          ..where(
            (t) =>
                t.threadId.equals(threadId) &
                t.signalId.equals(signalId) &
                t.state.equals('rejected'),
          ))
        .getSingleOrNull();
    return row != null;
  }

  Future<bool> _hasLinkPair(int threadId, int signalId) async {
    final row = await (db.select(db.signalLink)
          ..where(
            (t) => t.threadId.equals(threadId) & t.signalId.equals(signalId),
          ))
        .getSingleOrNull();
    return row != null;
  }

  Future<int> _countPendingSuggestions() async {
    final rows = await (db.select(db.signalLink)
          ..where((t) => t.state.equals('suggested')))
        .get();
    return rows.length;
  }

  Future<void> _indexThreadFts(int threadId) async {
    final thread = await (db.select(db.memoryThread)
          ..where((t) => t.id.equals(threadId)))
        .getSingleOrNull();
    if (thread == null) return;
    final sigs = await _signalsForThread(threadId);
    final body = sigs.map((s) => '${s.title} ${s.body}').join(' ');
    String people = '';
    if (thread.personId != null) {
      final p = await (db.select(db.person)
            ..where((t) => t.id.equals(thread.personId!)))
          .getSingleOrNull();
      if (p != null) people = p.displayName;
    }
    await db.upsertSearchEntry(
      targetType: 'thread',
      targetId: threadId,
      title: thread.title,
      body: body,
      people: people,
    );
  }
}
