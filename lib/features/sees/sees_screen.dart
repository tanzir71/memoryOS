import 'dart:io';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../capture/capture_api.g.dart';
import '../../capture/history_importer.dart';
import '../../engine/rules_loader.dart';
import '../../engine/unparsed_exporter.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_switch.dart';
import '../../widgets/capture_pill.dart';
import '../../widgets/glyph.dart';
import 'restricted_settings_banner.dart';
import 'sees_widgets.dart';

class SeesScreen extends ConsumerStatefulWidget {
  const SeesScreen({super.key});

  @override
  ConsumerState<SeesScreen> createState() => _SeesScreenState();
}

class _SeesScreenState extends ConsumerState<SeesScreen> {
  final _hostApi = CaptureHostApi();
  final Map<String, bool> _enabled = {
    for (final s in kSeesSources) s.key: false,
  };
  String? _restrictedBlockedLabel;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadStatus);
  }

  Future<void> _loadStatus() async {
    final db = ref.read(databaseProvider);
    for (final key in _enabled.keys) {
      final val = await db.getSetting('source_$key');
      if (val != null && mounted) {
        setState(() => _enabled[key] = val == 'true');
      }
    }
    if (!Platform.isAndroid) return;
    try {
      final snap = await _hostApi.checkPermissions();
      if (!mounted) return;
      setState(() {
        _enabled['calls'] = snap.callLog;
        _enabled['sms'] = snap.sms;
        _enabled['messages'] = snap.notificationAccess;
        _enabled['email'] = snap.notificationAccess;
        _enabled['meetings'] = snap.calendar;
        _enabled['orders'] = snap.notificationAccess || snap.sms;
      });
    } catch (_) {}
  }

  Future<void> _toggleSource(String key, bool next) async {
    final db = ref.read(databaseProvider);
    if (next && Platform.isAndroid) {
      if (key == 'messages' || key == 'email' || key == 'orders') {
        final snap = await _hostApi.checkPermissions();
        if (!snap.notificationAccess) {
          await _hostApi.openNotificationListenerSettings();
          final after = await _hostApi.checkPermissions();
          if (!after.notificationAccess) {
            setState(() => _restrictedBlockedLabel = 'Notification access');
            return;
          }
        }
      } else if (key == 'sms') {
        final status = await Permission.sms.request();
        if (!status.isGranted) {
          setState(() => _restrictedBlockedLabel = 'SMS permission');
          return;
        }
      } else if (key == 'calls') {
        final status = await Permission.phone.request();
        if (!status.isGranted) return;
      } else if (key == 'meetings') {
        final status = await Permission.calendarFullAccess.request();
        if (!status.isGranted) return;
      }
    }

    setState(() {
      _enabled[key] = next;
      _restrictedBlockedLabel = null;
    });
    await db.setSetting('source_$key', next.toString());
    if (Platform.isAndroid) {
      try {
        await _hostApi.setSourceEnabled(key, next);
      } catch (_) {}
    }
  }

  Future<void> _togglePause() async {
    final db = ref.read(databaseProvider);
    final pausedUntil = ref.read(pausedUntilProvider).asData?.value;
    final refDate = ref.read(referenceDateProvider);
    final base = refDate.isAfter(DateTime.now()) ? refDate : DateTime.now();
    final nextEpoch = pausedUntil == null
        ? base.add(const Duration(hours: 1)).millisecondsSinceEpoch
        : 0;
    await db.setSetting('capture_paused_until', nextEpoch.toString());
    if (Platform.isAndroid) {
      try {
        await _hostApi.setCapturePausedUntil(nextEpoch);
      } catch (_) {}
    }
  }

  Future<void> _deleteLastHour() async {
    final db = ref.read(databaseProvider);
    final cutoff =
        DateTime.now().subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    final removed = await (db.delete(db.signal)
          ..where((t) => t.occurredAt.isBiggerOrEqualValue(cutoff)))
        .go();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted $removed items from the last hour.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pausedUntil = ref.watch(pausedUntilProvider).asData?.value;
    final keptCount = ref.watch(keptSignalsProvider).asData?.value.length ?? 0;
    final setAsideCount =
        ref.watch(setAsideSignalsProvider).asData?.value.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('What MemoryOS sees', style: AppType.titleMd),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screenHorizontal,
          AppSpace.s12,
          AppSpace.screenHorizontal,
          AppSpace.s40,
        ),
        children: [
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
                Row(
                  children: [
                    CapturePill(
                      isCapturing: pausedUntil == null,
                      pausedUntilLabel:
                          pausedUntil != null ? formatTime(pausedUntil) : null,
                    ),
                    const Spacer(),
                    AppButton(
                      label: pausedUntil == null ? 'Pause 1 hour' : 'Resume',
                      variant: AppButtonVariant.quiet,
                      onPressed: _togglePause,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s10),
                Text(
                  '$keptCount kept · $setAsideCount set aside',
                  style: AppType.bodySm.copyWith(color: AppColors.ink2),
                ),
              ],
            ),
          ),
          if (_restrictedBlockedLabel != null) ...[
            const SizedBox(height: AppSpace.s16),
            RestrictedSettingsBanner(
              permissionLabel: _restrictedBlockedLabel!,
              onOpenAppInfo: () {
                if (Platform.isAndroid) _hostApi.openAppInfoSettings();
              },
            ),
          ],
          const SizedBox(height: AppSpace.s16),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              children: List.generate(kSeesSources.length, (index) {
                final s = kSeesSources[index];
                final isLast = index == kSeesSources.length - 1;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpace.cardPadding),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Glyph(kind: s.glyph),
                          const SizedBox(width: AppSpace.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.title, style: AppType.titleSm),
                                const SizedBox(height: AppSpace.s4),
                                Text(s.reads, style: AppType.bodySm),
                                const SizedBox(height: AppSpace.s2),
                                Text(
                                  s.notRead,
                                  style: AppType.bodySm.copyWith(
                                    color: AppColors.ink3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.s12),
                          AppSwitch(
                            value: _enabled[s.key] ?? false,
                            onChanged: s.key == 'places'
                                ? null
                                : (val) => _toggleSource(s.key, val),
                          ),
                        ],
                      ),
                    ),
                    if (!isLast) const Divider(height: 1),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              children: [
                SeesControlRow(
                  title: 'Apps',
                  subtitle: 'Keep or set aside alerts per app',
                  onTap: () => context.push('/patterns'),
                ),
                const Divider(height: 1),
                SeesControlRow(
                  title: 'History already on the phone',
                  subtitle: 'Scan stored SMS and call log',
                  onTap: () async {
                    await HistoryImportCoordinator
                        .scheduleBackgroundHistoryImport();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('History import scheduled in background.'),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                SeesControlRow(
                  title: 'Raw notifications',
                  subtitle: 'Set-aside notifications are kept 30 days',
                  onTap: () => context.push('/set-aside'),
                ),
                const Divider(height: 1),
                SeesControlRow(
                  title: 'Delete a time range',
                  subtitle: 'Remove items captured in the last hour',
                  onTap: _deleteLastHour,
                ),
                const Divider(height: 1),
                SeesControlRow(
                  title: 'Export unparsed samples',
                  subtitle: 'Save redacted sender patterns locally',
                  onTap: () async {
                    final rules = await EngineRules.loadFromAssets();
                    final res = await exportUnparsedTransactionalSamples(
                      db: ref.read(databaseProvider),
                      rules: rules,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Exported ${res.sampleCount} samples to ${res.filePath}',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s20),
          Text(
            'Stored on this phone only. Nothing is uploaded.',
            style: AppType.bodySm.copyWith(color: AppColors.ink3),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
