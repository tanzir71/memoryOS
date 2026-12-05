import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/app_button.dart';
import '../../widgets/glyph.dart';
import '../../widgets/rail_entry.dart';
import '../../widgets/section_header.dart';
import '../../widgets/tags.dart';

class ThreadScreen extends ConsumerStatefulWidget {
  const ThreadScreen({super.key, required this.threadId});

  final int threadId;

  @override
  ConsumerState<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends ConsumerState<ThreadScreen> {
  Future<void> _rename(String current) async {
    final ctrl = TextEditingController(text: current);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename thread', style: AppType.titleMd),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated != null && updated.isNotEmpty) {
      await ref.read(threadActionsProvider).renameThread(widget.threadId, updated);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);

    return FutureBuilder<_ThreadBundle?>(
      future: _load(db),
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Thread', style: AppType.titleSm)),
            body: const Center(child: Text('Thread not found', style: AppType.bodySm)),
          );
        }

        final thread = data.thread;
        final openLoop = data.openLoops.firstOrNull;
        final planIntent = data.intents.where((i) => i.type == 'plan').firstOrNull;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Thread', style: AppType.bodyMd),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(LucideIcons.ellipsis, size: 20),
                onSelected: (value) async {
                  if (value == 'rename') {
                    await _rename(thread.title);
                  } else if (value == 'delete') {
                    await ref.read(threadActionsProvider).deleteThread(thread.id);
                    if (context.mounted) context.pop();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'delete', child: Text('Delete thread')),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screenHorizontal,
              AppSpace.s8,
              AppSpace.screenHorizontal,
              AppSpace.s40,
            ),
            children: [
              Text(thread.title, style: AppType.displayTitle),
              const SizedBox(height: AppSpace.s12),
              InkWell(
                onTap: data.person != null
                    ? () => context.push('/person/${data.person!.id}')
                    : null,
                child: Row(
                  children: [
                    if (data.person != null) ...[
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: AppColors.accentSoft,
                        child: Text(
                          initialsFor(data.person!.displayName),
                          style: AppType.labelSm.copyWith(color: AppColors.accent),
                        ),
                      ),
                      const SizedBox(width: AppSpace.s10),
                    ],
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.person?.displayName ?? thread.kind,
                          style: AppType.bodySmStrong,
                        ),
                        Text(
                          '${formatTimeMs(thread.startedAt)} to ${formatTimeMs(thread.lastAt)}',
                          style: AppType.bodySm.copyWith(color: AppColors.ink3),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (openLoop != null) ...[
                const SizedBox(height: AppSpace.s20),
                Container(
                  padding: const EdgeInsets.all(AppSpace.cardPadding),
                  decoration: BoxDecoration(
                    color: openLoop.owner == 'me'
                        ? AppColors.attentionSoft
                        : AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IntentTag(
                        kind: openLoop.owner == 'me'
                            ? IntentKind.asksYou
                            : IntentKind.youSaid,
                      ),
                      const SizedBox(height: AppSpace.s8),
                      Text(openLoop.title, style: AppType.titleMd),
                      const SizedBox(height: AppSpace.s6),
                      Text(
                        openLoop.dueAt != null
                            ? 'Due ${formatShortDate(DateTime.fromMillisecondsSinceEpoch(openLoop.dueAt!))}. Closes by itself when confirmed.'
                            : 'Open loop from this thread.',
                        style: AppType.bodySm,
                      ),
                      const SizedBox(height: AppSpace.s14),
                      Row(
                        children: [
                          AppButton(
                            label: 'Mark done',
                            onPressed: () async {
                              await ref
                                  .read(openLoopEngineProvider)
                                  .markDone(openLoop.id);
                              if (mounted) setState(() {});
                            },
                          ),
                          const SizedBox(width: AppSpace.s10),
                          AppButton(
                            label: 'Remind me',
                            variant: AppButtonVariant.quiet,
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Reminder scheduled.'),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (planIntent != null) ...[
                const SizedBox(height: AppSpace.s14),
                Container(
                  padding: const EdgeInsets.all(AppSpace.cardPadding),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      const Glyph(kind: GlyphKind.meeting),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              planIntent.content.split('\n').first,
                              style: AppType.titleSm,
                            ),
                            if (planIntent.dueAt != null)
                              Text(
                                formatLongDate(
                                  DateTime.fromMillisecondsSinceEpoch(
                                    planIntent.dueAt!,
                                  ),
                                ),
                                style: AppType.bodySm,
                              ),
                          ],
                        ),
                      ),
                      const IntentTag(kind: IntentKind.plan),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.s24),
              SectionHeader(
                title: 'How it unfolded',
                trailing: '${data.signals.length} signals',
              ),
              const SizedBox(height: AppSpace.s14),
              for (var i = 0; i < data.signals.length; i++)
                _buildSignalEntry(
                  data.signals[i],
                  data.intents
                      .where((it) => it.signalId == data.signals[i].id)
                      .firstOrNull,
                  showRail: i < data.signals.length - 1,
                ),
              if (data.reasons.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s20),
                Container(
                  padding: const EdgeInsets.all(AppSpace.cardPadding),
                  decoration: BoxDecoration(
                    color: AppColors.sunken,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Why these are together', style: AppType.titleSm),
                      const SizedBox(height: AppSpace.s12),
                      for (final r in data.reasons)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.s8),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.check, size: 15, color: AppColors.ink2),
                              const SizedBox(width: AppSpace.s8),
                              Expanded(
                                child: Text(humanizeReason(r), style: AppType.bodySmStrong),
                              ),
                            ],
                          ),
                        ),
                      if (data.signals.length > 1) ...[
                        const SizedBox(height: AppSpace.s6),
                        AppButton(
                          label: 'Something does not belong? Split it out',
                          variant: AppButtonVariant.text,
                          onPressed: () async {
                            await ref.read(threadActionsProvider).splitSignalOut(
                                  threadId: thread.id,
                                  signalId: data.signals.last.id,
                                );
                            if (mounted) setState(() {});
                          },
                        ),
                      ],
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

  Widget _buildSignalEntry(
    SignalRow sig,
    IntentRow? intent, {
    required bool showRail,
  }) {
    final isQuote = sig.signalClass == 'conversation' && sig.body.isNotEmpty;
    return RailEntry(
      glyphKind: glyphForSignalClass(sig.signalClass, source: sig.source),
      timeLabel: formatTimeMs(sig.occurredAt),
      title: isQuote ? '' : (sig.title.isNotEmpty ? sig.title : sig.source),
      subtitle: isQuote ? null : (sig.body.isNotEmpty ? sig.body : null),
      showRail: showRail,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isQuote) Text('"${sig.body}"', style: AppType.quoteMd),
          if (intent != null) ...[
            const SizedBox(height: AppSpace.s6),
            IntentTag(kind: intentKindFromString(intent.type)),
          ],
        ],
      ),
    );
  }

  Future<_ThreadBundle?> _load(MemoryDatabase db) async {
    final thread = await (db.select(db.memoryThread)
          ..where((t) => t.id.equals(widget.threadId)))
        .getSingleOrNull();
    if (thread == null) return null;

    final person = thread.personId != null
        ? await (db.select(db.person)
              ..where((t) => t.id.equals(thread.personId!)))
            .getSingleOrNull()
        : null;

    final ts = await (db.select(db.threadSignal)
          ..where((t) => t.threadId.equals(thread.id)))
        .get();
    final sigIds = ts.map((e) => e.signalId).toList();
    final signals = sigIds.isEmpty
        ? <SignalRow>[]
        : await (db.select(db.signal)
              ..where((t) => t.id.isIn(sigIds))
              ..orderBy([(t) => OrderingTerm.asc(t.occurredAt)]))
            .get();

    final intents = sigIds.isEmpty
        ? <IntentRow>[]
        : await (db.select(db.signalIntent)
              ..where((t) => t.signalId.isIn(sigIds)))
            .get();

    final openLoops = await (db.select(db.openLoop)
          ..where((t) => t.threadId.equals(thread.id) & t.state.equals('open')))
        .get();

    final links = await (db.select(db.signalLink)
          ..where((t) => t.threadId.equals(thread.id) & t.state.equals('linked')))
        .get();
    final reasons = links
        .expand((l) => decodeStringList(l.reasonsJson))
        .toSet()
        .toList();

    return _ThreadBundle(
      thread: thread,
      person: person,
      signals: signals,
      intents: intents,
      openLoops: openLoops,
      reasons: reasons,
    );
  }
}

class _ThreadBundle {
  const _ThreadBundle({
    required this.thread,
    required this.person,
    required this.signals,
    required this.intents,
    required this.openLoops,
    required this.reasons,
  });

  final ThreadRow thread;
  final PersonRow? person;
  final List<SignalRow> signals;
  final List<IntentRow> intents;
  final List<OpenLoopRow> openLoops;
  final List<String> reasons;
}
