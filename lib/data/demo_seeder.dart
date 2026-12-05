import '../engine/feedback_engine.dart';
import '../engine/pattern_engine.dart';
import '../engine/pipeline.dart';
import '../engine/rules_loader.dart';
import 'database.dart';

final DateTime demoReferenceDate = DateTime(2026, 11, 27, 20, 0);

/// Populates an in-memory `MemoryDatabase` with the Reference Day (27 Nov 2026)
/// and Reference History using the real engines so every screen renders
/// deterministically without a physical phone (`--dart-define=DEMO=true`).
Future<void> seedDemoDatabase(MemoryDatabase db, EngineRules rules) async {
  final pipeline = SignalPipeline(db: db, rules: rules);
  final patterns = PatternEngine(db, rules);
  final feedback = FeedbackEngine(db);

  // Contacts.
  await pipeline.personMatcher.upsertContact(
    displayName: 'Nabila Rahman',
    lookupKey: 'demo-nabila',
    phones: ['+8801711000001'],
    emails: ['nabila@client.co'],
  );
  await pipeline.personMatcher.upsertContact(
    displayName: 'Imran Hossain',
    lookupKey: 'demo-imran',
    phones: ['+8801711000002'],
    emails: ['imran@studio.co'],
  );
  await pipeline.personMatcher.upsertContact(
    displayName: 'Sadia Karim',
    lookupKey: 'demo-sadia',
    phones: ['+8801711000003'],
    emails: ['sadia@studio.co'],
  );
  await pipeline.personMatcher.upsertContact(
    displayName: 'Ammu',
    lookupKey: 'demo-ammu',
    phones: ['+8801711999000'],
    emails: [],
  );

  // Reference history events (for Ahead, Pattern, Patterns).
  final historyEvents = <RawPipelineEvent>[
    for (final dt in [
      DateTime(2026, 7, 31, 10, 0),
      DateTime(2026, 8, 30, 10, 15),
      DateTime(2026, 9, 29, 19, 52),
      DateTime(2026, 10, 29, 20, 14),
    ])
      RawPipelineEvent(
        source: 'sms',
        title: 'GP',
        body: 'Recharge of Tk 499 successful. 30 GB, valid for 30 days.',
        occurredAt: dt.millisecondsSinceEpoch,
      ),
    RawPipelineEvent(
      source: 'sms',
      title: 'AmberIT',
      body: 'Internet bill Tk 1,050 due 30/11/2026.',
      occurredAt: DateTime(2026, 11, 20, 11, 0).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.daraz.android',
      title: 'Gas Cylinder',
      body: 'Order placed #GAS1024 for 12kg gas cylinder Tk 1,450',
      occurredAt: DateTime(2026, 11, 2, 14, 0).millisecondsSinceEpoch,
    ),
    for (var m = 6; m <= 11; m++)
      RawPipelineEvent(
        source: 'sms',
        title: 'bKash',
        body:
            'Send Money Tk 15,000.00 to 01799887766 successful. Balance Tk 22,500.00. TrxID AB12CD340$m',
        occurredAt: DateTime(2026, m, 5, 11, 10).millisecondsSinceEpoch,
      ),
    for (final dt in [
      DateTime(2026, 10, 16, 20, 45),
      DateTime(2026, 10, 23, 21, 0),
      DateTime(2026, 11, 6, 21, 10),
      DateTime(2026, 11, 13, 20, 55),
      DateTime(2026, 11, 20, 21, 15),
    ])
      RawPipelineEvent(
        source: 'call',
        category: 'outgoing',
        title: 'Ammu',
        body: '+8801711999000',
        occurredAt: dt.millisecondsSinceEpoch,
        endedAt: dt.add(const Duration(minutes: 18)).millisecondsSinceEpoch,
        extras: const {
          'number': '+8801711999000',
          'callType': 'outgoing',
          'durationSec': 1080,
        },
      ),
  ];

  for (final ev in historyEvents) {
    await pipeline.processEvent(ev);
  }

  // Noisy WhatsApp group for Patterns "Suggested: drop".
  for (var d = 30; d >= 1; d--) {
    await pipeline.processEvent(
      RawPipelineEvent(
        source: 'notification',
        pkg: 'com.whatsapp',
        category: 'msg',
        importance: 4,
        isConversation: true,
        title: 'Family group',
        body: 'Good morning everyone!',
        occurredAt:
            demoReferenceDate.subtract(Duration(days: d)).millisecondsSinceEpoch,
        extras: const {
          'isGroup': true,
          'conversationTitle': 'Family group',
          'dailyMessageCount': 60,
        },
      ),
    );
  }

  // Reference Day events (Friday 27 November 2026).
  final dayEvents = <RawPipelineEvent>[
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.pathao.user',
      title: 'Pathao',
      body: 'Ride completed. Total Tk 180.',
      occurredAt: DateTime(2026, 11, 27, 9, 10).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.whatsapp',
      category: 'missed_call',
      importance: 4,
      title: 'Nabila Rahman',
      body: 'Missed voice call',
      occurredAt: DateTime(2026, 11, 27, 10, 12).millisecondsSinceEpoch,
      extras: const {'callType': 'missed'},
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.whatsapp',
      category: 'msg',
      importance: 4,
      isConversation: true,
      title: 'Nabila Rahman',
      body: 'Can you send the revised quote today? Need it before Thursday.',
      occurredAt: DateTime(2026, 11, 27, 10, 14).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'call',
      category: 'outgoing',
      title: 'Nabila Rahman',
      body: '+8801711000001',
      occurredAt: DateTime(2026, 11, 27, 10, 31).millisecondsSinceEpoch,
      endedAt: DateTime(2026, 11, 27, 10, 43).millisecondsSinceEpoch,
      extras: const {
        'number': '+8801711000001',
        'callType': 'outgoing',
        'durationSec': 720,
      },
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.google.android.gm',
      category: 'email',
      importance: 3,
      title: 'Nabila Rahman',
      body:
          'Re: Website quote, scope changes\nAttaching the updated page list. The shop section is now three pages, not five.',
      occurredAt: DateTime(2026, 11, 27, 11, 5).millisecondsSinceEpoch,
      extras: const {'email': 'nabila@client.co'},
    ),
    RawPipelineEvent(
      source: 'calendar',
      category: 'event',
      title: 'Quote review',
      body: 'Thu 3 December, 3:00 to 3:30 pm',
      occurredAt: DateTime(2026, 11, 27, 11, 20).millisecondsSinceEpoch,
      extras: {
        'isInvite': true,
        'organizer': 'nabila@client.co',
        'eventStartAt': DateTime(2026, 12, 3, 15, 0).millisecondsSinceEpoch,
        'eventEndAt': DateTime(2026, 12, 3, 15, 30).millisecondsSinceEpoch,
      },
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.global.foodpanda.android',
      title: 'Foodpanda',
      body: 'Order placed from Kacchi Bhai Tk 480',
      occurredAt: DateTime(2026, 11, 27, 12, 31).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.global.foodpanda.android',
      title: 'Foodpanda',
      body: 'Order delivered from Kacchi Bhai Tk 480',
      occurredAt: DateTime(2026, 11, 27, 13, 5).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.google.android.gm',
      category: 'email',
      importance: 3,
      title: 'Sadia Karim',
      body: 'Quote template v3\nSharing the updated template file.',
      occurredAt: DateTime(2026, 11, 27, 14, 15).millisecondsSinceEpoch,
      extras: const {'email': 'sadia@studio.co'},
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.whatsapp',
      category: 'msg',
      importance: 4,
      isConversation: true,
      title: 'Sadia Karim',
      body: 'Running 5 late, start without me.',
      occurredAt: DateTime(2026, 11, 27, 14, 58).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'calendar',
      category: 'event',
      title: 'Design sync',
      body: 'Google Meet',
      occurredAt: DateTime(2026, 11, 27, 15, 0).millisecondsSinceEpoch,
      endedAt: DateTime(2026, 11, 27, 15, 30).millisecondsSinceEpoch,
      extras: const {
        'rrule': 'FREQ=WEEKLY;BYDAY=FR',
        'location': 'Google Meet',
        'attendees': [
          {'name': 'Imran Hossain', 'email': 'imran@studio.co'},
          {'name': 'Sadia Karim', 'email': 'sadia@studio.co'},
        ],
      },
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.google.android.apps.tachyon',
      category: 'call',
      flags: 2,
      importance: 4,
      title: 'Design sync',
      body: 'Google Meet call',
      occurredAt: DateTime(2026, 11, 27, 15, 2).millisecondsSinceEpoch,
      endedAt: DateTime(2026, 11, 27, 15, 41).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'voice',
      title: 'Voice note, 2 min',
      body: '',
      occurredAt: DateTime(2026, 11, 27, 15, 20).millisecondsSinceEpoch,
      extras: const {'duration': '02:00'},
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.google.android.gm',
      category: 'email',
      importance: 3,
      title: 'Imran Hossain',
      body: 'Notes from design sync\nSummary and owners below.',
      occurredAt: DateTime(2026, 11, 27, 16, 10).millisecondsSinceEpoch,
      extras: const {'email': 'imran@studio.co'},
    ),
    RawPipelineEvent(
      source: 'call',
      category: 'missed',
      title: 'Imran Hossain',
      body: '+8801711000002',
      occurredAt: DateTime(2026, 11, 27, 16, 42).millisecondsSinceEpoch,
      extras: const {
        'number': '+8801711000002',
        'callType': 'missed',
        'durationSec': 0,
      },
    ),
    RawPipelineEvent(
      source: 'notification',
      pkg: 'com.daraz.android',
      title: 'Daraz',
      body: 'Order placed #DZ99210 for USB-C charger Tk 1,250',
      occurredAt: DateTime(2026, 11, 27, 17, 28).millisecondsSinceEpoch,
    ),
    RawPipelineEvent(
      source: 'sms',
      title: 'bKash',
      body: 'Payment of Tk 1,250 to Daraz is successful. Fee Tk 0.00. TrxID XY99887766',
      occurredAt: DateTime(2026, 11, 27, 17, 30).millisecondsSinceEpoch,
    ),
  ];

  for (final ev in dayEvents) {
    await pipeline.processEvent(ev);
  }

  // 60 noise notifications set aside.
  final startOfDay = DateTime(2026, 11, 27, 8, 0);
  for (var i = 0; i < 60; i++) {
    await pipeline.processEvent(
      RawPipelineEvent(
        source: 'notification',
        pkg: i % 2 == 0 ? 'com.daraz.android' : 'com.android.systemui',
        channel: i % 2 == 0 ? 'promotions' : 'status',
        category: i % 2 == 0 ? 'promo' : 'status',
        importance: i % 2 == 0 ? 3 : 2,
        title: i % 2 == 0 ? 'Flash sale' : 'Charging',
        body: i % 2 == 0 ? '50% off! Shop now.' : '${40 + (i % 50)}% charged',
        occurredAt: startOfDay.add(Duration(minutes: i * 10)).millisecondsSinceEpoch,
      ),
    );
  }

  await pipeline.openLoops.evaluateTimeRules(demoReferenceDate);
  await pipeline.daySummary.buildForDate(demoReferenceDate);
  await patterns.rebuildAll(now: demoReferenceDate);

  // Mark the primary financial & call patterns as `show` so Today and Ahead
  // display them immediately while keeping Family group & Design sync undecided.
  final allSeries = await db.select(db.series).get();
  for (final s in allSeries) {
    if (s.kind == 'recharge' ||
        s.kind == 'internet_bill' ||
        s.kind == 'gas_cylinder' ||
        s.kind == 'rent' ||
        s.kind == 'regular_call') {
      await feedback.setDecision(
        seriesId: s.id,
        decision: 'show',
        now: demoReferenceDate,
      );
    }
  }

  await db.setSetting('onboarding_done', 'true');
  for (final key in ['calls', 'sms', 'messages', 'email', 'meetings', 'orders']) {
    await db.setSetting('source_$key', 'true');
  }
}
