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
import '../../widgets/tags.dart';

class ThreadsScreen extends ConsumerStatefulWidget {
  const ThreadsScreen({super.key});

  @override
  ConsumerState<ThreadsScreen> createState() => _ThreadsScreenState();
}

class _ThreadsScreenState extends ConsumerState<ThreadsScreen> {
  static const _tabs = ['All', 'People', 'Orders', 'Meetings', 'Money'];
  int _selectedTab = 0;

  bool _matchesTab(ThreadRow t) {
    return switch (_selectedTab) {
      1 => t.personId != null || t.kind == 'conversation',
      2 => t.kind == 'order',
      3 => t.kind == 'meeting',
      4 => t.kind == 'payment',
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final threads = ref.watch(allThreadsProvider).asData?.value ?? const [];
    final openLoops = ref.watch(openLoopsProvider).asData?.value ?? const [];
    final people = ref.watch(allPeopleProvider).asData?.value ?? const [];
    final refDate = ref.watch(referenceDateProvider);
    final peopleById = {for (final p in people) p.id: p};

    final filtered = threads.where(_matchesTab).toList();
    final needsYouIds = openLoops
        .where((l) => l.owner == 'me' && l.state == 'open')
        .map((l) => l.threadId)
        .toSet();
    final waitingIds = openLoops
        .where((l) => l.owner == 'them' && l.state == 'open')
        .map((l) => l.threadId)
        .toSet();

    final needsYou = filtered.where((t) => needsYouIds.contains(t.id)).toList();
    final waiting = filtered
        .where((t) => !needsYouIds.contains(t.id) && waitingIds.contains(t.id))
        .toList();
    final done = filtered
        .where((t) => !needsYouIds.contains(t.id) && !waitingIds.contains(t.id))
        .toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screenHorizontal,
            AppSpace.s16,
            AppSpace.screenHorizontal,
            AppSpace.s32,
          ),
          children: [
            Row(
              children: [
                const Text('Threads', style: AppType.displayTitle),
                const Spacer(),
                IconButton(
                  icon: const Icon(
                    LucideIcons.search,
                    size: 20,
                    color: AppColors.ink,
                  ),
                  tooltip: 'Search',
                  onPressed: () => context.push('/search'),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s12),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _tabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s20),
                itemBuilder: (context, index) {
                  final active = index == _selectedTab;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedTab = index),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _tabs[index],
                          style: AppType.labelMd.copyWith(
                            color: active ? AppColors.accent : AppColors.ink2,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s6),
                        Container(
                          height: 2,
                          width: 28,
                          color: active ? AppColors.accent : Colors.transparent,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            const SizedBox(height: AppSpace.s20),
            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpace.s20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.line),
                ),
                child: Text(
                  'No threads in this view yet.',
                  style: AppType.bodyMd.copyWith(color: AppColors.ink2),
                ),
              ),
            if (needsYou.isNotEmpty) ...[
              SectionHeader(title: 'Needs you', trailing: '${needsYou.length}'),
              const SizedBox(height: AppSpace.s10),
              _ThreadGroupCard(
                threads: needsYou,
                peopleById: peopleById,
                openLoops: openLoops,
                refDate: refDate,
                intentKind: IntentKind.asksYou,
              ),
              const SizedBox(height: AppSpace.s24),
            ],
            if (waiting.isNotEmpty) ...[
              SectionHeader(
                title: 'Waiting on others',
                trailing: '${waiting.length}',
              ),
              const SizedBox(height: AppSpace.s10),
              _ThreadGroupCard(
                threads: waiting,
                peopleById: peopleById,
                openLoops: openLoops,
                refDate: refDate,
                intentKind: IntentKind.youSaid,
              ),
              const SizedBox(height: AppSpace.s24),
            ],
            if (done.isNotEmpty) ...[
              SectionHeader(
                title: 'Done this week',
                trailing: '${done.length}',
              ),
              const SizedBox(height: AppSpace.s10),
              _ThreadGroupCard(
                threads: done,
                peopleById: peopleById,
                openLoops: openLoops,
                refDate: refDate,
                intentKind: IntentKind.confirms,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ThreadGroupCard extends StatelessWidget {
  const _ThreadGroupCard({
    required this.threads,
    required this.peopleById,
    required this.openLoops,
    required this.refDate,
    required this.intentKind,
  });

  final List<ThreadRow> threads;
  final Map<int, PersonRow> peopleById;
  final List<OpenLoopRow> openLoops;
  final DateTime refDate;
  final IntentKind intentKind;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: List.generate(threads.length, (index) {
          final t = threads[index];
          final person = t.personId != null ? peopleById[t.personId] : null;
          final loop = openLoops
              .where((l) => l.threadId == t.id && l.state == 'open')
              .firstOrNull;
          final lastDt = DateTime.fromMillisecondsSinceEpoch(t.lastAt);
          final when = formatRelativeDay(lastDt, refDate) == 'Today'
              ? formatTime(lastDt)
              : formatRelativeDay(lastDt, refDate);
          final subtitle = loop?.title ??
              (person != null ? '${person.displayName} · $when' : when);

          return Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.card),
                onTap: () {
                  if (t.kind == 'meeting') {
                    context.push('/meeting/${t.id}');
                  } else {
                    context.push('/thread/${t.id}');
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.cardPadding),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Glyph(kind: glyphForThreadKind(t.kind)),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    t.title,
                                    style: AppType.titleSm,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: AppSpace.s8),
                                Text(
                                  when,
                                  style: AppType.labelSm.copyWith(
                                    color: AppColors.ink3,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpace.s4),
                            Text(
                              subtitle,
                              style: AppType.bodySm.copyWith(
                                color: AppColors.ink2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpace.s6),
                            IntentTag(kind: intentKind),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < threads.length - 1) const Divider(height: 1),
            ],
          );
        }),
      ),
    );
  }
}
