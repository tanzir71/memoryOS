import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/formatters.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/glyph.dart';
import '../../widgets/tags.dart';

class NeedsYouCard extends StatelessWidget {
  const NeedsYouCard({
    super.key,
    required this.myLoops,
    required this.waitingLoop,
    required this.onMarkDone,
    required this.onOpenThread,
  });

  final List<OpenLoopRow> myLoops;
  final OpenLoopRow? waitingLoop;
  final ValueChanged<int> onMarkDone;
  final ValueChanged<int> onOpenThread;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < myLoops.length; i++) ...[
            InkWell(
              onTap: () => onOpenThread(myLoops[i].threadId),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.cardPadding),
                child: Row(
                  children: [
                    Glyph(
                      kind: myLoops[i].title.toLowerCase().contains('call')
                          ? GlyphKind.call
                          : GlyphKind.message,
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(myLoops[i].title, style: AppType.titleSm),
                          const SizedBox(height: AppSpace.s2),
                          Text(
                            myLoops[i].dueAt != null
                                ? 'Due ${formatShortDate(DateTime.fromMillisecondsSinceEpoch(myLoops[i].dueAt!))}'
                                : 'Open ask',
                            style: AppType.bodySm,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    InkWell(
                      key: Key('done_loop_${myLoops[i].id}'),
                      onTap: () => onMarkDone(myLoops[i].id),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.lineStrong),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          LucideIcons.check,
                          size: 16,
                          color: AppColors.ink2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (i < myLoops.length - 1) const Divider(height: 1),
          ],
          if (waitingLoop != null)
            InkWell(
              onTap: () => onOpenThread(waitingLoop!.threadId),
              child: Container(
                width: double.infinity,
                color: AppColors.sunken,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.cardPadding,
                  vertical: AppSpace.s12,
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.package, size: 16, color: AppColors.ink2),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(
                        waitingLoop!.title,
                        style: AppType.bodySm.copyWith(color: AppColors.ink2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
    );
  }
}

class ComingUpRow extends StatelessWidget {
  const ComingUpRow({
    super.key,
    required this.series,
    required this.referenceDate,
    required this.onTap,
  });

  final SeriesRow series;
  final DateTime referenceDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cycle = decodeJsonMap(series.cycleJson);
    final basis = cycle['basis']?.toString() ?? 'Pattern';
    final nextDate = series.nextFrom != null
        ? DateTime.fromMillisecondsSinceEpoch(
            series.nextTo != null
                ? ((series.nextFrom! + series.nextTo!) ~/ 2)
                : series.nextFrom!,
          )
        : null;
    final dateText = nextDate == null
        ? ''
        : series.certainty == 'guess'
            ? 'About ${formatShortDate(nextDate)}'
            : formatRelativeDay(nextDate, referenceDate);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.inset),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s10),
        child: Row(
          children: [
            Glyph(kind: glyphForSeriesFamily(series.family, series.kind)),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(series.title, style: AppType.titleSm),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    basis,
                    style: AppType.bodySm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(dateText, style: AppType.bodySmStrong),
                const SizedBox(height: AppSpace.s2),
                CertaintyTag(kind: certaintyKindFromString(series.certainty)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ThreadSummaryCard extends StatelessWidget {
  const ThreadSummaryCard({
    super.key,
    required this.personName,
    required this.title,
    required this.channelSummary,
    this.topIntent,
    this.topIntentText,
    required this.onTap,
  });

  final String personName;
  final String title;
  final String channelSummary;
  final IntentKind? topIntent;
  final String? topIntentText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        width: double.infinity,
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
              children: [
                CircleAvatar(
                  radius: 11,
                  backgroundColor: AppColors.accentSoft,
                  child: Text(
                    initialsFor(personName),
                    style: AppType.labelNav.copyWith(
                      color: AppColors.accent,
                      fontSize: 10,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'Thread with $personName',
                    style: AppType.bodySm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: AppColors.ink3,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s8),
            Text(title, style: AppType.titleMd),
            const SizedBox(height: AppSpace.s6),
            Text(channelSummary, style: AppType.bodySm),
            if (topIntent != null) ...[
              const SizedBox(height: AppSpace.s10),
              Row(
                children: [
                  IntentTag(kind: topIntent!),
                  if (topIntentText != null && topIntentText!.isNotEmpty) ...[
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(
                        topIntentText!,
                        style: AppType.bodySmStrong,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class OrderProgressBar extends StatelessWidget {
  const OrderProgressBar({super.key, required this.completedSteps});

  /// 1 = ordered, 2 = paid, 3 = shipped, 4 = delivered.
  final int completedSteps;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(4, (i) {
        final filled = i < completedSteps;
        return Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(right: i < 3 ? AppSpace.s4 : 0),
            decoration: BoxDecoration(
              color: filled ? AppColors.accent : AppColors.lineStrong,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        );
      }),
    );
  }
}
