import 'dart:convert';
import '../data/database.dart';
import 'cycle_math.dart';

class SeriesKey {
  const SeriesKey({
    required this.family,
    required this.kind,
    required this.counterpartKey,
    required this.title,
  });

  final String family;
  final String kind;
  final String counterpartKey;
  final String title;

  String get compositeKey => '$family::$kind::$counterpartKey';
}

class SeriesBucket {
  SeriesBucket(this.key);

  final SeriesKey key;
  final List<SignalRow> signals = [];
}

class SeriesClassifier {
  static Future<SeriesKey?> classify(MemoryDatabase db, SignalRow sig) async {
    final extras = parseJsonMap(sig.extrasJson);
    final extractKind = extras['extractKind']?.toString() ?? '';

    if (sig.signalClass == 'transaction' || sig.source == 'sms') {
      if (extractKind == 'recharge' || extractKind == 'pack_expiry') {
        final op = sig.title.isNotEmpty ? sig.title : 'Mobile';
        return SeriesKey(
          family: 'sms',
          kind: extractKind,
          counterpartKey: op.toLowerCase(),
          title: 'Mobile recharge',
        );
      }
      if (extractKind == 'internet_bill' ||
          extractKind == 'utility_bill' ||
          extractKind == 'card_bill') {
        final provider = sig.title.isNotEmpty ? sig.title : 'Bill';
        final label = extractKind == 'internet_bill'
            ? 'Internet bill'
            : extractKind == 'card_bill'
                ? 'Card bill'
                : '$provider bill';
        return SeriesKey(
          family: 'sms',
          kind: extractKind,
          counterpartKey: provider.toLowerCase(),
          title: label,
        );
      }
      if (extractKind == 'send_money' || extractKind == 'money_received') {
        final cp = extras['counterparty']?.toString() ?? sig.title;
        if (cp.isEmpty) return null;
        return SeriesKey(
          family: 'sms',
          kind: extractKind == 'send_money' ? 'rent' : 'money_received',
          counterpartKey: cp.toLowerCase(),
          title: extractKind == 'send_money' ? 'Transfer to $cp' : 'From $cp',
        );
      }
    }

    if (sig.signalClass == 'order') {
      final combined = '${sig.title} ${sig.body}'.toLowerCase();
      if (combined.contains('gas cylinder') || combined.contains('lpg')) {
        return const SeriesKey(
          family: 'order',
          kind: 'gas_cylinder',
          counterpartKey: 'gas_cylinder',
          title: 'Gas cylinder',
        );
      }
      if (combined.contains('grocer') ||
          combined.contains('chaldal') ||
          combined.contains('shwapno')) {
        return SeriesKey(
          family: 'order',
          kind: 'grocery_reorder',
          counterpartKey:
              (extras['merchant']?.toString() ?? sig.title).toLowerCase(),
          title: 'Grocery order',
        );
      }
      final merchant = extras['merchant']?.toString() ?? sig.title;
      final item = extras['item']?.toString() ?? '';
      if (merchant.isNotEmpty && item.isNotEmpty) {
        return SeriesKey(
          family: 'order',
          kind: 'reorder',
          counterpartKey: '${merchant.toLowerCase()}::${item.toLowerCase()}',
          title: item,
        );
      }
    }

    if (sig.signalClass == 'call') {
      final callType =
          (extras['callType']?.toString() ?? sig.kind).toLowerCase();
      if (callType == 'missed' || callType == 'missed_call') return null;
      String name = sig.title;
      final cpKey = sig.personId != null
          ? 'person:${sig.personId}'
          : sig.title.toLowerCase();
      if (sig.personId != null) {
        final p = await (db.select(db.person)
              ..where((t) => t.id.equals(sig.personId!)))
            .getSingleOrNull();
        if (p != null) name = p.displayName;
      }
      if (name.isEmpty) return null;
      return SeriesKey(
        family: 'call',
        kind: 'regular_call',
        counterpartKey: cpKey,
        title: 'Call with $name',
      );
    }

    if (sig.source == 'calendar' &&
        (extras['rrule']?.toString().isNotEmpty ?? false)) {
      return SeriesKey(
        family: 'calendar',
        kind: 'recurring_meeting',
        counterpartKey: sig.title.toLowerCase(),
        title: sig.title,
      );
    }

    if (sig.signalClass == 'email') {
      final subject = sig.body.split('\n').first;
      final lower = subject.toLowerCase();
      final isNewsletter = lower.contains('newsletter') ||
          lower.contains('digest') ||
          lower.contains('unsubscribe');
      final isPeriodic = isNewsletter ||
          lower.contains('invoice') ||
          lower.contains('renewal') ||
          lower.contains('statement') ||
          lower.contains('weekly report');
      if (!isPeriodic) return null;
      final stripped = subject
          .toLowerCase()
          .replaceAll(RegExp(r'\b\d+[/-]\d+[/-]\d+\b|\b\d+\b'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      return SeriesKey(
        family: 'email',
        kind: isNewsletter ? 'newsletter' : 'periodic_email',
        counterpartKey: '${sig.title.toLowerCase()}::$stripped',
        title: subject.trim(),
      );
    }

    if (sig.signalClass == 'conversation' && extras['isGroup'] == true) {
      final groupName = extras['conversationTitle']?.toString() ?? sig.title;
      if (groupName.isEmpty) return null;
      return SeriesKey(
        family: 'chat',
        kind: 'group_chat',
        counterpartKey: '${sig.pkg}::${groupName.toLowerCase()}',
        title: groupName,
      );
    }

    return null;
  }

  static List<SignalRow> filterByAmountBand(List<SignalRow> sigs) {
    final parsed = <(SignalRow, double?)>[];
    final amounts = <double>[];
    for (final s in sigs) {
      final raw = parseJsonMap(s.extrasJson)['amount']?.toString();
      final amt =
          raw == null ? null : double.tryParse(raw.replaceAll(',', ''));
      parsed.add((s, amt));
      if (amt != null && amt > 0) amounts.add(amt);
    }
    if (amounts.length < 3) return sigs;
    final med = CycleMath.median(amounts);
    final kept = parsed
        .where((e) => e.$2 == null || ((e.$2! - med).abs() / med) <= 0.25)
        .map((e) => e.$1)
        .toList();
    return kept.isEmpty ? sigs : kept;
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
