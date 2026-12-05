import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/glyph.dart';
import '../../widgets/section_header.dart';

class PersonScreen extends ConsumerStatefulWidget {
  const PersonScreen({super.key, required this.personId});

  final int personId;

  @override
  ConsumerState<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends ConsumerState<PersonScreen> {
  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);

    return FutureBuilder<_PersonBundle?>(
      future: _load(db),
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Person', style: AppType.bodyMd)),
            body: const Center(child: Text('Person not found', style: AppType.bodySm)),
          );
        }

        final myLoops = data.openLoops.where((l) => l.owner == 'me').toList();
        final theirLoops = data.openLoops.where((l) => l.owner == 'them').toList();

        return Scaffold(
          appBar: AppBar(title: const Text('Person', style: AppType.bodyMd)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screenHorizontal,
              AppSpace.s12,
              AppSpace.screenHorizontal,
              AppSpace.s40,
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.accentSoft,
                  child: Text(
                    initialsFor(data.person.displayName),
                    style: AppType.titleLg.copyWith(color: AppColors.accent),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s14),
              Text(data.person.displayName, style: AppType.displayTitle),
              const SizedBox(height: AppSpace.s6),
              Text(
                data.signals.isNotEmpty
                    ? 'You last spoke at ${formatTimeMs(data.signals.first.occurredAt)}.'
                    : 'No recent activity.',
                style: AppType.bodySm,
              ),
              const SizedBox(height: AppSpace.s12),
              Wrap(
                spacing: AppSpace.s8,
                runSpacing: AppSpace.s8,
                children: [
                  for (final chip in data.channelLabels)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s12,
                        vertical: AppSpace.s6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Text(chip, style: AppType.labelSm),
                    ),
                ],
              ),
              if (myLoops.isNotEmpty || theirLoops.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s24),
                const SectionHeader(title: 'Between you'),
                const SizedBox(height: AppSpace.s10),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (myLoops.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                          child: Text(
                            'You owe them',
                            style: AppType.labelSm.copyWith(
                              color: AppColors.attention,
                            ),
                          ),
                        ),
                        for (final loop in myLoops)
                          ListTile(
                            leading: const Glyph(kind: GlyphKind.message),
                            title: Text(loop.title, style: AppType.titleSm),
                            trailing: IconButton(
                              icon: const Icon(LucideIcons.check, size: 18),
                              onPressed: () async {
                                await ref
                                    .read(openLoopEngineProvider)
                                    .markDone(loop.id);
                                if (mounted) setState(() {});
                              },
                            ),
                          ),
                      ],
                      if (theirLoops.isNotEmpty) ...[
                        if (myLoops.isNotEmpty) const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                          child: Text('They owe you', style: AppType.labelSm),
                        ),
                        for (final loop in theirLoops)
                          ListTile(
                            leading: const Glyph(kind: GlyphKind.email),
                            title: Text(loop.title, style: AppType.titleSm),
                            trailing: TextButton(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Open chat app to nudge.'),
                                  ),
                                );
                              },
                              child: Text(
                                'Nudge',
                                style: AppType.labelMd.copyWith(
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.s24),
              SectionHeader(
                title: 'Threads',
                trailing: '${data.threads.length}',
              ),
              const SizedBox(height: AppSpace.s8),
              for (final t in data.threads)
                Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t.title, style: AppType.titleSm),
                      subtitle: Text(
                        formatShortDate(
                          DateTime.fromMillisecondsSinceEpoch(t.lastAt),
                        ),
                        style: AppType.bodySm,
                      ),
                      trailing: const Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: AppColors.ink3,
                      ),
                      onTap: () => context.push('/thread/${t.id}'),
                    ),
                    const Divider(height: 1),
                  ],
                ),
              const SizedBox(height: AppSpace.s24),
              const SectionHeader(title: 'This month'),
              const SizedBox(height: AppSpace.s12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _StatCol('${data.callsCount}', 'calls'),
                  _StatCol('${data.messagesCount}', 'messages'),
                  _StatCol('${data.emailsCount}', 'emails'),
                  _StatCol('${data.meetingsCount}', 'meetings'),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<_PersonBundle?> _load(MemoryDatabase db) async {
    final person = await (db.select(db.person)
          ..where((t) => t.id.equals(widget.personId)))
        .getSingleOrNull();
    if (person == null) return null;

    final handles = await (db.select(db.personHandle)
          ..where((t) => t.personId.equals(person.id)))
        .get();
    final labels = <String>{};
    for (final h in handles) {
      if (h.type == 'phone') labels.add('Phone');
      if (h.type == 'email') labels.add('Email');
      if (h.type == 'chat_name') labels.add('WhatsApp');
    }

    final threads = await (db.select(db.memoryThread)
          ..where((t) => t.personId.equals(person.id))
          ..orderBy([(t) => OrderingTerm.desc(t.lastAt)]))
        .get();

    final threadIds = threads.map((t) => t.id).toList();
    final openLoops = threadIds.isEmpty
        ? <OpenLoopRow>[]
        : await (db.select(db.openLoop)
              ..where(
                (t) => t.threadId.isIn(threadIds) & t.state.equals('open'),
              ))
            .get();

    final signals = await (db.select(db.signal)
          ..where((t) => t.personId.equals(person.id) & t.kept.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
        .get();

    return _PersonBundle(
      person: person,
      channelLabels: labels.isEmpty ? ['Contact'] : labels.toList(),
      threads: threads,
      openLoops: openLoops,
      signals: signals,
      callsCount: signals.where((s) => s.signalClass == 'call').length,
      messagesCount: signals.where((s) => s.signalClass == 'conversation').length,
      emailsCount: signals.where((s) => s.signalClass == 'email').length,
      meetingsCount: signals.where((s) => s.signalClass == 'calendar').length,
    );
  }
}

class _StatCol extends StatelessWidget {
  const _StatCol(this.count, this.label);

  final String count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(count, style: AppType.titleLg),
        const SizedBox(height: AppSpace.s2),
        Text(label, style: AppType.bodySm),
      ],
    );
  }
}

class _PersonBundle {
  const _PersonBundle({
    required this.person,
    required this.channelLabels,
    required this.threads,
    required this.openLoops,
    required this.signals,
    required this.callsCount,
    required this.messagesCount,
    required this.emailsCount,
    required this.meetingsCount,
  });

  final PersonRow person;
  final List<String> channelLabels;
  final List<ThreadRow> threads;
  final List<OpenLoopRow> openLoops;
  final List<SignalRow> signals;
  final int callsCount;
  final int messagesCount;
  final int emailsCount;
  final int meetingsCount;
}
