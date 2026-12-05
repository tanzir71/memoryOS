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

class AheadScreen extends ConsumerWidget {
  const AheadScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allSeries = ref.watch(allSeriesProvider).asData?.value ?? const [];
    final refDate = ref.watch(referenceDateProvider);
    final shown = allSeries.where((s) => s.decision == 'show').toList();

    final weekCutoff = refDate.add(const Duration(days: 7)).millisecondsSinceEpoch;

    final rhythms = shown
        .where(
          (s) =>
              s.family == 'call' ||
              s.family == 'chat' ||
              s.family == 'calendar' ||
              s.nextFrom == null,
        )
        .toList();
    final dated = shown.where((s) => !rhythms.contains(s)).toList()
      ..sort((a, b) => (a.nextFrom ?? 0).compareTo(b.nextFrom ?? 0));

    final thisWeek = dated.where((s) => (s.nextFrom ?? 0) <= weekCutoff).toList();
    final later = dated.where((s) => (s.nextFrom ?? 0) > weekCutoff).toList();

    final undecidedCount = allSeries
        .where((s) => s.decision == 'undecided' && s.tracking)
        .length;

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
            const Text('Ahead', style: AppType.displayTitle),
            const SizedBox(height: AppSpace.s4),
            Text(
              'What MemoryOS expects next, and how sure it is.',
              style: AppType.bodySm.copyWith(color: AppColors.ink2),
            ),
            const SizedBox(height: AppSpace.s24),
            if (shown.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpace.s20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.line),
                ),
                child: Text(
                  'Nothing scheduled yet. MemoryOS learns bills, recharges and regular calls as they repeat.',
                  style: AppType.bodyMd.copyWith(color: AppColors.ink2),
                ),
              ),
            if (thisWeek.isNotEmpty) ...[
              SectionHeader(title: 'This week', trailing: '${thisWeek.length}'),
              const SizedBox(height: AppSpace.s10),
              _SeriesGroupCard(items: thisWeek, refDate: refDate),
              const SizedBox(height: AppSpace.s24),
            ],
            if (later.isNotEmpty) ...[
              SectionHeader(title: 'Later', trailing: '${later.length}'),
              const SizedBox(height: AppSpace.s10),
              _SeriesGroupCard(items: later, refDate: refDate),
              const SizedBox(height: AppSpace.s24),
            ],
            if (rhythms.isNotEmpty) ...[
              SectionHeader(title: 'Rhythms', trailing: '${rhythms.length}'),
              const SizedBox(height: AppSpace.s10),
              _SeriesGroupCard(items: rhythms, refDate: refDate),
              const SizedBox(height: AppSpace.s24),
            ],
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: () => context.push('/patterns'),
              child: Container(
                padding: const EdgeInsets.all(AppSpace.cardPadding),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    const Glyph(kind: GlyphKind.note),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('All patterns', style: AppType.titleSm),
                          const SizedBox(height: AppSpace.s2),
                          Text(
                            undecidedCount > 0
                                ? '${allSeries.length} found · $undecidedCount new to review'
                                : '${allSeries.length} found across your history',
                            style: AppType.bodySm.copyWith(color: AppColors.ink2),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: AppColors.ink3,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeriesGroupCard extends StatelessWidget {
  const _SeriesGroupCard({required this.items, required this.refDate});

  final List<SeriesRow> items;
  final DateTime refDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final s = items[index];
          final cycle = decodeJsonMap(s.cycleJson);
          final basis = (cycle['basis'] as String?) ??
              'Based on your recent history';
          final dateLabel = s.nextFrom != null
              ? formatRelativeDay(
                  DateTime.fromMillisecondsSinceEpoch(s.nextFrom!),
                  refDate,
                )
              : 'Regular';

          return Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.card),
                onTap: () => context.push('/pattern/${s.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.cardPadding),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Glyph(kind: glyphForSeriesFamily(s.family, s.kind)),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.title, style: AppType.titleSm),
                            const SizedBox(height: AppSpace.s4),
                            Text(
                              basis,
                              style: AppType.bodySm.copyWith(
                                color: AppColors.ink2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpace.s6),
                            Row(
                              children: [
                                Text(
                                  dateLabel,
                                  style: AppType.bodySmStrong.copyWith(
                                    color: s.state == 'late'
                                        ? AppColors.attention
                                        : AppColors.ink,
                                  ),
                                ),
                                const SizedBox(width: AppSpace.s12),
                                CertaintyTag(
                                  kind: certaintyKindFromString(s.certainty),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < items.length - 1) const Divider(height: 1),
            ],
          );
        }),
      ),
    );
  }
}
