import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/app_button.dart';
import '../../widgets/glyph.dart';
import '../../widgets/section_header.dart';
import '../../widgets/tags.dart';
import 'pattern_panels.dart';

class PatternScreen extends ConsumerStatefulWidget {
  const PatternScreen({super.key, required this.seriesId});

  final int seriesId;

  @override
  ConsumerState<PatternScreen> createState() => _PatternScreenState();
}

class _PatternScreenState extends ConsumerState<PatternScreen> {
  bool _reminded = false;

  Future<void> _showFixCycleDialog(SeriesRow series) async {
    final cycle = decodeJsonMap(series.cycleJson);
    final currentDays = (cycle['interval_days'] as num?)?.round() ?? 30;
    final ctrl = TextEditingController(text: '$currentDays');
    final days = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set cycle length', style: AppType.titleMd),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Days between events',
            hintText: 'e.g. 30',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(int.tryParse(ctrl.text)),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (days != null && days > 0) {
      await ref.read(feedbackEngineProvider).setUserCycle(
            seriesId: series.id,
            intervalDays: days,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cycle set to every $days days.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final refDate = ref.watch(referenceDateProvider);

    return StreamBuilder<SeriesRow?>(
      stream: (db.select(db.series)
            ..where((t) => t.id.equals(widget.seriesId)))
          .watchSingleOrNull(),
      builder: (context, seriesSnap) {
        final series = seriesSnap.data;
        if (series == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Pattern not found.')),
          );
        }

        final cycle = decodeJsonMap(series.cycleJson);
        final basis = (cycle['basis'] as String?) ?? 'Observed from your phone';
        final intervalDays = (cycle['interval_days'] as num?)?.round();
        final marginDays = (cycle['margin_days'] as num?)?.round() ?? 0;
        final usualAmount = (cycle['usual_amount'] as num?)?.toDouble();
        final eventCount = (cycle['count'] as num?)?.toInt();

        final nextDate = series.nextFrom != null
            ? DateTime.fromMillisecondsSinceEpoch(series.nextFrom!)
            : null;
        final nextLabel = nextDate != null
            ? '${formatRelativeDay(nextDate, refDate)}, ${formatLongDate(nextDate)}'
            : 'No upcoming date';

        final detailsParts = <String>[];
        if (marginDays > 0) detailsParts.add('Plus or minus $marginDays days');
        if (usualAmount != null && usualAmount > 0) {
          detailsParts.add('Usually ${formatMoney(usualAmount)}');
        }
        if (intervalDays != null) detailsParts.add('Every $intervalDays days');

        return Scaffold(
          appBar: AppBar(title: const Text('Pattern', style: AppType.titleMd)),
          body: StreamBuilder<List<SignalRow>>(
            stream: _watchSeriesSignals(db, series.id),
            builder: (context, sigSnap) {
              final signals = sigSnap.data ?? const [];

              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screenHorizontal,
                  AppSpace.s12,
                  AppSpace.screenHorizontal,
                  AppSpace.s40,
                ),
                children: [
                  Text(series.title, style: AppType.displayTitle),
                  const SizedBox(height: AppSpace.s6),
                  Text(
                    basis,
                    style: AppType.bodySm.copyWith(color: AppColors.ink2),
                  ),
                  const SizedBox(height: AppSpace.s20),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.s20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.sheet),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Next',
                              style: AppType.labelSm.copyWith(
                                color: AppColors.ink3,
                              ),
                            ),
                            const Spacer(),
                            CertaintyTag(
                              kind: certaintyKindFromString(series.certainty),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.s8),
                        Text(nextLabel, style: AppType.titleLg),
                        if (detailsParts.isNotEmpty) ...[
                          const SizedBox(height: AppSpace.s6),
                          Text(
                            detailsParts.join(' · '),
                            style: AppType.bodySm.copyWith(
                              color: AppColors.ink2,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpace.s16),
                        Wrap(
                          spacing: AppSpace.s10,
                          runSpacing: AppSpace.s10,
                          children: [
                            AppButton(
                              label: _reminded
                                  ? 'Reminder set'
                                  : 'Remind me a day before',
                              variant: AppButtonVariant.primary,
                              onPressed: () async {
                                setState(() => _reminded = true);
                                await ref
                                    .read(feedbackEngineProvider)
                                    .recordImplicitSignal(
                                      seriesId: series.id,
                                      action: 'reminder_acted',
                                    );
                              },
                            ),
                            AppButton(
                              label: 'Not a pattern',
                              variant: AppButtonVariant.quiet,
                              onPressed: () async {
                                await ref
                                    .read(feedbackEngineProvider)
                                    .setDecision(
                                      seriesId: series.id,
                                      decision: 'drop',
                                    );
                                if (context.mounted) context.pop();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.s24),
                  SectionHeader(
                    title: 'What it is based on',
                    trailing: '${signals.length} events',
                  ),
                  const SizedBox(height: AppSpace.s12),
                  CycleDotStrip(
                    signals: signals,
                    nextDate: nextDate,
                    intervalDays: intervalDays,
                  ),
                  const SizedBox(height: AppSpace.s12),
                  if (signals.isNotEmpty)
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Column(
                        children: List.generate(signals.length, (index) {
                          final s = signals[index];
                          final dt = DateTime.fromMillisecondsSinceEpoch(
                            s.occurredAt,
                          );
                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(
                                  AppSpace.cardPadding,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Glyph(
                                      kind: glyphForSignalClass(
                                        s.signalClass,
                                        source: s.source,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpace.s12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${formatShortDate(dt)} · ${formatTime(dt)}',
                                            style: AppType.labelSm.copyWith(
                                              color: AppColors.ink3,
                                            ),
                                          ),
                                          const SizedBox(height: AppSpace.s4),
                                          Text(
                                            s.body.isNotEmpty
                                                ? s.body
                                                : s.title,
                                            style: AppType.bodySm,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (index < signals.length - 1)
                                const Divider(height: 1),
                            ],
                          );
                        }),
                      ),
                    ),
                  const SizedBox(height: AppSpace.s24),
                  CertaintyExplainPanel(
                    certainty: series.certainty,
                    eventCount: eventCount ?? signals.length,
                    intervalDays: intervalDays,
                    marginDays: marginDays,
                    userFixed: cycle['user_fixed'] == true,
                    onFixCycle: () => _showFixCycleDialog(series),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Stream<List<SignalRow>> _watchSeriesSignals(MemoryDatabase db, int seriesId) {
    final query = db.select(db.signal).join([
      innerJoin(
        db.seriesSignal,
        db.seriesSignal.signalId.equalsExp(db.signal.id),
      ),
    ])
      ..where(db.seriesSignal.seriesId.equals(seriesId))
      ..orderBy([OrderingTerm.asc(db.signal.occurredAt)]);
    return query.watch().map(
          (rows) => rows.map((r) => r.readTable(db.signal)).toList(),
        );
  }
}
