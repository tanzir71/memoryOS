import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../capture/capture_api.g.dart';
import '../../capture/history_importer.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_switch.dart';
import '../../widgets/glyph.dart';
import '../sees/restricted_settings_banner.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.initialStep = 1});

  final int initialStep;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late int _step = widget.initialStep.clamp(1, 4);
  final _hostApi = CaptureHostApi();
  bool _importSms = true;
  bool _importCalls = true;
  bool _contactsOn = true;
  bool _calendarOn = true;

  Future<void> _finish() async {
    final db = ref.read(databaseProvider);
    await db.setSetting('onboarding_done', 'true');
    if (mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context) {
    final allSeries = ref.watch(allSeriesProvider).asData?.value ?? const [];
    final keptCount = ref.watch(keptSignalsProvider).asData?.value.length ?? 0;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screenHorizontal,
            AppSpace.s24,
            AppSpace.screenHorizontal,
            AppSpace.s32,
          ),
          children: [
            Text(
              'Step $_step of 4',
              style: AppType.labelSm.copyWith(color: AppColors.ink3),
            ),
            const SizedBox(height: AppSpace.s8),
            if (_step == 1) ..._buildStep1(),
            if (_step == 2) ..._buildStep2(),
            if (_step == 3) ..._buildStep3(allSeries.length, keptCount),
            if (_step == 4) ..._buildStep4(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildStep1() {
    return [
      const Text('Your day, put back together.', style: AppType.displayDay),
      const SizedBox(height: AppSpace.s12),
      Text(
        'MemoryOS keeps the messages, calls, bills and meetings that matter, links the ones about the same thing, and stores everything on this phone only.',
        style: AppType.bodyMd.copyWith(color: AppColors.ink2),
      ),
      const SizedBox(height: AppSpace.s24),
      Container(
        padding: const EdgeInsets.all(AppSpace.cardPadding),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sample day',
              style: AppType.labelSm.copyWith(color: AppColors.ink3),
            ),
            const SizedBox(height: AppSpace.s8),
            const Text(
              'Nabila needs the revised quote before Thursday',
              style: AppType.titleMd,
            ),
            const SizedBox(height: AppSpace.s6),
            Text(
              '1 missed call, 1 WhatsApp message, 12 min call and 1 email grouped into one thread.',
              style: AppType.bodySm.copyWith(color: AppColors.ink2),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.s28),
      AppButton(
        label: 'Continue',
        variant: AppButtonVariant.primary,
        expand: true,
        onPressed: () => setState(() => _step = 2),
      ),
    ];
  }

  List<Widget> _buildStep2() {
    return [
      const Text('Allow notification access', style: AppType.displayTitle),
      const SizedBox(height: AppSpace.s10),
      Text(
        'This lets MemoryOS see incoming chat, email, order and payment alerts without opening any app.',
        style: AppType.bodyMd.copyWith(color: AppColors.ink2),
      ),
      const SizedBox(height: AppSpace.s16),
      RestrictedSettingsBanner(
        permissionLabel: 'Notification access',
        onOpenAppInfo: () {
          if (Platform.isAndroid) _hostApi.openAppInfoSettings();
        },
      ),
      const SizedBox(height: AppSpace.s24),
      AppButton(
        label: 'Open notification access',
        variant: AppButtonVariant.primary,
        expand: true,
        onPressed: () async {
          if (Platform.isAndroid) {
            await _hostApi.openNotificationListenerSettings();
          }
          if (mounted) setState(() => _step = 3);
        },
      ),
      const SizedBox(height: AppSpace.s10),
      AppButton(
        label: 'Skip for now',
        variant: AppButtonVariant.quiet,
        expand: true,
        onPressed: () => setState(() => _step = 3),
      ),
    ];
  }

  List<Widget> _buildStep3(int patternCount, int keptCount) {
    final smsLabel = keptCount > 0 ? '$keptCount recent messages' : 'Last 6 months';
    final callLabel = keptCount > 0 ? 'Recent calls' : 'Last 90 days';
    return [
      const Text('Learn from history already here', style: AppType.displayTitle),
      const SizedBox(height: AppSpace.s8),
      Text(
        'MemoryOS can scan SMS and call history already on this phone so bills, recharges and regular calls show up right away.',
        style: AppType.bodySm.copyWith(color: AppColors.ink2),
      ),
      const SizedBox(height: AppSpace.s20),
      Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          children: [
            _HistoryToggleRow(
              glyph: GlyphKind.message,
              title: 'SMS inbox',
              countLabel: smsLabel,
              reads: 'Reads bills, recharges, deliveries and personal texts.',
              notRead: 'One-time codes are never kept.',
              value: _importSms,
              onChanged: (v) => setState(() => _importSms = v),
            ),
            const Divider(height: 1),
            _HistoryToggleRow(
              glyph: GlyphKind.call,
              title: 'Call history',
              countLabel: callLabel,
              reads: 'Reads call times, length and missed calls.',
              notRead: 'Never records or listens to calls.',
              value: _importCalls,
              onChanged: (v) => setState(() => _importCalls = v),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.s16),
      Container(
        padding: const EdgeInsets.all(AppSpace.cardPadding),
        decoration: BoxDecoration(
          color: AppColors.sunken,
          borderRadius: BorderRadius.circular(AppRadius.inset),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Found so far',
              style: AppType.labelSm.copyWith(color: AppColors.ink3),
            ),
            const SizedBox(height: AppSpace.s6),
            Text(
              patternCount > 0
                  ? '$patternCount repeating bills, recharges and call rhythms ready to review.'
                  : 'Recharges, monthly bills and regular calls will appear here once scanned.',
              style: AppType.bodySm,
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.s16),
      RestrictedSettingsBanner(
        permissionLabel: 'SMS and call history',
        onOpenAppInfo: () {
          if (Platform.isAndroid) _hostApi.openAppInfoSettings();
        },
      ),
      const SizedBox(height: AppSpace.s24),
      AppButton(
        label: 'Use this history',
        variant: AppButtonVariant.primary,
        expand: true,
        onPressed: () async {
          if (Platform.isAndroid) {
            if (_importSms) await Permission.sms.request();
            if (_importCalls) await Permission.phone.request();
            await HistoryImportCoordinator.scheduleBackgroundHistoryImport();
          }
          if (mounted) setState(() => _step = 4);
        },
      ),
      const SizedBox(height: AppSpace.s10),
      AppButton(
        label: 'Skip, learn from now on',
        variant: AppButtonVariant.quiet,
        expand: true,
        onPressed: () => setState(() => _step = 4),
      ),
    ];
  }

  List<Widget> _buildStep4() {
    return [
      const Text('Contacts and calendar', style: AppType.displayTitle),
      const SizedBox(height: AppSpace.s10),
      Text(
        'Optional, so MemoryOS can match phone numbers to names and group meeting invites with calls and notes.',
        style: AppType.bodyMd.copyWith(color: AppColors.ink2),
      ),
      const SizedBox(height: AppSpace.s20),
      Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          children: [
            _HistoryToggleRow(
              glyph: GlyphKind.person,
              title: 'Contacts',
              countLabel: 'Optional',
              reads: 'Reads names, numbers and emails to group threads by person.',
              notRead: 'Never edits or shares your contacts.',
              value: _contactsOn,
              onChanged: (v) => setState(() => _contactsOn = v),
            ),
            const Divider(height: 1),
            _HistoryToggleRow(
              glyph: GlyphKind.meeting,
              title: 'Calendar',
              countLabel: 'Optional',
              reads: 'Reads event times and guest lists.',
              notRead: 'Never creates or edits calendar events.',
              value: _calendarOn,
              onChanged: (v) => setState(() => _calendarOn = v),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.s28),
      AppButton(
        label: 'Open Today',
        variant: AppButtonVariant.primary,
        expand: true,
        onPressed: () async {
          if (Platform.isAndroid) {
            if (_contactsOn) await Permission.contacts.request();
            if (_calendarOn) await Permission.calendarFullAccess.request();
          }
          await _finish();
        },
      ),
    ];
  }
}

class _HistoryToggleRow extends StatelessWidget {
  const _HistoryToggleRow({
    required this.glyph,
    required this.title,
    required this.countLabel,
    required this.reads,
    required this.notRead,
    required this.value,
    required this.onChanged,
  });

  final GlyphKind glyph;
  final String title;
  final String countLabel;
  final String reads;
  final String notRead;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpace.cardPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Glyph(kind: glyph),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(title, style: AppType.titleSm),
                    const SizedBox(width: AppSpace.s8),
                    Text(
                      countLabel,
                      style: AppType.labelSm.copyWith(color: AppColors.ink3),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s4),
                Text(reads, style: AppType.bodySm),
                const SizedBox(height: AppSpace.s2),
                Text(
                  notRead,
                  style: AppType.bodySm.copyWith(color: AppColors.ink3),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s10),
          AppSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
