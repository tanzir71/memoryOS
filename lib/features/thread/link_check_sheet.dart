import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/app_button.dart';
import '../../widgets/glyph.dart';

Future<void> showLinkCheckSheet(BuildContext context, LinkRow link) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
    ),
    builder: (context) => SingleChildScrollView(child: LinkCheckSheet(link: link)),
  );
}

class LinkCheckSheet extends ConsumerWidget {
  const LinkCheckSheet({super.key, required this.link});

  final LinkRow link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final reasons = decodeStringList(link.reasonsJson);

    return FutureBuilder<(ThreadRow?, SignalRow?)>(
      future: () async {
        final t = await (db.select(db.memoryThread)
              ..where((row) => row.id.equals(link.threadId)))
            .getSingleOrNull();
        final s = await (db.select(db.signal)
              ..where((row) => row.id.equals(link.signalId)))
            .getSingleOrNull();
        return (t, s);
      }(),
      builder: (context, snap) {
        final thread = snap.data?.$1;
        final sig = snap.data?.$2;
        final threadTitle = thread?.title ?? 'this thread';
        final sigTitle = sig != null
            ? (sig.body.isNotEmpty ? sig.body.split('\n').first : sig.title)
            : 'Signal';
        final sigMeta = sig != null
            ? '${sig.title} · ${sig.signalClass} · ${formatTimeMs(sig.occurredAt)}'
            : '';

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screenHorizontal,
            AppSpace.s12,
            AppSpace.screenHorizontal,
            AppSpace.s28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lineStrong,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Text(
                'One reason only, so asking',
                style: AppType.labelSm.copyWith(color: AppColors.attention),
              ),
              const SizedBox(height: AppSpace.s6),
              Text(
                'Does this belong to "$threadTitle"?',
                style: AppType.titleLg,
              ),
              const SizedBox(height: AppSpace.s14),
              Container(
                padding: const EdgeInsets.all(AppSpace.s14),
                decoration: BoxDecoration(
                  color: AppColors.sunken,
                  borderRadius: BorderRadius.circular(AppRadius.inset),
                ),
                child: Row(
                  children: [
                    Glyph(
                      kind: glyphForSignalClass(
                        sig?.signalClass ?? 'email',
                        source: sig?.source ?? '',
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(sigTitle, style: AppType.titleSm),
                          const SizedBox(height: AppSpace.s2),
                          Text(sigMeta, style: AppType.bodySm),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.s14),
              for (final r in reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s6),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.check,
                        size: 16,
                        color: AppColors.positive,
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(
                        child: Text(
                          '${humanizeReason(r)} matches the rest of the thread',
                          style: AppType.bodySm,
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  const Icon(
                    LucideIcons.x,
                    size: 16,
                    color: AppColors.attention,
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      reasons.contains('same_person')
                          ? 'Different subject or time window'
                          : 'Different person from the rest of the thread',
                      style: AppType.bodySm,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s20),
              Row(
                children: [
                  AppButton(
                    label: 'Yes, add it',
                    onPressed: () async {
                      await ref
                          .read(threadActionsProvider)
                          .acceptSuggestedLink(link.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                  const SizedBox(width: AppSpace.s10),
                  AppButton(
                    label: 'No, keep separate',
                    variant: AppButtonVariant.quiet,
                    onPressed: () async {
                      await ref
                          .read(threadActionsProvider)
                          .rejectSuggestedLink(link.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s14),
              Text(
                'MemoryOS links by itself only when two reasons agree. Your answer also teaches it for next time.',
                style: AppType.bodySm.copyWith(color: AppColors.ink3),
              ),
            ],
          ),
        );
      },
    );
  }
}
