import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/providers.dart';
import '../../app/tokens.dart';
import '../../data/database.dart';
import '../../widgets/glyph.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  List<SearchHit> _hits = const [];
  bool _searched = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    final db = ref.read(databaseProvider);
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (mounted) {
        setState(() {
          _hits = const [];
          _searched = false;
        });
      }
      return;
    }
    final hits = await db.searchFts(trimmed);
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _searched = true;
    });
  }

  Future<void> _openHit(SearchHit hit) async {
    if (hit.targetType == 'thread') {
      final db = ref.read(databaseProvider);
      final thread = await (db.select(db.memoryThread)
            ..where((t) => t.id.equals(hit.targetId)))
          .getSingleOrNull();
      if (!mounted) return;
      if (thread?.kind == 'meeting') {
        context.push('/meeting/${hit.targetId}');
      } else {
        context.push('/thread/${hit.targetId}');
      }
      return;
    }
    if (hit.targetType == 'signal') {
      final db = ref.read(databaseProvider);
      final link = await (db.select(db.threadSignal)
            ..where((t) => t.signalId.equals(hit.targetId))
            ..limit(1))
          .getSingleOrNull();
      if (!mounted) return;
      if (link != null) {
        context.push('/thread/${link.threadId}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: false,
          onChanged: _runSearch,
          style: AppType.bodyMd,
          decoration: InputDecoration(
            hintText: 'Search threads, people, bills, orders',
            hintStyle: AppType.bodyMd.copyWith(color: AppColors.ink3),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              icon: const Icon(LucideIcons.x, size: 18, color: AppColors.ink2),
              onPressed: () {
                _controller.clear();
                _runSearch('');
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screenHorizontal,
          AppSpace.s12,
          AppSpace.screenHorizontal,
          AppSpace.s32,
        ),
        children: [
          if (!_searched)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s24),
              child: Text(
                'Searches everything stored on this phone.',
                style: AppType.bodySm.copyWith(color: AppColors.ink3),
              ),
            )
          else if (_hits.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpace.s20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.line),
              ),
              child: Text(
                'Nothing matched "${_controller.text.trim()}".',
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
                children: List.generate(_hits.length, (index) {
                  final hit = _hits[index];
                  return Column(
                    children: [
                      InkWell(
                        onTap: () => _openHit(hit),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.cardPadding),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Glyph(
                                kind: hit.targetType == 'thread'
                                    ? GlyphKind.note
                                    : GlyphKind.message,
                              ),
                              const SizedBox(width: AppSpace.s12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hit.title.isNotEmpty
                                          ? hit.title
                                          : 'Saved item',
                                      style: AppType.titleSm,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (hit.body.isNotEmpty) ...[
                                      const SizedBox(height: AppSpace.s4),
                                      Text(
                                        hit.body,
                                        style: AppType.bodySm.copyWith(
                                          color: AppColors.ink2,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    if (hit.people.isNotEmpty) ...[
                                      const SizedBox(height: AppSpace.s4),
                                      Text(
                                        hit.people,
                                        style: AppType.labelSm.copyWith(
                                          color: AppColors.ink3,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (index < _hits.length - 1) const Divider(height: 1),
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
