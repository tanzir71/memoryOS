import 'dart:convert';
import 'package:drift/drift.dart';
import '../data/database.dart';
import 'extractor.dart';
import 'topic_utils.dart';

class ScoreEval {
  const ScoreEval({
    required this.score,
    required this.reasons,
    required this.hasReference,
  });

  final double score;
  final List<String> reasons;
  final bool hasReference;
}

class LinkerScorer {
  static const closeInTimeMs = 90 * 60 * 1000;
  static const orderPaymentWindowMs = 10 * 60 * 1000;
  static const meetingNearbyMs = 30 * 60 * 1000;
  static const meetingFollowupMs = 3 * 60 * 60 * 1000;

  static ScoreEval scoreAgainstThread({
    required ThreadRow thread,
    required SignalRow sig,
    required List<SignalRow> threadSignals,
    required ExtractionResult extraction,
  }) {
    if (threadSignals.isEmpty) {
      return const ScoreEval(score: 0, reasons: [], hasReference: false);
    }

    if (isOrderPaymentPair(thread, sig, threadSignals, extraction)) {
      return const ScoreEval(
        score: 1.0,
        reasons: ['same_reference', 'order_payment_match'],
        hasReference: true,
      );
    }

    final reasons = <String>[];
    var score = 0.0;
    var hasRef = false;

    if (sharesHardReference(thread, sig, threadSignals, extraction)) {
      score += 1.0;
      reasons.add('same_reference');
      hasRef = true;
    }

    final samePerson =
        sig.personId != null &&
        (thread.personId == sig.personId ||
            threadSignals.any((ts) => ts.personId == sig.personId));
    if (samePerson) {
      score += 0.5;
      reasons.add('same_person');
    }

    final sigTokens = extractTopicTokens('${sig.title} ${sig.body}');
    final threadTokens = <String>{
      ...extractTopicTokens(thread.title),
      for (final ts in threadSignals)
        ...extractTopicTokens('${ts.title} ${ts.body}'),
    };
    if (sigTokens.isNotEmpty && sigTokens.intersection(threadTokens).isNotEmpty) {
      score += 0.3;
      reasons.add('same_subject');
    }

    final within90m = (sig.occurredAt - thread.lastAt).abs() <= closeInTimeMs;
    if (within90m &&
        (samePerson || sameMerchantContext(threadSignals, sig, extraction))) {
      score += 0.3;
      reasons.add('close_in_time');
    }

    final sameChat =
        sig.pkg.isNotEmpty &&
        sig.signalClass == 'conversation' &&
        samePerson &&
        threadSignals.any(
          (ts) => ts.pkg == sig.pkg && ts.signalClass == 'conversation',
        );
    if (sameChat) {
      score += 0.3;
      reasons.add('same_conversation');
    }

    return ScoreEval(score: score, reasons: reasons, hasReference: hasRef);
  }

  static bool isOrderPaymentPair(
    ThreadRow thread,
    SignalRow sig,
    List<SignalRow> threadSignals,
    ExtractionResult extraction,
  ) {
    final isSigPayment =
        sig.signalClass == 'transaction' || extraction.kind == 'payment';
    final isSigOrder =
        sig.signalClass == 'order' ||
        (extraction.kind?.startsWith('order_') ?? false);

    if (!isSigPayment && !isSigOrder) return false;
    if (thread.kind != 'order' && thread.kind != 'payment') return false;

    final sigAmount = extraction.amountValue;
    final sigMerchant = extraction.fields['merchant'] ?? sig.title;
    if (sigAmount == null || sigMerchant.isEmpty) return false;

    for (final ts in threadSignals) {
      if ((sig.occurredAt - ts.occurredAt).abs() > orderPaymentWindowMs) {
        continue;
      }
      final tsExtras = parseJsonMap(ts.extrasJson);
      final tsAmount = double.tryParse(
        (tsExtras['amount']?.toString() ?? '').replaceAll(',', ''),
      );
      final tsMerchant =
          tsExtras['merchant']?.toString() ?? '${ts.title} ${ts.body}';
      if (tsAmount != null &&
          amountsMatchWithinOnePercent(sigAmount, tsAmount) &&
          shareMerchantToken(sigMerchant, tsMerchant)) {
        return true;
      }
    }
    return false;
  }

  static bool sameMerchantContext(
    List<SignalRow> threadSignals,
    SignalRow sig,
    ExtractionResult extraction,
  ) {
    final sigMerchant = extraction.fields['merchant'] ?? '';
    if (sigMerchant.isEmpty) return false;
    for (final ts in threadSignals) {
      final tsExtras = parseJsonMap(ts.extrasJson);
      final tsMerchant = tsExtras['merchant']?.toString() ?? ts.title;
      if (shareMerchantToken(sigMerchant, tsMerchant)) return true;
    }
    return false;
  }

  static bool sharesHardReference(
    ThreadRow thread,
    SignalRow sig,
    List<SignalRow> threadSignals,
    ExtractionResult extraction,
  ) {
    final sigRefs = <String>{
      if (extraction.fields['order_id'] != null)
        'order:${extraction.fields['order_id']!.toUpperCase()}',
      if (extraction.fields['trx_id'] != null)
        'trx:${extraction.fields['trx_id']!.toUpperCase()}',
      if (extraction.fields['tracking_no'] != null)
        'trk:${extraction.fields['tracking_no']!.toUpperCase()}',
    };

    for (final ts in threadSignals) {
      final tsExtras = parseJsonMap(ts.extrasJson);
      for (final key in ['order_id', 'trx_id', 'tracking_no']) {
        final v = tsExtras[key]?.toString().toUpperCase();
        if (v != null && v.isNotEmpty) {
          final prefix = key == 'order_id'
              ? 'order:'
              : key == 'trx_id'
                  ? 'trx:'
                  : 'trk:';
          if (sigRefs.contains('$prefix$v')) return true;
        }
      }
      if (sig.signalClass == 'order' &&
          ts.signalClass == 'order' &&
          (sig.occurredAt - ts.occurredAt).abs() <= 2 * 60 * 60 * 1000) {
        final m1 = extraction.fields['merchant'] ?? sig.title;
        final m2 = tsExtras['merchant']?.toString() ?? ts.title;
        if (shareMerchantToken(m1, m2)) return true;
      }
    }

    if (sig.signalClass == 'email' &&
        (isReplySubject(sig.body) || isReplySubject(sig.title))) {
      final cleaned = stripReplyPrefix(
        sig.body.isNotEmpty ? sig.body.split('\n').first : sig.title,
      ).toLowerCase();
      final threadTitleTokens = extractTopicTokens(thread.title);
      final cleanedTokens = extractTopicTokens(cleaned);
      if (threadTitleTokens.isNotEmpty &&
          cleanedTokens.intersection(threadTitleTokens).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  static List<String>? matchMeetingSignal({
    required ThreadRow meetingThread,
    required SignalRow calSig,
    required SignalRow sig,
  }) {
    final start = calSig.occurredAt;
    final end = calSig.endedAt ?? (start + 30 * 60 * 1000);
    final calExtras = parseJsonMap(calSig.extrasJson);
    final guestIds = (calExtras['guestPersonIds'] as List<dynamic>? ?? const [])
        .map((e) => (e as num).toInt())
        .toSet();
    final guestNames = (calExtras['guestNames'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().toLowerCase())
        .toSet();

    final isGuest = (sig.personId != null && guestIds.contains(sig.personId)) ||
        guestNames.any((g) => g.isNotEmpty && sig.title.toLowerCase().contains(g));

    if (sig.signalClass == 'call' &&
        sig.source == 'notification' &&
        isMeetingCallApp(sig.pkg)) {
      final sigEnd = sig.endedAt ?? sig.occurredAt;
      if (sig.occurredAt <= end + 15 * 60 * 1000 &&
          sigEnd >= start - 15 * 60 * 1000) {
        return const ['same_reference', 'meeting_call_overlap'];
      }
    }

    if (sig.source == 'voice' &&
        sig.occurredAt >= start - 5 * 60 * 1000 &&
        sig.occurredAt <= end + 5 * 60 * 1000) {
      return const ['meeting_voice_note', 'close_in_time'];
    }

    if (sig.signalClass == 'conversation' &&
        isGuest &&
        sig.occurredAt >= start - meetingNearbyMs &&
        sig.occurredAt <= end + meetingNearbyMs) {
      return const ['meeting_guest', 'close_in_time'];
    }

    if (sig.signalClass == 'email' &&
        isGuest &&
        sig.occurredAt >= start &&
        sig.occurredAt <= end + meetingFollowupMs) {
      final mtTokens = extractTopicTokens(meetingThread.title);
      final sigTokens = extractTopicTokens('${sig.title} ${sig.body}');
      if (mtTokens.intersection(sigTokens).isNotEmpty) {
        return const ['meeting_guest', 'same_subject'];
      }
    }
    return null;
  }

  static bool isMeetingCallApp(String pkg) {
    final lower = pkg.toLowerCase();
    return lower.contains('tachyon') ||
        lower.contains('meetings') ||
        lower.contains('zoom') ||
        lower.contains('teams');
  }

  static Future<void> backfillMeetingThread({
    required MemoryDatabase db,
    required int meetingThreadId,
    required SignalRow calSig,
    required Map<String, dynamic> calExtras,
  }) async {
    final start = calSig.occurredAt;
    final end = calSig.endedAt ?? (start + 30 * 60 * 1000);
    final guestIds = (calExtras['guestPersonIds'] as List<dynamic>? ?? const [])
        .map((e) => (e as num).toInt())
        .toSet();
    final guestNames = (calExtras['guestNames'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().toLowerCase())
        .toSet();

    final nearby = await (db.select(db.signal)
          ..where(
            (t) =>
                t.kept.equals(true) &
                t.occurredAt.isBiggerOrEqualValue(start - meetingNearbyMs) &
                t.occurredAt.isSmallerOrEqualValue(end + meetingNearbyMs),
          ))
        .get();

    for (final s in nearby) {
      if (s.id == calSig.id) continue;
      final isGuest = (s.personId != null && guestIds.contains(s.personId)) ||
          guestNames.any(
            (g) => g.isNotEmpty && s.title.toLowerCase().contains(g),
          );
      final isNearbyGuestChat = s.signalClass == 'conversation' && isGuest;
      final isVoiceDuring =
          s.source == 'voice' && s.occurredAt >= start && s.occurredAt <= end;
      if (!isNearbyGuestChat && !isVoiceDuring) continue;

      final existingThreads = await (db.select(db.threadSignal)
            ..where((t) => t.signalId.equals(s.id)))
          .get();
      for (final ts in existingThreads) {
        if (ts.threadId == meetingThreadId) continue;
        final siblings = await (db.select(db.threadSignal)
              ..where((t) => t.threadId.equals(ts.threadId)))
            .get();
        await (db.delete(db.threadSignal)
              ..where(
                (t) => t.threadId.equals(ts.threadId) & t.signalId.equals(s.id),
              ))
            .go();
        if (siblings.length <= 1) {
          await (db.delete(db.memoryThread)
                ..where((t) => t.id.equals(ts.threadId)))
              .go();
        }
      }
      await db.into(db.threadSignal).insertOnConflictUpdate(
        ThreadSignalCompanion.insert(threadId: meetingThreadId, signalId: s.id),
      );
      await db.into(db.signalLink).insert(
        SignalLinkCompanion.insert(
          threadId: meetingThreadId,
          signalId: s.id,
          reasonsJson: Value(
            jsonEncode(
              isVoiceDuring
                  ? ['meeting_voice_note']
                  : ['meeting_guest', 'close_in_time'],
            ),
          ),
          score: const Value(1.0),
          state: const Value('linked'),
          decidedBy: const Value('rule'),
        ),
      );
    }
  }

  static Map<String, dynamic> parseJsonMap(String raw) {
    try {
      final d = jsonDecode(raw);
      return d is Map<String, dynamic> ? d : const {};
    } catch (_) {
      return const {};
    }
  }
}
