import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';

class CorkboardScreen extends StatefulWidget {
  const CorkboardScreen({
    super.key,
    required this.script,
  });

  final Screenplay script;

  @override
  State<CorkboardScreen> createState() => _CorkboardScreenState();
}

class _CorkboardScreenState extends State<CorkboardScreen> {
  late Screenplay _script;
  late List<SceneCard> _cards;
  int _actFilter = 0; // 0 = All Scenes, 1 = Act I, 2 = Act II, 3 = Act III

  @override
  void initState() {
    super.initState();
    _script = widget.script;
    _rebuildCards();
  }

  void _rebuildCards() {
    _cards = HollywoodPaginator.buildSceneCards(
      blocks: _script.blocks,
      existingMeta: _script.sceneMeta,
    );
  }

  Color _beatStripeColor(BeatColor beat, Color fallback) {
    return switch (beat) {
      BeatColor.neutral => fallback,
      BeatColor.slate => const Color(0xFF64748B),
      BeatColor.amber => const Color(0xFFD97706),
      BeatColor.crimson => const Color(0xFFDC2626),
      BeatColor.emerald => const Color(0xFF059669),
      BeatColor.cobalt => const Color(0xFF2563EB),
    };
  }

  /// Splits script blocks into scene-owned slices, reorders scenes, and rebuilds blocks cleanly.
  void _onReorder(int oldIndex, int newIndex) {
    if (_actFilter != 0) return;
    if (oldIndex == newIndex) return;

    final preamble = <ScriptBlock>[];
    final sceneChunks = <List<ScriptBlock>>[];
    List<ScriptBlock>? currentChunk;

    for (final block in _script.blocks) {
      if (block.type == BlockType.sceneHeading) {
        if (currentChunk != null) {
          sceneChunks.add(currentChunk);
        }
        currentChunk = [block];
      } else if (currentChunk == null) {
        preamble.add(block);
      } else {
        currentChunk.add(block);
      }
    }
    if (currentChunk != null) {
      sceneChunks.add(currentChunk);
    }

    if (oldIndex < 0 ||
        oldIndex >= sceneChunks.length ||
        newIndex < 0 ||
        newIndex >= sceneChunks.length) {
      return;
    }

    final moved = sceneChunks.removeAt(oldIndex);
    sceneChunks.insert(newIndex, moved);

    final reorderedBlocks = <ScriptBlock>[...preamble];
    var sceneNum = 0;
    for (final chunk in sceneChunks) {
      for (final b in chunk) {
        if (b.type == BlockType.sceneHeading) {
          sceneNum++;
          reorderedBlocks.add(b.copyWith(sceneNumber: '$sceneNum'));
        } else {
          reorderedBlocks.add(b);
        }
      }
    }

    setState(() {
      _script = _script.copyWith(
        blocks: reorderedBlocks,
        updatedAt: DateTime.now(),
      );
      _rebuildCards();
    });
  }

  Future<void> _editCard(SceneCard card) async {
    final synopsisCtrl = TextEditingController(text: card.synopsis);
    var selectedAct = card.act;
    var selectedBeat = card.beatColor;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${card.sceneNumber}. ${card.heading}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: synopsisCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Scene Beat / Synopsis',
                      hintText: 'What turns in this scene?',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'ACT GROUPING',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [1, 2, 3].map((act) {
                      return ChoiceChip(
                        label: Text('Act $act'),
                        selected: selectedAct == act,
                        onSelected: (_) => setSheetState(() => selectedAct = act),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'BEAT STRIPE',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: BeatColor.values.map((beat) {
                      return ChoiceChip(
                        label: Text(beat.name.toUpperCase()),
                        selected: selectedBeat == beat,
                        onSelected: (_) =>
                            setSheetState(() => selectedBeat = beat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Save Index Card'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      final updatedMeta = Map<String, SceneCard>.from(_script.sceneMeta);
      updatedMeta[card.sceneBlockId] = card.copyWith(
        synopsis: synopsisCtrl.text.trim(),
        act: selectedAct,
        beatColor: selectedBeat,
      );
      setState(() {
        _script = _script.copyWith(
          sceneMeta: updatedMeta,
          updatedAt: DateTime.now(),
        );
        _rebuildCards();
      });
    }
    synopsisCtrl.dispose();
  }

  void _addNewScene() {
    final nextNum = _cards.length + 1;
    final newHeading = ScriptBlock(
      id: 'blk_${DateTime.now().microsecondsSinceEpoch}',
      type: BlockType.sceneHeading,
      text: 'INT. NEW LOCATION - DAY',
      sceneNumber: '$nextNum',
    );
    final newAction = ScriptBlock(
      id: 'blk_${DateTime.now().microsecondsSinceEpoch + 1}',
      type: BlockType.action,
      text: '',
    );

    setState(() {
      _script = _script.copyWith(
        blocks: [..._script.blocks, newHeading, newAction],
        updatedAt: DateTime.now(),
      );
      _rebuildCards();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visibleCards = _actFilter == 0
        ? _cards
        : _cards.where((c) => c.act == _actFilter).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pop(context, _script);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, _script),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Scene Index Cards',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              Text(
                '${_script.title}  •  ${_cards.length} Scenes',
                style: TextStyle(
                  fontSize: 11,
                  color: cs.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: _addNewScene,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Scene'),
            ),
          ],
        ),
        body: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  _ActTab(
                    label: 'All Scenes',
                    selected: _actFilter == 0,
                    onTap: () => setState(() => _actFilter = 0),
                  ),
                  const SizedBox(width: 8),
                  _ActTab(
                    label: 'Act I',
                    selected: _actFilter == 1,
                    onTap: () => setState(() => _actFilter = 1),
                  ),
                  const SizedBox(width: 8),
                  _ActTab(
                    label: 'Act II',
                    selected: _actFilter == 2,
                    onTap: () => setState(() => _actFilter = 2),
                  ),
                  const SizedBox(width: 8),
                  _ActTab(
                    label: 'Act III',
                    selected: _actFilter == 3,
                    onTap: () => setState(() => _actFilter = 3),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: cs.outline),
            Expanded(
              child: visibleCards.isEmpty
                  ? const Center(child: Text('No scenes in this act yet.'))
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      buildDefaultDragHandles: _actFilter == 0,
                      itemCount: visibleCards.length,
                      onReorderItem: _onReorder,
                      itemBuilder: (context, index) {
                        final card = visibleCards[index];
                        final stripe = _beatStripeColor(
                          card.beatColor,
                          cs.outline,
                        );

                        return Container(
                          key: ValueKey(card.sceneBlockId),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: cs.outline),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: InkWell(
                            onTap: () => _editCard(card),
                            borderRadius: BorderRadius.circular(8),
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    width: 6,
                                    decoration: BoxDecoration(
                                      color: stripe,
                                      borderRadius: const BorderRadius.horizontal(
                                        left: Radius.circular(7),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${card.sceneNumber}. ${card.heading}',
                                                  style: const TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13.5,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              if (_actFilter == 0)
                                                Icon(
                                                  Icons.drag_indicator,
                                                  size: 18,
                                                  color: cs.onSurface
                                                      .withValues(alpha: 0.45),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            card.synopsis.isEmpty
                                                ? 'Tap to add scene beat or act tag...'
                                                : card.synopsis,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: card.synopsis.isEmpty
                                                  ? cs.onSurface
                                                      .withValues(alpha: 0.4)
                                                  : cs.onSurface
                                                      .withValues(alpha: 0.8),
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'ACT ${card.act}',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: 0.8,
                                                  color: cs.onSurface
                                                      .withValues(alpha: 0.55),
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  border: Border.all(
                                                    color: cs.outline,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  card.formattedEighths,
                                                  style: const TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActTab extends StatelessWidget {
  const _ActTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        ),
      ),
      selected: selected,
      side: BorderSide(color: cs.outline),
      onSelected: (_) => onTap(),
    );
  }
}
