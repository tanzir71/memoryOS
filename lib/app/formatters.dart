import 'dart:convert';
import 'package:intl/intl.dart';
import '../widgets/glyph.dart';
import '../widgets/tags.dart';

String formatTime(DateTime dt) => DateFormat('h:mm a').format(dt).toLowerCase();

String formatTimeMs(int epochMs) =>
    formatTime(DateTime.fromMillisecondsSinceEpoch(epochMs));

String formatLongDate(DateTime dt) => DateFormat('EEE d MMMM').format(dt);

String formatFullDayHeader(DateTime dt) => DateFormat('EEEE, d MMMM').format(dt);

String formatShortDate(DateTime dt) => DateFormat('EEE d MMM').format(dt);

String formatRelativeDay(DateTime target, DateTime ref) {
  final tDay = DateTime(target.year, target.month, target.day);
  final rDay = DateTime(ref.year, ref.month, ref.day);
  final diff = tDay.difference(rDay).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  if (diff > 1 && diff <= 6) return DateFormat('EEE d MMM').format(target);
  return DateFormat('EEE d MMM').format(target);
}

String formatMoney(num amount) {
  final fmt = NumberFormat('#,##0', 'en_US').format(amount.round());
  return 'Tk $fmt';
}

String initialsFor(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

GlyphKind glyphForSignalClass(String cls, {String source = ''}) {
  if (source == 'voice') return GlyphKind.voice;
  if (source == 'note') return GlyphKind.note;
  return switch (cls) {
    'call' => GlyphKind.call,
    'email' => GlyphKind.email,
    'calendar' => GlyphKind.meeting,
    'order' => GlyphKind.order,
    'transaction' => GlyphKind.payment,
    'travel' => GlyphKind.trip,
    _ => GlyphKind.message,
  };
}

GlyphKind glyphForThreadKind(String kind) => switch (kind) {
  'meeting' => GlyphKind.meeting,
  'order' => GlyphKind.order,
  'payment' => GlyphKind.payment,
  'conversation' => GlyphKind.message,
  _ => GlyphKind.note,
};

GlyphKind glyphForSeriesFamily(String family, String kind) {
  if (family == 'order') return GlyphKind.order;
  if (family == 'call') return GlyphKind.person;
  if (family == 'calendar') return GlyphKind.meeting;
  if (family == 'email') return GlyphKind.email;
  if (family == 'chat') return GlyphKind.message;
  if (family == 'place') return GlyphKind.place;
  return GlyphKind.payment;
}

IntentKind intentKindFromString(String raw) => switch (raw) {
  'asks_you' => IntentKind.asksYou,
  'you_said' => IntentKind.youSaid,
  'plan' => IntentKind.plan,
  'confirms' => IntentKind.confirms,
  _ => IntentKind.fyi,
};

CertaintyKind certaintyKindFromString(String raw) => switch (raw) {
  'stated' => CertaintyKind.stated,
  'learned' => CertaintyKind.learned,
  _ => CertaintyKind.guess,
};

Map<String, dynamic> decodeJsonMap(String raw) {
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : const {};
  } catch (_) {
    return const {};
  }
}

List<String> decodeStringList(String raw) {
  try {
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded.map((e) => e.toString()).toList() : const [];
  } catch (_) {
    return const [];
  }
}

String humanizeReason(String code) => switch (code) {
  'same_person' => 'Same person',
  'same_subject' => 'Same subject',
  'close_in_time' => 'Close together',
  'same_reference' => 'Same reference',
  'same_conversation' => 'Same conversation',
  'order_payment_match' => 'Matching amount and merchant within 10 minutes',
  'meeting_call_overlap' => 'Call overlapped the calendar event',
  'meeting_guest' => 'From a guest on the invite',
  'meeting_voice_note' => 'Recorded during the meeting',
  _ => code.replaceAll('_', ' '),
};
