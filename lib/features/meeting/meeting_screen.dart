import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/app_button.dart';
import '../../widgets/rail_entry.dart';
import '../../widgets/tags.dart';

class MeetingScreen extends ConsumerWidget {
  const MeetingScreen({super.key, required this.threadId});

  final int threadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);

    return FutureBuilder<_MeetingBundle?>(
      future: _load(db),
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Meeting', style: AppType.bodyMd)),
            body: const Center(child: Text('Meeting not found', style: AppType.bodySm)),
          );
        }

        final cal = data.calendarSignal;
        final call = data.callSignal;
        final plannedText = cal != null
            ? '${formatTimeMs(cal.occurredAt)} to ${formatTimeMs(cal.endedAt ?? cal.occurredAt + 30 * 60000)}'
            : 'Planned time unavailable';
        final happenedText = call != null && call.endedAt != null
            ? '${formatTimeMs(call.occurredAt)} to ${formatTimeMs(call.endedAt!)} · ${((call.endedAt! - call.occurredAt) / 60000).round()} min'
            : 'Joined time not recorded';
        final location = cal != null
            ? (decodeJsonMap(cal.extrasJson)['location']?.toString() ?? 'Calendar')
            : 'Meeting';
        final guests = cal != null
            ? ((decodeJsonMap(cal.extrasJson)['guestNames'] as List<dynamic>?) ??
                    const [])
                .map((e) => e.toString())
                .toList()
            : const <String>[];

        return Scaffold(
          appBar: AppBar(title: const Text('Meeting', style: AppType.bodyMd)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screenHorizontal,
              AppSpace.s8,
              AppSpace.screenHorizontal,
              AppSpace.s40,
            ),
            children: [
              Text(data.thread.title, style: AppType.displayTitle),
              const SizedBox(height: AppSpace.s6),
              Text(location, style: AppType.bodySm),
              const SizedBox(height: AppSpace.s16),
              Container(
                padding: const EdgeInsets.all(AppSpace.cardPadding),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InfoRow('Planned', plannedText),
                    const SizedBox(height: AppSpace.s8),
                    _InfoRow('Happened', happenedText),
                    if (guests.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpace.s12),
                        child: Divider(height: 1),
                      ),
                      Row(
                        children: [
                          for (final g in guests.take(3))
                            Padding(
                              padding: const EdgeInsets.only(right: AppSpace.s4),
                              child: CircleAvatar(
                                radius: 13,
                                backgroundColor: AppColors.accentSoft,
                                child: Text(
                                  initialsFor(g),
                                  style: AppType.labelNav.copyWith(
                                    color: AppColors.accent,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: AppSpace.s6),
                          Expanded(
                            child: Text(
                              '${guests.join(', ')}, you',
                              style: AppType.bodySm,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.s10),
              Text(
                'Joined and left times come from the call notification.',
                style: AppType.bodySm.copyWith(color: AppColors.ink3),
              ),
              if (data.before.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s24),
                Text('Before', style: AppType.labelSm),
                const SizedBox(height: AppSpace.s10),
                for (var i = 0; i < data.before.length; i++)
                  _meetingEntry(data.before[i], i < data.before.length - 1),
              ],
              if (data.during.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s20),
                Text('During', style: AppType.labelSm),
                const SizedBox(height: AppSpace.s10),
                for (var i = 0; i < data.during.length; i++)
                  _meetingEntry(data.during[i], i < data.during.length - 1),
              ],
              if (data.after.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s20),
                Text('After', style: AppType.labelSm),
                const SizedBox(height: AppSpace.s10),
                for (var i = 0; i < data.after.length; i++)
                  _meetingEntry(data.after[i], i < data.after.length - 1),
              ],
              if (data.openLoop != null) ...[
                const SizedBox(height: AppSpace.s20),
                Container(
                  padding: const EdgeInsets.all(AppSpace.cardPadding),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const IntentTag(kind: IntentKind.youSaid),
                      const SizedBox(height: AppSpace.s8),
                      Text(data.openLoop!.title, style: AppType.titleMd),
                      const SizedBox(height: AppSpace.s12),
                      AppButton(
                        label: 'Mark done',
                        onPressed: () => ref
                            .read(openLoopEngineProvider)
                            .markDone(data.openLoop!.id),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _meetingEntry(SignalRow sig, bool showRail) {
    final isChat = sig.signalClass == 'conversation' && sig.body.isNotEmpty;
    return RailEntry(
      glyphKind: glyphForSignalClass(sig.signalClass, source: sig.source),
      timeLabel: formatTimeMs(sig.occurredAt),
      title: isChat ? '' : sig.title,
      subtitle: isChat ? sig.title : (sig.body.isNotEmpty ? sig.body : null),
      showRail: showRail,
      body: isChat ? Text('"${sig.body}"', style: AppType.quoteMd) : null,
    );
  }

  Future<_MeetingBundle?> _load(MemoryDatabase db) async {
    final thread = await (db.select(db.memoryThread)
          ..where((t) => t.id.equals(threadId)))
        .getSingleOrNull();
    if (thread == null) return null;

    final links = await (db.select(db.threadSignal)
          ..where((t) => t.threadId.equals(thread.id)))
        .get();
    final ids = links.map((l) => l.signalId).toList();
    final signals = ids.isEmpty
        ? <SignalRow>[]
        : await (db.select(db.signal)
              ..where((t) => t.id.isIn(ids))
              ..orderBy([(t) => OrderingTerm.asc(t.occurredAt)]))
            .get();

    final cal = signals.where((s) => s.source == 'calendar').firstOrNull;
    final call = signals
        .where((s) => s.signalClass == 'call' && s.source == 'notification')
        .firstOrNull;
    final start = cal?.occurredAt ?? thread.startedAt;
    final end = call?.endedAt ?? cal?.endedAt ?? (start + 30 * 60000);

    final before = <SignalRow>[];
    final during = <SignalRow>[];
    final after = <SignalRow>[];
    for (final s in signals) {
      if (s.id == cal?.id || s.id == call?.id) continue;
      if (s.occurredAt < start) {
        before.add(s);
      } else if (s.occurredAt <= end) {
        during.add(s);
      } else {
        after.add(s);
      }
    }

    final loop = await (db.select(db.openLoop)
          ..where((t) => t.threadId.equals(thread.id) & t.state.equals('open')))
        .getSingleOrNull();

    return _MeetingBundle(
      thread: thread,
      calendarSignal: cal,
      callSignal: call,
      before: before,
      during: during,
      after: after,
      openLoop: loop,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 84,
          child: Text(label, style: AppType.bodySm.copyWith(color: AppColors.ink3)),
        ),
        Expanded(child: Text(value, style: AppType.bodySmStrong)),
      ],
    );
  }
}

class _MeetingBundle {
  const _MeetingBundle({
    required this.thread,
    required this.calendarSignal,
    required this.callSignal,
    required this.before,
    required this.during,
    required this.after,
    required this.openLoop,
  });

  final ThreadRow thread;
  final SignalRow? calendarSignal;
  final SignalRow? callSignal;
  final List<SignalRow> before;
  final List<SignalRow> during;
  final List<SignalRow> after;
  final OpenLoopRow? openLoop;
}
