import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import '../services/monetization_service.dart';
import 'export_screen.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.initialScript,
    required this.monetization,
    required this.onSave,
    this.onOpenCorkboard,
    this.onOpenBreakdown,
  });

  final Screenplay initialScript;
  final MonetizationService monetization;
  final Future<void> Function(Screenplay) onSave;
  final Future<Screenplay?> Function(Screenplay)? onOpenCorkboard;
  final Future<Screenplay?> Function(Screenplay)? onOpenBreakdown;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late Screenplay _script;
  late List<ScriptBlock> _blocks;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  String? _focusedBlockId;
  Timer? _debounce;
  bool _saving = false;

  static const List<String> _scenePrefixes = [
    'INT. ',
    'EXT. ',
    'INT./EXT. ',
    'DAY',
    'NIGHT',
    'CONTINUOUS',
  ];

  @override
  void initState() {
    super.initState();
    _script = widget.initialScript;
    _blocks = List<ScriptBlock>.from(_script.blocks);
    if (_blocks.isEmpty) {
      _blocks.add(
        const ScriptBlock(
          id: 'blk_init',
          type: BlockType.sceneHeading,
          text: '',
          sceneNumber: '1',
        ),
      );
    }
    for (final b in _blocks) {
      _registerBlock(b);
    }
    _focusedBlockId = _blocks.first.id;
  }

  void _registerBlock(ScriptBlock block) {
    _controllers[block.id] = TextEditingController(text: block.text);
    final node = FocusNode();
    node.addListener(() {
      if (node.hasFocus && mounted) {
        setState(() => _focusedBlockId = block.id);
      }
    });
    _focusNodes[block.id] = node;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  ScriptBlock? get _activeBlock {
    if (_focusedBlockId == null) return null;
    for (final b in _blocks) {
      if (b.id == _focusedBlockId) return b;
    }
    return null;
  }

  void _scheduleSave() {
    setState(() => _saving = true);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final updated = _syncScriptFromBlocks();
      await widget.onSave(updated);
      if (mounted) setState(() => _saving = false);
    });
  }

  Screenplay _syncScriptFromBlocks() {
    var sceneNum = 0;
    final normalized = <ScriptBlock>[];
    for (final b in _blocks) {
      final text = _controllers[b.id]?.text ?? b.text;
      if (b.type == BlockType.sceneHeading) {
        sceneNum++;
        normalized.add(b.copyWith(text: text, sceneNumber: '$sceneNum'));
      } else {
        normalized.add(b.copyWith(text: text));
      }
    }
    _blocks = normalized;
    _script = _script.copyWith(
      blocks: _blocks,
      updatedAt: DateTime.now(),
    );
    return _script;
  }

  void _onBlockChanged(int index, String value) {
    // Smart Enter detection: inserting a newline advances to the next screenplay element
    if (value.contains('\n')) {
      final cleaned = value.replaceAll('\n', '');
      _controllers[_blocks[index].id]?.text = cleaned;
      _controllers[_blocks[index].id]?.selection =
          TextSelection.collapsed(offset: cleaned.length);
      _updateBlockAt(index, text: cleaned);
      _insertSmartNextBlock(index);
      return;
    }
    _updateBlockAt(index, text: value);
  }

  void _updateBlockAt(int index, {String? text, BlockType? type}) {
    final current = _blocks[index];
    final activeRev = _script.activeRevision;
    final markRevision = activeRev != RevisionColor.white;
    _blocks[index] = current.copyWith(
      text: text ?? current.text,
      type: type ?? current.type,
      revision: markRevision ? activeRev : current.revision,
    );
    _scheduleSave();
  }

  BlockType _nextSmartType(BlockType current) {
    return switch (current) {
      BlockType.sceneHeading => BlockType.action,
      BlockType.action => BlockType.action,
      BlockType.character => BlockType.dialogue,
      BlockType.parenthetical => BlockType.dialogue,
      BlockType.dialogue => BlockType.action,
      BlockType.transition => BlockType.sceneHeading,
    };
  }

  void _insertSmartNextBlock(int index) {
    final nextType = _nextSmartType(_blocks[index].type);
    final newBlock = ScriptBlock(
      id: 'blk_${DateTime.now().microsecondsSinceEpoch}',
      type: nextType,
      text: '',
      revision: _script.activeRevision != RevisionColor.white
          ? _script.activeRevision
          : null,
    );
    _registerBlock(newBlock);
    setState(() {
      _blocks.insert(index + 1, newBlock);
      _focusedBlockId = newBlock.id;
    });
    _scheduleSave();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNodes[newBlock.id]?.requestFocus();
    });
  }

  void _setFocusedBlockType(BlockType newType) {
    final idx = _blocks.indexWhere((b) => b.id == _focusedBlockId);
    if (idx == -1) return;
    setState(() {
      _updateBlockAt(idx, type: newType);
    });
  }

  void _cycleFocusedBlockType() {
    final active = _activeBlock;
    if (active == null) return;
    const order = [
      BlockType.sceneHeading,
      BlockType.action,
      BlockType.character,
      BlockType.dialogue,
      BlockType.parenthetical,
      BlockType.transition,
    ];
    final next = order[(order.indexOf(active.type) + 1) % order.length];
    _setFocusedBlockType(next);
  }

  void _deleteBlock(int index) {
    if (_blocks.length <= 1) return;
    final removed = _blocks[index];
    final prevIndex = (index - 1).clamp(0, _blocks.length - 2);
    setState(() {
      _blocks.removeAt(index);
      _controllers.remove(removed.id)?.dispose();
      _focusNodes.remove(removed.id)?.dispose();
      _focusedBlockId = _blocks[prevIndex].id;
    });
    _scheduleSave();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNodes[_focusedBlockId]?.requestFocus();
    });
  }

  void _insertSuggestion(String snippet) {
    final active = _activeBlock;
    if (active == null) return;
    final ctrl = _controllers[active.id];
    if (ctrl == null) return;

    final String nextText;
    if (active.type == BlockType.character) {
      nextText = snippet;
    } else {
      final cur = ctrl.text;
      if (cur.isEmpty || cur.endsWith(' ')) {
        nextText = '$cur$snippet';
      } else {
        nextText = '$cur - $snippet';
      }
    }

    ctrl.text = nextText;
    ctrl.selection = TextSelection.collapsed(offset: nextText.length);
    final idx = _blocks.indexWhere((b) => b.id == active.id);
    if (idx != -1) {
      _updateBlockAt(idx, text: nextText);
    }
  }

  void _pickRevisionColor() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'WGA REVISION MODE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Edits made in an active revision color are automatically marked with a right-margin asterisk (*).',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: RevisionColor.values.map((rev) {
                    final selected = _script.activeRevision == rev;
                    return ChoiceChip(
                      label: Text(rev.name.toUpperCase()),
                      selected: selected,
                      onSelected: (_) {
                        setState(() {
                          _script = _script.copyWith(activeRevision: rev);
                        });
                        _scheduleSave();
                        Navigator.pop(ctx);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _revisionIndicatorColor(RevisionColor? rev, Color fallback) {
    if (rev == null || rev == RevisionColor.white) return fallback;
    return switch (rev) {
      RevisionColor.white => fallback,
      RevisionColor.blue => const Color(0xFF3B82F6),
      RevisionColor.pink => const Color(0xFFEC4899),
      RevisionColor.yellow => const Color(0xFFEAB308),
      RevisionColor.green => const Color(0xFF10B981),
      RevisionColor.goldenrod => const Color(0xFFD97706),
      RevisionColor.buff => const Color(0xFFD6B88D),
      RevisionColor.salmon => const Color(0xFFF97316),
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pagination = HollywoodPaginator.paginate(_blocks);
    final active = _activeBlock;
    final characters = _script.uniqueCharacters;

    final List<String> suggestions;
    if (active?.type == BlockType.character) {
      suggestions = characters.isEmpty ? const ['MAYA', 'DETECTIVE'] : characters;
    } else if (active?.type == BlockType.sceneHeading) {
      suggestions = _scenePrefixes;
    } else {
      suggestions = const [];
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _script.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Text(
              '${pagination.formattedPageCount}  •  ${_saving ? 'Saving...' : 'Saved'}',
              style: TextStyle(
                fontSize: 11,
                color: cs.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        actions: [
          if (_script.activeRevision != RevisionColor.white)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ActionChip(
                label: Text(
                  _script.activeRevision.name.toUpperCase(),
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                ),
                onPressed: _pickRevisionColor,
              ),
            ),
          if (widget.onOpenCorkboard != null)
            IconButton(
              tooltip: 'Scene Index Cards',
              icon: const Icon(Icons.view_agenda_outlined, size: 20),
              onPressed: () async {
                final synced = _syncScriptFromBlocks();
                final updated = await widget.onOpenCorkboard!(synced);
                if (updated != null && mounted) {
                  setState(() {
                    _script = updated;
                    _blocks = List<ScriptBlock>.from(updated.blocks);
                    for (final b in _blocks) {
                      if (!_controllers.containsKey(b.id)) {
                        _registerBlock(b);
                      } else {
                        _controllers[b.id]!.text = b.text;
                      }
                    }
                  });
                }
              },
            ),
          if (widget.onOpenBreakdown != null)
            IconButton(
              tooltip: 'Script Breakdown',
              icon: const Icon(Icons.sell_outlined, size: 20),
              onPressed: () async {
                final synced = _syncScriptFromBlocks();
                final updated = await widget.onOpenBreakdown!(synced);
                if (updated != null && mounted) {
                  setState(() => _script = updated);
                }
              },
            ),
          PopupMenuButton<String>(
            onSelected: (val) async {
              if (val == 'revision') {
                _pickRevisionColor();
              } else if (val == 'export') {
                final synced = _syncScriptFromBlocks();
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExportScreen(
                      script: synced,
                      monetization: widget.monetization,
                      onScriptUpdated: (updated) {
                        setState(() => _script = updated);
                        widget.onSave(updated);
                      },
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'revision',
                child: Text('WGA Revision Mode'),
              ),
              PopupMenuItem(
                value: 'export',
                child: Text('Export PDF / Fountain / FDX'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Divider(height: 1, color: cs.outline),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(18, 20, 14, 40),
              itemCount: _blocks.length + 1,
              itemBuilder: (context, index) {
                if (index == _blocks.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: OutlinedButton.icon(
                      onPressed: () => _insertSmartNextBlock(_blocks.length - 1),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Next Block'),
                    ),
                  );
                }

                final block = _blocks[index];
                final isFocused = block.id == _focusedBlockId;
                return _ScreenplayBlockRow(
                  key: ValueKey(block.id),
                  block: block,
                  controller: _controllers[block.id]!,
                  focusNode: _focusNodes[block.id]!,
                  isFocused: isFocused,
                  revisionColor: _revisionIndicatorColor(block.revision, cs.primary),
                  onChanged: (val) => _onBlockChanged(index, val),
                  onDelete: _blocks.length > 1 ? () => _deleteBlock(index) : null,
                );
              },
            ),
          ),
          if (suggestions.isNotEmpty)
            Container(
              height: 40,
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outline)),
              ),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                itemCount: suggestions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  return ActionChip(
                    label: Text(
                      suggestions[i],
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _insertSuggestion(suggestions[i]),
                  );
                },
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outline)),
              ),
              child: Row(
                children: [
                  _ElementButton(
                    label: 'SCENE',
                    selected: active?.type == BlockType.sceneHeading,
                    onTap: () => _setFocusedBlockType(BlockType.sceneHeading),
                  ),
                  _ElementButton(
                    label: 'ACTION',
                    selected: active?.type == BlockType.action,
                    onTap: () => _setFocusedBlockType(BlockType.action),
                  ),
                  _ElementButton(
                    label: 'CHAR',
                    selected: active?.type == BlockType.character,
                    onTap: () => _setFocusedBlockType(BlockType.character),
                  ),
                  _ElementButton(
                    label: 'PAR',
                    selected: active?.type == BlockType.parenthetical,
                    onTap: () => _setFocusedBlockType(BlockType.parenthetical),
                  ),
                  _ElementButton(
                    label: 'DIAL',
                    selected: active?.type == BlockType.dialogue,
                    onTap: () => _setFocusedBlockType(BlockType.dialogue),
                  ),
                  _ElementButton(
                    label: 'TRANS',
                    selected: active?.type == BlockType.transition,
                    onTap: () => _setFocusedBlockType(BlockType.transition),
                  ),
                  IconButton(
                    tooltip: 'Cycle Element',
                    icon: const Icon(Icons.keyboard_tab, size: 18),
                    onPressed: _cycleFocusedBlockType,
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

class _ScreenplayBlockRow extends StatelessWidget {
  const _ScreenplayBlockRow({
    super.key,
    required this.block,
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.revisionColor,
    required this.onChanged,
    this.onDelete,
  });

  final ScriptBlock block;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final Color revisionColor;
  final ValueChanged<String> onChanged;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;

    // Responsive WGA proportions scaled cleanly for mobile viewport
    final EdgeInsets margin;
    final TextAlign textAlign;
    final FontWeight weight;
    final TextCapitalization caps;
    final String hint;

    switch (block.type) {
      case BlockType.sceneHeading:
        margin = const EdgeInsets.only(top: 14, bottom: 4);
        textAlign = TextAlign.left;
        weight = FontWeight.w700;
        caps = TextCapitalization.characters;
        hint = 'INT. LOCATION - DAY';
      case BlockType.action:
        margin = const EdgeInsets.symmetric(vertical: 4);
        textAlign = TextAlign.left;
        weight = FontWeight.w400;
        caps = TextCapitalization.sentences;
        hint = 'Describe what happens on screen...';
      case BlockType.character:
        margin = EdgeInsets.only(top: 12, left: width * 0.28, right: width * 0.12);
        textAlign = TextAlign.left;
        weight = FontWeight.w700;
        caps = TextCapitalization.characters;
        hint = 'CHARACTER';
      case BlockType.parenthetical:
        margin = EdgeInsets.only(left: width * 0.20, right: width * 0.18);
        textAlign = TextAlign.left;
        weight = FontWeight.w400;
        caps = TextCapitalization.none;
        hint = '(beat)';
      case BlockType.dialogue:
        margin = EdgeInsets.only(left: width * 0.12, right: width * 0.12, bottom: 4);
        textAlign = TextAlign.left;
        weight = FontWeight.w400;
        caps = TextCapitalization.sentences;
        hint = 'Dialogue...';
      case BlockType.transition:
        margin = const EdgeInsets.only(top: 10, bottom: 6);
        textAlign = TextAlign.right;
        weight = FontWeight.w700;
        caps = TextCapitalization.characters;
        hint = 'CUT TO:';
    }

    return Padding(
      padding: margin,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: isFocused ? cs.onSurface.withValues(alpha: 0.05) : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                maxLines: null,
                textInputAction: TextInputAction.newline,
                textAlign: textAlign,
                textCapitalization: caps,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13.5,
                  height: 1.4,
                  fontWeight: weight,
                  color: cs.onSurface,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: hint,
                  hintStyle: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                    color: cs.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 24,
            child: block.isRevised
                ? Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '*',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: revisionColor,
                      ),
                    ),
                  )
                : (isFocused && onDelete != null
                    ? GestureDetector(
                        onTap: onDelete,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Icon(
                            Icons.close,
                            size: 14,
                            color: cs.onSurface.withValues(alpha: 0.4),
                          ),
                        ),
                      )
                    : null),
          ),
        ],
      ),
    );
  }
}

class _ElementButton extends StatelessWidget {
  const _ElementButton({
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
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? cs.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: selected ? cs.primary : cs.outline,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: selected ? cs.onPrimary : cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
