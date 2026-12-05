import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/decision_control.dart';
import '../../widgets/glyph.dart';
import '../../widgets/section_header.dart';
import '../../widgets/tags.dart';

class PatternsScreen extends ConsumerStatefulWidget {
  const PatternsScreen({super.key});

  @override
  ConsumerState<PatternsScreen> createState() => _PatternsScreenState();
}

class _PatternsScreenState extends ConsumerState<PatternsScreen> {
  static const _tabs = ['All', 'Money', 'Messages', 'Email', 'Calendar', 'Calls'];
  int _selectedTab = 0;

  bool _matchesTab(SeriesRow s) => switch (_selectedTab) {
        1 => s.family == 'sms' || s.family == 'order',
        2 => s.family == 'chat',
        3 => s.family == 'email',
        4 => s.family == 'calendar',
        5 => s.family == 'call',
        _ => true,
      };

  Future<void> _setDecision(SeriesRow s, DecisionChoice choice) async {
    final value = switch (choice) {
      DecisionChoice.show => 'show',
      DecisionChoice.quiet => 'quiet',
      DecisionChoice.drop => 'drop',
    };
    await ref
        .read(feedbackEngineProvider)
        .setDecision(seriesId: s.id, decision: value);
  }

  @override
  Widget build(BuildContext context) {
    final allSeries = ref.watch(allSeriesProvider).asData?.value ?? const [];
    final filtered = allSeries.where(_matchesTab).toList();

    final newProposals = filtered
        .where((s) => s.decision == 'undecided' && s.tracking)
        .take(4)
        .toList();
    final showing = filtered.where((s) => s.decision == 'show').toList();
    final quiet = filtered.where((s) => s.decision == 'quiet').toList();
    final dropped = filtered.where((s) => s.decision == 'drop').toList();

    return Scaffold(
      appBar: AppBar(title: const Text('All patterns', style: AppType.titleMd)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screenHorizontal,
          AppSpace.s12,
          AppSpace.screenHorizontal,
          AppSpace.s40,
        ),
        children: [
          Text(
            'Choose what shows on Today and Ahead, what stays quiet, and what to ignore.',
            style: AppType.bodySm.copyWith(color: AppColors.ink2),
          ),
          const SizedBox(height: AppSpace.s14),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _tabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s16),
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
                        width: 24,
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
          if (newProposals.isNotEmpty) ...[
            SectionHeader(title: 'New', trailing: '${newProposals.length}'),
            const SizedBox(height: AppSpace.s10),
            for (final s in newProposals) ...[
              _NewPatternCard(
                series: s,
                onDecide: (choice) => _setDecision(s, choice),
                onTap: () => context.push('/pattern/${s.id}'),
              ),
              const SizedBox(height: AppSpace.s12),
            ],
            const SizedBox(height: AppSpace.s12),
          ],
          if (showing.isNotEmpty) ...[
            SectionHeader(title: 'Showing', trailing: '${showing.length}'),
            const SizedBox(height: AppSpace.s10),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: List.generate(showing.length, (index) {
                  final s = showing[index];
                  final cycle = decodeJsonMap(s.cycleJson);
                  final basis = (cycle['basis'] as String?) ?? '';
                  return Column(
                    children: [
                      InkWell(
                        onTap: () => context.push('/pattern/${s.id}'),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.cardPadding),
                          child: Row(
                            children: [
                              Glyph(
                                kind: glyphForSeriesFamily(s.family, s.kind),
                              ),
                              const SizedBox(width: AppSpace.s12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.title, style: AppType.titleSm),
                                    if (basis.isNotEmpty) ...[
                                      const SizedBox(height: AppSpace.s2),
                                      Text(
                                        basis,
                                        style: AppType.bodySm.copyWith(
                                          color: AppColors.ink2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpace.s8),
                              CertaintyTag(
                                kind: certaintyKindFromString(s.certainty),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (index < showing.length - 1) const Divider(height: 1),
                    ],
                  );
                }),
              ),
            ),
            const SizedBox(height: AppSpace.s20),
          ],
          _SummaryBucketRow(
            title: 'Tracking quietly',
            subtitle: quiet.isEmpty
                ? 'None right now'
                : quiet.map((s) => s.title).take(3).join(', '),
            count: quiet.length,
          ),
          const SizedBox(height: AppSpace.s10),
          _SummaryBucketRow(
            title: 'Dropped',
            subtitle: dropped.isEmpty
                ? 'None dropped yet'
                : dropped.map((s) => s.title).take(3).join(', '),
            count: dropped.length,
          ),
          const SizedBox(height: AppSpace.s20),
          Text(
            'Every three months MemoryOS checks if you still want your shown patterns.',
            style: AppType.bodySm.copyWith(color: AppColors.ink3),
          ),
        ],
      ),
    );
  }
}

class _NewPatternCard extends StatelessWidget {
  const _NewPatternCard({
    required this.series,
    required this.onDecide,
    required this.onTap,
  });

  final SeriesRow series;
  final ValueChanged<DecisionChoice> onDecide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cycle = decodeJsonMap(series.cycleJson);
    final basis = (cycle['basis'] as String?) ?? 'Observed in your history';
    final suggestDrop =
        cycle['suggested_drop'] == true || cycle['mode'] == 'noisy_group';

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.cardPadding),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Glyph(kind: glyphForSeriesFamily(series.family, series.kind)),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(series.title, style: AppType.titleSm),
                      const SizedBox(height: AppSpace.s4),
                      Text(
                        basis,
                        style: AppType.bodySm.copyWith(color: AppColors.ink2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                if (suggestDrop)
                  Text(
                    'Suggested: drop',
                    style: AppType.labelSm.copyWith(color: AppColors.attention),
                  )
                else
                  CertaintyTag(
                    kind: certaintyKindFromString(series.certainty),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.s12),
            DecisionControl(
              selected: null,
              onChanged: onDecide,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBucketRow extends StatelessWidget {
  const _SummaryBucketRow({
    required this.title,
    required this.subtitle,
    required this.count,
  });

  final String title;
  final String subtitle;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppType.titleSm),
                const SizedBox(height: AppSpace.s2),
                Text(
                  subtitle,
                  style: AppType.bodySm.copyWith(color: AppColors.ink2),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Text('$count', style: AppType.bodySmStrong.copyWith(color: AppColors.ink3)),
        ],
      ),
    );
  }
}
