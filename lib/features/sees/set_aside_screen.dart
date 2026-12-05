import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../widgets/glyph.dart';

class SetAsideScreen extends ConsumerWidget {
  const SetAsideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signals = ref.watch(setAsideSignalsProvider).asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications set aside', style: AppType.titleMd),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screenHorizontal,
          AppSpace.s12,
          AppSpace.screenHorizontal,
          AppSpace.s32,
        ),
        children: [
          Text(
            'Promos, one-time codes and quiet alerts are kept out of your day and cleared after 30 days.',
            style: AppType.bodySm.copyWith(color: AppColors.ink2),
          ),
          const SizedBox(height: AppSpace.s16),
          if (signals.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpace.s20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.line),
              ),
              child: Text(
                'No set-aside notifications right now.',
                style: AppType.bodyMd.copyWith(color: AppColors.ink2),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: List.generate(signals.length, (index) {
                  final s = signals[index];
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(AppSpace.cardPadding),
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          s.title.isNotEmpty
                                              ? s.title
                                              : s.pkg,
                                          style: AppType.titleSm,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpace.s8),
                                      Text(
                                        formatTimeMs(s.occurredAt),
                                        style: AppType.labelSm.copyWith(
                                          color: AppColors.ink3,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (s.body.isNotEmpty) ...[
                                    const SizedBox(height: AppSpace.s4),
                                    Text(
                                      s.body,
                                      style: AppType.bodySm.copyWith(
                                        color: AppColors.ink2,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (index < signals.length - 1) const Divider(height: 1),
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
