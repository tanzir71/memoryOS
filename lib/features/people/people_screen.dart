import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';

class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(allPeopleProvider).asData?.value ?? const [];
    final threads = ref.watch(allThreadsProvider).asData?.value ?? const [];
    final openLoops = ref.watch(openLoopsProvider).asData?.value ?? const [];

    final lastContactByPerson = <int, int>{};
    final openCountByPerson = <int, int>{};
    for (final t in threads) {
      if (t.personId == null) continue;
      final prev = lastContactByPerson[t.personId!] ?? 0;
      if (t.lastAt > prev) lastContactByPerson[t.personId!] = t.lastAt;
      final loops = openLoops.where((l) => l.threadId == t.id).length;
      openCountByPerson[t.personId!] =
          (openCountByPerson[t.personId!] ?? 0) + loops;
    }

    final sorted = [...people]
      ..sort(
        (a, b) => (lastContactByPerson[b.id] ?? 0)
            .compareTo(lastContactByPerson[a.id] ?? 0),
      );

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screenHorizontal,
          AppSpace.s16,
          AppSpace.screenHorizontal,
          AppSpace.s40,
        ),
        children: [
          Row(
            children: [
              const Text('People', style: AppType.displayTitle),
              const Spacer(),
              IconButton(
                onPressed: () => context.push('/search'),
                icon: const Icon(LucideIcons.search, size: 20),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          if (sorted.isEmpty)
            Text(
              'People you call, message or email will show up here.',
              style: AppType.bodySm,
            )
          else
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: List.generate(sorted.length, (index) {
                  final p = sorted[index];
                  final lastMs = lastContactByPerson[p.id];
                  final openCount = openCountByPerson[p.id] ?? 0;
                  return Column(
                    children: [
                      InkWell(
                        onTap: () => context.push('/person/${p.id}'),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.cardPadding),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: AppColors.accentSoft,
                                child: Text(
                                  initialsFor(p.displayName),
                                  style: AppType.labelMd.copyWith(
                                    color: AppColors.accent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpace.s12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.displayName, style: AppType.titleSm),
                                    const SizedBox(height: AppSpace.s2),
                                    Text(
                                      lastMs != null
                                          ? 'Last contact ${formatTimeMs(lastMs)}'
                                          : 'Contact',
                                      style: AppType.bodySm,
                                    ),
                                  ],
                                ),
                              ),
                              if (openCount > 0)
                                Text(
                                  '$openCount open',
                                  style: AppType.labelSm.copyWith(
                                    color: AppColors.attention,
                                  ),
                                ),
                              const SizedBox(width: AppSpace.s6),
                              const Icon(
                                LucideIcons.chevronRight,
                                size: 16,
                                color: AppColors.ink3,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (index < sorted.length - 1) const Divider(height: 1),
                    ],
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}
