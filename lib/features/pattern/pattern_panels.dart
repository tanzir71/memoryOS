import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/app_button.dart';

class CycleDotStrip extends StatelessWidget {
  const CycleDotStrip({
    super.key,
    required this.signals,
    required this.nextDate,
    required this.intervalDays,
  });

  final List<SignalRow> signals;
  final DateTime? nextDate;
  final int? intervalDays;

  @override
  Widget build(BuildContext context) {
    final dates = signals
        .map((s) => DateTime.fromMillisecondsSinceEpoch(s.occurredAt))
        .toList();
    final recent = dates.length > 4 ? dates.sublist(dates.length - 4) : dates;
    final fmt = DateFormat('d MMM');

    return Container(
      padding: const EdgeInsets.all(AppSpace.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.sunken,
        borderRadius: BorderRadius.circular(AppRadius.inset),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < recent.length; i++) ...[
            Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(height: AppSpace.s6),
                Text(
                  fmt.format(recent[i]),
                  style: AppType.labelNav.copyWith(color: AppColors.ink2),
                ),
              ],
            ),
            if (i < recent.length - 1)
              Expanded(
                child: Column(
                  children: [
                    Container(height: 1.5, color: AppColors.lineStrong),
                    const SizedBox(height: AppSpace.s4),
                    Text(
                      '${recent[i + 1].difference(recent[i]).inDays}d',
                      style: AppType.labelNav.copyWith(color: AppColors.ink3),
                    ),
                  ],
                ),
              ),
          ],
          if (nextDate != null) ...[
            if (recent.isNotEmpty)
              Expanded(
                child: Column(
                  children: [
                    Container(height: 1.5, color: AppColors.lineStrong),
                    const SizedBox(height: AppSpace.s4),
                    Text(
                      intervalDays != null ? '${intervalDays}d' : 'next',
                      style: AppType.labelNav.copyWith(color: AppColors.ink3),
                    ),
                  ],
                ),
              ),
            Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.accent, width: 2),
                  ),
                ),
                const SizedBox(height: AppSpace.s6),
                Text(
                  fmt.format(nextDate!),
                  style: AppType.labelNav.copyWith(color: AppColors.accent),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class CertaintyExplainPanel extends StatelessWidget {
  const CertaintyExplainPanel({
    super.key,
    required this.certainty,
    required this.eventCount,
    required this.intervalDays,
    required this.marginDays,
    required this.userFixed,
    required this.onFixCycle,
  });

  final String certainty;
  final int eventCount;
  final int? intervalDays;
  final int marginDays;
  final bool userFixed;
  final VoidCallback onFixCycle;

  @override
  Widget build(BuildContext context) {
    final title = switch (certainty) {
      'stated' => 'Why this is Stated',
      'learned' => 'Why this is Learned, not a Guess',
      _ => 'Why this is still a Guess',
    };
    final explanation = switch (certainty) {
      'stated' when userFixed =>
        'You set this cycle directly. MemoryOS will keep it until you change it.',
      'stated' =>
        'A bill, recharge message or calendar rule gave the exact due date or length.',
      'learned' =>
        'Seen $eventCount times with a steady gap${intervalDays != null ? ' around $intervalDays days' : ''}${marginDays > 0 ? ' (within $marginDays days)' : ''}.',
      _ =>
        'Seen $eventCount times so far, using a general starting prior until more events confirm your own cycle.',
    };

    return Container(
      padding: const EdgeInsets.all(AppSpace.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppType.titleSm),
          const SizedBox(height: AppSpace.s6),
          Text(
            explanation,
            style: AppType.bodySm.copyWith(color: AppColors.ink2),
          ),
          const SizedBox(height: AppSpace.s12),
          AppButton(
            label: 'Cycle looks wrong? Fix it',
            variant: AppButtonVariant.text,
            onPressed: onFixCycle,
          ),
        ],
      ),
    );
  }
}
