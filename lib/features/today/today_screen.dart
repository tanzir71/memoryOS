import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../app/formatters.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/capture_pill.dart';
import '../../widgets/glyph.dart';
import '../../widgets/rail_entry.dart';
import '../../widgets/section_header.dart';
import '../../widgets/tags.dart';
import '../thread/link_check_sheet.dart';
import 'today_cards.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  AudioRecorder? _recorder;
  bool _isRecording = false;
  DateTime? _recordingStarted;
  bool _shownLinkCheck = false;

  @override
  void dispose() {
    _recorder?.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceRecord() async {
    final db = ref.read(databaseProvider);
    final recorder = _recorder ??= AudioRecorder();
    if (_isRecording) {
      String? filePath;
      try {
        filePath = await recorder.stop();
      } catch (_) {}
      final secs = _recordingStarted != null
          ? DateTime.now().difference(_recordingStarted!).inSeconds
          : 0;
      setState(() => _isRecording = false);
      final mins = (secs ~/ 60).toString().padLeft(2, '0');
      final rem = (secs % 60).toString().padLeft(2, '0');
      await db.into(db.signal).insert(
        SignalCompanion.insert(
          source: 'voice',
          title: Value('Voice note, $mins:$rem'),
          body: const Value(''),
          occurredAt: DateTime.now().millisecondsSinceEpoch,
          signalClass: const Value('conversation'),
          kept: const Value(true),
          extrasJson: Value('{"duration":"$mins:$rem","filePath":"${filePath ?? ''}"}'),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved voice note ($mins:$rem).')),
        );
      }
      return;
    }

    try {
      if (await recorder.hasPermission()) {
        final dir = await getApplicationDocumentsDirectory();
        final path =
            '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await recorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: path,
        );
        setState(() {
          _isRecording = true;
          _recordingStarted = DateTime.now();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone unavailable on this device.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final refDate = ref.watch(referenceDateProvider);
    final dateKey = DateFormat('yyyy-MM-dd').format(refDate);
    final pausedUntil = ref.watch(pausedUntilProvider).asData?.value;
    final daySummary = ref.watch(daySummaryRowProvider(dateKey)).asData?.value;
    final openLoops = ref.watch(openLoopsProvider).asData?.value ?? const [];
    final allSeries = ref.watch(allSeriesProvider).asData?.value ?? const [];
    final allThreads = ref.watch(allThreadsProvider).asData?.value ?? const [];
    final keptSignals = ref.watch(keptSignalsProvider).asData?.value ?? const [];
    final setAside = ref.watch(setAsideSignalsProvider).asData?.value ?? const [];
    final people = ref.watch(allPeopleProvider).asData?.value ?? const [];
    final suggested = ref.watch(pendingSuggestedLinksProvider).asData?.value ?? const [];

    final peopleById = {for (final p in people) p.id: p};

    final dayStart = DateTime(refDate.year, refDate.month, refDate.day).millisecondsSinceEpoch;
    final dayEnd = DateTime(refDate.year, refDate.month, refDate.day, 23, 59, 59, 999).millisecondsSinceEpoch;

    final todayThreads = allThreads
        .where((t) => t.lastAt >= dayStart && t.startedAt <= dayEnd)
        .toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

    final myLoops = openLoops.where((l) => l.owner == 'me').toList();
    final theirLoops = openLoops.where((l) => l.owner == 'them').toList();

    final sevenDaysMs = refDate.add(const Duration(days: 7)).millisecondsSinceEpoch;
    final comingUp = allSeries
        .where(
          (s) =>
              s.decision == 'show' &&
              s.nextFrom != null &&
              s.nextFrom! <= sevenDaysMs,
        )
        .take(3)
        .toList();

    final factsMap = daySummary != null
        ? decodeJsonMap(daySummary.factsJson)
        : const <String, dynamic>{};
    final factsParts = <String>[];
    final convCount = (factsMap['conversations'] as num?)?.toInt() ?? 0;
    final meetCount = (factsMap['meetings'] as num?)?.toInt() ?? 0;
    final spent = (factsMap['money_spent'] as num?)?.toDouble() ?? 0;
    if (convCount > 0) {
      factsParts.add('$convCount ${convCount == 1 ? 'conversation' : 'conversations'}');
    }
    if (meetCount > 0) {
      factsParts.add('$meetCount ${meetCount == 1 ? 'meeting' : 'meetings'}');
    }
    if (spent > 0) {
      factsParts.add('${formatMoney(spent)} spent');
    }

    final setAsideCount = daySummary?.setAsideCount ?? setAside.length;
    final isEmptyDay = todayThreads.isEmpty && keptSignals.isEmpty;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _toggleVoiceRecord,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        backgroundColor: _isRecording ? AppColors.attention : AppColors.accent,
        foregroundColor: AppColors.onAccent,
        shape: const CircleBorder(),
        child: Icon(_isRecording ? LucideIcons.square : LucideIcons.mic, size: 22),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screenHorizontal,
            AppSpace.s12,
            AppSpace.screenHorizontal,
            AppSpace.s64 + AppSpace.s24,
          ),
          children: [
            Row(
              children: [
                CapturePill(
                  isCapturing: pausedUntil == null,
                  pausedUntilLabel:
                      pausedUntil != null ? formatTime(pausedUntil) : null,
                  onTap: () => context.push('/sees'),
                ),
                const Spacer(),
                if (suggested.isNotEmpty && !_shownLinkCheck)
                  IconButton(
                    key: const Key('open_link_check_button'),
                    tooltip: 'Link check',
                    onPressed: () {
                      setState(() => _shownLinkCheck = true);
                      showLinkCheckSheet(context, suggested.first);
                    },
                    icon: const Icon(
                      LucideIcons.link2,
                      size: 20,
                      color: AppColors.accent,
                    ),
                  ),
                IconButton(
                  tooltip: 'Search',
                  onPressed: () => context.push('/search'),
                  icon: const Icon(
                    LucideIcons.search,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
                IconButton(
                  tooltip: 'What MemoryOS sees',
                  onPressed: () => context.push('/sees'),
                  icon: const Icon(
                    LucideIcons.slidersHorizontal,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s16),
            Text(
              formatFullDayHeader(refDate),
              style: AppType.bodySm.copyWith(color: AppColors.ink3),
            ),
            const SizedBox(height: AppSpace.s6),
            Text(
              isEmptyDay
                  ? 'Nothing worth keeping yet today'
                  : (daySummary?.headline.isNotEmpty == true
                      ? daySummary!.headline
                      : formatFullDayHeader(refDate)),
              style: AppType.displayDay,
            ),
            if (factsParts.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s8),
              Text(factsParts.join(' · '), style: AppType.bodySm),
            ],
            if (myLoops.isNotEmpty || theirLoops.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s24),
              SectionHeader(
                title: 'Needs you',
                trailing: '${myLoops.length} open',
              ),
              const SizedBox(height: AppSpace.s10),
              NeedsYouCard(
                myLoops: myLoops,
                waitingLoop: theirLoops.firstOrNull,
                onMarkDone: (id) => ref.read(openLoopEngineProvider).markDone(id),
                onOpenThread: (tid) => context.push('/thread/$tid'),
              ),
            ],
            if (comingUp.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s24),
              SectionHeader(
                title: 'Coming up',
                trailing: 'next 7 days',
                onTap: () => context.go('/ahead'),
              ),
              const SizedBox(height: AppSpace.s8),
              for (final s in comingUp)
                ComingUpRow(
                  series: s,
                  referenceDate: refDate,
                  onTap: () => context.push('/pattern/${s.id}'),
                ),
            ],
            if (todayThreads.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s24),
              const SectionHeader(title: 'How the day went'),
              const SizedBox(height: AppSpace.s14),
              for (var i = 0; i < todayThreads.length; i++)
                _TodayThreadRailRow(
                  thread: todayThreads[i],
                  personName: todayThreads[i].personId != null
                      ? peopleById[todayThreads[i].personId!]?.displayName
                      : null,
                  openLoop: openLoops
                      .where((l) => l.threadId == todayThreads[i].id)
                      .firstOrNull,
                  showRail: i < todayThreads.length - 1,
                ),
            ],
            const SizedBox(height: AppSpace.s20),
            const Divider(height: 1),
            InkWell(
              onTap: () => context.push('/set-aside'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s14),
                child: Row(
                  children: [
                    const Icon(LucideIcons.eyeOff, size: 18, color: AppColors.ink3),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$setAsideCount notifications set aside',
                            style: AppType.titleSm,
                          ),
                          const SizedBox(height: AppSpace.s2),
                          Text(
                            'Promotions, status updates and repeats',
                            style: AppType.bodySm.copyWith(color: AppColors.ink3),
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

class _TodayThreadRailRow extends StatelessWidget {
  const _TodayThreadRailRow({
    required this.thread,
    required this.personName,
    required this.openLoop,
    required this.showRail,
  });

  final ThreadRow thread;
  final String? personName;
  final OpenLoopRow? openLoop;
  final bool showRail;

  @override
  Widget build(BuildContext context) {
    final startLabel = formatTimeMs(thread.startedAt);
    final timeSpan = thread.lastAt > thread.startedAt + 60 * 1000
        ? '$startLabel to ${formatTimeMs(thread.lastAt)}'
        : startLabel;

    void openDetail() {
      if (thread.kind == 'meeting') {
        context.push('/meeting/${thread.id}');
      } else {
        context.push('/thread/${thread.id}');
      }
    }

    if (thread.kind == 'conversation' && personName != null && openLoop != null) {
      return RailEntry(
        glyphKind: GlyphKind.message,
        timeLabel: timeSpan,
        title: '',
        showRail: showRail,
        body: ThreadSummaryCard(
          personName: personName!,
          title: thread.title,
          channelSummary: 'Calls, messages and email in one thread',
          topIntent: openLoop!.owner == 'me'
              ? IntentKind.asksYou
              : IntentKind.youSaid,
          topIntentText: openLoop!.title,
          onTap: openDetail,
        ),
      );
    }

    if (thread.kind == 'order') {
      final delivered = openLoop == null;
      return RailEntry(
        glyphKind: GlyphKind.order,
        timeLabel: startLabel,
        title: thread.title,
        subtitle: delivered ? 'Delivered' : 'Ordered and paid',
        showRail: showRail,
        onTap: openDetail,
        body: OrderProgressBar(completedSteps: delivered ? 4 : 2),
      );
    }

    return RailEntry(
      glyphKind: glyphForThreadKind(thread.kind),
      timeLabel: startLabel,
      title: thread.title,
      subtitle: thread.kind == 'meeting' ? 'Meeting' : personName,
      showRail: showRail,
      onTap: openDetail,
    );
  }
}
