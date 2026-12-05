import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/tokens.dart';
import '../../widgets/glyph.dart';

class SourceMeta {
  const SourceMeta({
    required this.key,
    required this.glyph,
    required this.title,
    required this.reads,
    required this.notRead,
  });

  final String key;
  final GlyphKind glyph;
  final String title;
  final String reads;
  final String notRead;
}

const kSeesSources = <SourceMeta>[
  SourceMeta(
    key: 'calls',
    glyph: GlyphKind.call,
    title: 'Calls',
    reads: 'Call log times, length and WhatsApp call alerts.',
    notRead: 'Never records or listens to calls.',
  ),
  SourceMeta(
    key: 'sms',
    glyph: GlyphKind.message,
    title: 'Text messages (SMS)',
    reads: 'Stored SMS inbox for bills, recharges and personal texts.',
    notRead: 'One-time codes are never kept.',
  ),
  SourceMeta(
    key: 'messages',
    glyph: GlyphKind.message,
    title: 'Messages',
    reads: 'Chat notifications from apps you choose.',
    notRead: 'Never opens chat apps or reads inside them.',
  ),
  SourceMeta(
    key: 'email',
    glyph: GlyphKind.email,
    title: 'Email',
    reads: 'Sender, subject and first lines from email notifications.',
    notRead: 'Never reads your mailbox or attachments.',
  ),
  SourceMeta(
    key: 'meetings',
    glyph: GlyphKind.meeting,
    title: 'Meetings',
    reads: 'Calendar events, guests and overlapping Meet or Zoom alerts.',
    notRead: 'Never edits or creates calendar events.',
  ),
  SourceMeta(
    key: 'orders',
    glyph: GlyphKind.order,
    title: 'Orders and payments',
    reads: 'Order, courier and payment alerts from SMS and notifications.',
    notRead: 'Never reads PINs, passwords or banking apps directly.',
  ),
  SourceMeta(
    key: 'places',
    glyph: GlyphKind.place,
    title: 'Places',
    reads: 'Off by default. Planned for a later update.',
    notRead: 'No location permission is requested while off.',
  ),
];

class SeesControlRow extends StatelessWidget {
  const SeesControlRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.cardPadding),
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
    );
  }
}
