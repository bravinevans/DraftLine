import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import '../services/monetization_service.dart';
import 'bible_screen.dart';
import 'export_screen.dart';

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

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
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();

  late Screenplay _script;
  late List<ScriptBlock> _blocks;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};

  final ValueNotifier<String?> _focusedIdNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<bool> _savingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String> _pageStatsNotifier = ValueNotifier<String>('1/8 pg');

  final List<List<ScriptBlock>> _undoStack = [];
  bool _focusMode = false;
  final List<List<ScriptBlock>> _redoStack = [];
  Timer? _debounce;

  static const List<String> _sceneChips = [
    'INT. ',
    'EXT. ',
    'INT./EXT. ',
    ' - DAY',
    ' - NIGHT',
    ' - CONTINUOUS',
  ];

  static const List<String> _characterChips = [
    '(V.O.)',
    '(O.S.)',
    "(CONT'D)",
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
    _focusedIdNotifier.value = _blocks.first.id;
    _recomputePageStats();
  }

  void _registerBlock(ScriptBlock block) {
    final initialText = _requiresUppercase(block.type)
        ? block.text.toUpperCase()
        : block.text;
    _controllers[block.id] = TextEditingController(text: initialText);
    final node = FocusNode();
    node.addListener(() {
      if (node.hasFocus && mounted && _focusedIdNotifier.value != block.id) {
        _focusedIdNotifier.value = block.id;
      }
    });
    _focusNodes[block.id] = node;
  }

  /// Safely dispose removed controllers/focus nodes after the current frame finishes
  /// so active TextFields never hit `_dependents.isEmpty` or disposed-controller assertions.
  void _disposeControllersSafely(
    List<TextEditingController> ctrls,
    List<FocusNode> nodes,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in ctrls) {
        c.dispose();
      }
      for (final n in nodes) {
        n.dispose();
      }
    });
  }

  bool _requiresUppercase(BlockType type) {
    return type == BlockType.sceneHeading ||
        type == BlockType.character ||
        type == BlockType.transition;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController.dispose();
    _focusedIdNotifier.dispose();
    _savingNotifier.dispose();
    _pageStatsNotifier.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  ScriptBlock? get _activeBlock {
    final id = _focusedIdNotifier.value;
    if (id == null) return null;
    for (final b in _blocks) {
      if (b.id == id) return b;
    }
    return null;
  }

  void _pushUndoSnapshot() {
    final snapshot = _blocks
        .map((b) => b.copyWith(text: _controllers[b.id]?.text ?? b.text))
        .toList();
    _undoStack.add(snapshot);
    if (_undoStack.length > 50) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final currentSnapshot = _blocks
        .map((b) => b.copyWith(text: _controllers[b.id]?.text ?? b.text))
        .toList();
    _redoStack.add(currentSnapshot);
    final previous = _undoStack.removeLast();
    _restoreSnapshot(previous);
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    final currentSnapshot = _blocks
        .map((b) => b.copyWith(text: _controllers[b.id]?.text ?? b.text))
        .toList();
    _undoStack.add(currentSnapshot);
    final next = _redoStack.removeLast();
    _restoreSnapshot(next);
  }

  void _restoreSnapshot(List<ScriptBlock> snapshot) {
    final nextIds = snapshot.map((b) => b.id).toSet();
    final staleCtrls = <TextEditingController>[];
    final staleNodes = <FocusNode>[];

    setState(() {
      final staleIds =
          _controllers.keys.where((id) => !nextIds.contains(id)).toList();
      for (final id in staleIds) {
        final c = _controllers.remove(id);
        final n = _focusNodes.remove(id);
        if (c != null) staleCtrls.add(c);
        if (n != null) staleNodes.add(n);
      }

      _blocks = List<ScriptBlock>.from(snapshot);
      for (final b in _blocks) {
        if (!_controllers.containsKey(b.id)) {
          _registerBlock(b);
        } else {
          final ctrl = _controllers[b.id]!;
          if (ctrl.text != b.text) {
            ctrl.value = TextEditingValue(
              text: b.text,
              selection: TextSelection.collapsed(offset: b.text.length),
            );
          }
        }
      }
      if (_blocks.isNotEmpty &&
          !_blocks.any((b) => b.id == _focusedIdNotifier.value)) {
        _focusedIdNotifier.value = _blocks.first.id;
      }
    });

    _disposeControllersSafely(staleCtrls, staleNodes);
    _recomputePageStats();
    _scheduleSave();
  }

  void _recomputePageStats() {
    final pagination = HollywoodPaginator.paginate(_blocks);
    _pageStatsNotifier.value = pagination.formattedPageCount;
  }

  void _scheduleSave() {
    _savingNotifier.value = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final updated = _syncScriptFromBlocks();
      _recomputePageStats();
      await widget.onSave(updated);
      if (mounted) _savingNotifier.value = false;
    });
  }

  List<ScriptBlock> _normalizeBlocksForSceneLocking(
    List<ScriptBlock> source, {
    required bool locked,
    bool syncControllerText = false,
  }) {
    var sceneNum = 0;
    var lastLockedBase = '0';
    var subIndex = 0;
    final usedNumbers = <String>{};

    if (locked) {
      for (final b in source) {
        if (b.type == BlockType.sceneHeading) {
          final existing = b.sceneNumber?.trim() ?? '';
          if (existing.isNotEmpty) usedNumbers.add(existing);
        }
      }
    }

    final normalized = <ScriptBlock>[];
    for (final b in source) {
      final rawText =
          syncControllerText ? (_controllers[b.id]?.text ?? b.text) : b.text;
      final text = _requiresUppercase(b.type) ? rawText.toUpperCase() : rawText;
      if (b.type == BlockType.sceneHeading) {
        sceneNum++;
        if (locked) {
          final existing = b.sceneNumber?.trim() ?? '';
          if (existing.isNotEmpty) {
            lastLockedBase = existing.replaceAll(RegExp(r'[A-Z]+$'), '');
            subIndex = 0;
            normalized.add(b.copyWith(text: text, sceneNumber: existing));
          } else {
            final base = lastLockedBase == '0' ? '1' : lastLockedBase;
            String abNum;
            do {
              subIndex++;
              final suffix = String.fromCharCode(64 + subIndex.clamp(1, 26));
              abNum = '$base$suffix';
            } while (usedNumbers.contains(abNum));
            usedNumbers.add(abNum);
            normalized.add(b.copyWith(text: text, sceneNumber: abNum));
          }
        } else {
          normalized.add(b.copyWith(text: text, sceneNumber: '$sceneNum'));
        }
      } else {
        normalized.add(b.copyWith(text: text, clearSceneNumber: true));
      }
    }
    return normalized;
  }

  void _recomputeSceneNumbersInPlace() {
    _blocks = _normalizeBlocksForSceneLocking(
      _blocks,
      locked: _script.scenesLocked,
    );
  }

  Screenplay _syncScriptFromBlocks() {
    final normalized = _normalizeBlocksForSceneLocking(
      _blocks,
      locked: _script.scenesLocked,
      syncControllerText: true,
    );
    _blocks = normalized;
    _script = _script.copyWith(
      blocks: _blocks,
      updatedAt: DateTime.now(),
    );
    return _script;
  }

  void _onBlockChanged(int index, String value) {
    final block = _blocks[index];

    if (value.contains('\n')) {
      final cleaned = value.replaceAll('\n', '');
      _controllers[block.id]?.text = cleaned;
      _controllers[block.id]?.selection =
          TextSelection.collapsed(offset: cleaned.length);

      if (cleaned.trim().isEmpty &&
          (block.type == BlockType.character ||
              block.type == BlockType.dialogue ||
              block.type == BlockType.parenthetical)) {
        _pushUndoSnapshot();
        setState(() {
          _updateBlockAt(index, text: '', type: BlockType.action);
        });
        return;
      }

      _updateBlockAt(index, text: cleaned);
      _insertSmartNextBlock(index);
      return;
    }

    if (block.type == BlockType.action) {
      final upperTrim = value.trimLeft().toUpperCase();
      if (upperTrim.startsWith('INT. ') ||
          upperTrim.startsWith('EXT. ') ||
          upperTrim.startsWith('INT./EXT. ')) {
        _pushUndoSnapshot();
        setState(() {
          _updateBlockAt(index, text: value.toUpperCase(), type: BlockType.sceneHeading);
        _recomputeSceneNumbersInPlace();
        });
        return;
      }
      if (upperTrim.endsWith(' TO:') && value == value.toUpperCase() && upperTrim.length >= 6) {
        _pushUndoSnapshot();
        setState(() {
          _updateBlockAt(index, text: value.toUpperCase(), type: BlockType.transition);
        });
        return;
      }
    }

    _updateBlockAt(index, text: value);
  }

  void _updateBlockAt(int index, {String? text, BlockType? type}) {
    final current = _blocks[index];
    final targetType = type ?? current.type;
    var nextText = text ?? current.text;
    if (_requiresUppercase(targetType)) {
      nextText = nextText.toUpperCase();
      final ctrl = _controllers[current.id];
      if (ctrl != null && ctrl.text != nextText) {
        final offset = ctrl.selection.baseOffset.clamp(0, nextText.length);
        ctrl.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: offset),
        );
      }
    }

    final activeRev = _script.activeRevision;
    final markRevision = activeRev != RevisionColor.white;
    _blocks[index] = current.copyWith(
      text: nextText,
      type: targetType,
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
      BlockType.dialogue => BlockType.character,
      BlockType.transition => BlockType.sceneHeading,
    };
  }

  void _insertSmartNextBlock(int index) {
    _pushUndoSnapshot();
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
      _recomputeSceneNumbersInPlace();
      _focusedIdNotifier.value = newBlock.id;
    });
    _scheduleSave();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNodes[newBlock.id]?.requestFocus();
    });
  }

  void _setFocusedBlockType(BlockType newType) {
    final idx = _blocks.indexWhere((b) => b.id == _focusedIdNotifier.value);
    if (idx == -1) return;
    _pushUndoSnapshot();
    setState(() {
      _updateBlockAt(idx, type: newType);
      _recomputeSceneNumbersInPlace();
    });
  }

  void _deleteBlock(int index) {
    if (_blocks.length <= 1) return;
    _pushUndoSnapshot();
    final removed = _blocks[index];
    final prevIndex = (index - 1).clamp(0, _blocks.length - 2);
    final removedCtrl = _controllers.remove(removed.id);
    final removedNode = _focusNodes.remove(removed.id);

    setState(() {
      _blocks.removeAt(index);
      _recomputeSceneNumbersInPlace();
      _focusedIdNotifier.value = _blocks[prevIndex].id;
    });

    _disposeControllersSafely(
      [if (removedCtrl != null) removedCtrl],
      [if (removedNode != null) removedNode],
    );
    _scheduleSave();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNodes[_focusedIdNotifier.value]?.requestFocus();
    });
  }

  void _insertSuggestion(String snippet) {
    final active = _activeBlock;
    if (active == null) return;
    final ctrl = _controllers[active.id];
    if (ctrl == null) return;

    _pushUndoSnapshot();
    final String nextText;
    if (active.type == BlockType.character) {
      if (snippet.startsWith('(')) {
        final base = ctrl.text
            .replaceAll(RegExp(r"\s*\((V\.O\.|O\.S\.|O\.C\.|CONT'D)\)\s*$"), '')
            .trim();
        nextText = base.isEmpty ? snippet : '$base $snippet';
      } else {
        nextText = snippet.toUpperCase();
      }
    } else {
      final cur = ctrl.text;
      if (cur.isEmpty || cur.endsWith(' ') || snippet.startsWith(' ')) {
        nextText = '$cur$snippet'.toUpperCase();
      } else {
        nextText = '$cur $snippet'.toUpperCase();
      }
    }

    ctrl.text = nextText;
    ctrl.selection = TextSelection.collapsed(offset: nextText.length);
    final idx = _blocks.indexWhere((b) => b.id == active.id);
    if (idx != -1) {
      _updateBlockAt(idx, text: nextText);
    }
  }

  Future<void> _showSmartPasteDialog() async {
    if (!widget.monetization.isPro) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Smart Auto-Format Paste is a DraftLine Pro feature.'),
        ),
      );
      return;
    }
    final pasteCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Smart Auto-Format Paste'),
        content: TextField(
          controller: pasteCtrl,
          maxLines: 8,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Paste raw scene text from Notes, WhatsApp, or Docs...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final raw = pasteCtrl.text.trim();
              if (raw.isEmpty) return;
              final parsed = FountainCodec.decode(raw, id: 'tmp_paste');
              if (parsed.blocks.isNotEmpty) {
                _pushUndoSnapshot();
                final now = DateTime.now().microsecondsSinceEpoch;
                final stamped = <ScriptBlock>[];
                for (var i = 0; i < parsed.blocks.length; i++) {
                  final b = parsed.blocks[i].copyWith(id: 'blk_p_${now}_$i');
                  _registerBlock(b);
                  stamped.add(b);
                }
                setState(() {
                  _blocks.addAll(stamped);
                  _focusedIdNotifier.value = stamped.last.id;
                });
                _scheduleSave();
              }
              Navigator.pop(ctx);
            },
            child: const Text('Auto-Format & Insert'),
          ),
        ],
      ),
    );
    _disposeControllersSafely([pasteCtrl], const []);
  }

  Future<void> _showFindReplaceDialog() async {
    final findCtrl = TextEditingController();
    final replaceCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Find & Replace'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: findCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Find text',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: replaceCtrl,
              decoration: const InputDecoration(
                labelText: 'Replace with',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final query = findCtrl.text;
              if (query.isEmpty) return;
              _pushUndoSnapshot();
              var count = 0;
              for (var i = 0; i < _blocks.length; i++) {
                final b = _blocks[i];
                final currentText = _controllers[b.id]?.text ?? b.text;
                if (currentText.contains(query)) {
                  count++;
                  final updated = currentText.replaceAll(query, replaceCtrl.text);
                  _controllers[b.id]?.text = updated;
                  _updateBlockAt(i, text: updated);
                }
              }
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Updated $count block(s).')),
                );
              }
            },
            child: const Text('Replace All'),
          ),
        ],
      ),
    );
    _disposeControllersSafely([findCtrl, replaceCtrl], const []);
  }

  Future<void> _showSnapshotsSheet() async {
    if (!widget.monetization.isPro) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Draft Snapshots (Version History) is a DraftLine Pro feature.'),
        ),
      );
      return;
    }

    final synced = _syncScriptFromBlocks();
    final labelCtrl = TextEditingController(
      text: 'Draft v${synced.snapshots.length + 1}',
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final snapshots = _script.snapshots;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  16 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DRAFT SNAPSHOTS (VERSION HISTORY)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: labelCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Snapshot label',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () async {
                            final current = _syncScriptFromBlocks();
                            final snap = ScriptSnapshot(
                              id: 'snap_${DateTime.now().microsecondsSinceEpoch}',
                              label: labelCtrl.text.trim().isEmpty
                                  ? 'Snapshot ${current.snapshots.length + 1}'
                                  : labelCtrl.text.trim(),
                              createdAt: DateTime.now(),
                              blocks: List<ScriptBlock>.from(current.blocks),
                            );
                            final updated = current.copyWith(
                              snapshots: [snap, ...current.snapshots],
                            );
                            setState(() => _script = updated);
                            setSheetState(() {});
                            await widget.onSave(updated);
                          },
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (snapshots.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'No snapshots saved yet. Save one before major scene rewrites.',
                          style: TextStyle(fontSize: 12),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: snapshots.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final s = snapshots[idx];
                            final timeStr =
                                '${s.createdAt.hour.toString().padLeft(2, '0')}:${s.createdAt.minute.toString().padLeft(2, '0')}';
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                s.label,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                '${s.blocks.length} blocks • Saved at $timeStr',
                              ),
                              trailing: OutlinedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _pushUndoSnapshot();
                                  _restoreSnapshot(s.blocks);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Restored "${s.label}".'),
                                    ),
                                  );
                                },
                                child: const Text('Restore'),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    _disposeControllersSafely([labelCtrl], const []);
  }

  Future<void> _quickTagActiveBlockToBreakdown() async {
    final active = _activeBlock;
    if (active == null) return;
    final activeIdx = _blocks.indexOf(active);

    String? sceneBlockId;
    for (var i = activeIdx; i >= 0; i--) {
      if (_blocks[i].type == BlockType.sceneHeading) {
        sceneBlockId = _blocks[i].id;
        break;
      }
    }
    if (sceneBlockId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a Scene Heading above this line first.')),
      );
      return;
    }

    final ctrl = _controllers[active.id];
    final selectedText = (ctrl != null &&
            ctrl.selection.isValid &&
            !ctrl.selection.isCollapsed)
        ? ctrl.text.substring(ctrl.selection.start, ctrl.selection.end).trim()
        : (ctrl?.text.trim() ?? active.text.trim());

    final labelCtrl = TextEditingController(text: selectedText);
    var category = BreakdownCategory.props;

    final tag = await showDialog<BreakdownTag>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('Tag to Script Breakdown'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<BreakdownCategory>(
                initialValue: category,
                decoration: const InputDecoration(
                  labelText: 'Department',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: BreakdownCategory.values
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.displayName)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => category = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Element',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (labelCtrl.text.trim().isEmpty) return;
                Navigator.pop(
                  ctx,
                  BreakdownTag(
                    id: 'tag_${DateTime.now().microsecondsSinceEpoch}',
                    sceneBlockId: sceneBlockId!,
                    category: category,
                    label: labelCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Tag'),
            ),
          ],
        ),
      ),
    );

    if (tag != null) {
      _script = _script.copyWith(
        breakdownTags: [..._script.breakdownTags, tag],
        updatedAt: DateTime.now(),
      );
      await widget.onSave(_script);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tagged "${tag.label}" under ${tag.category.displayName}.')),
        );
      }
    }
    _disposeControllersSafely([labelCtrl], const []);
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
                  'Edits made in an active revision color are marked with a right-margin asterisk (*).',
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

  void _jumpToBlock(int index) {
    Navigator.pop(context);
    final target = _blocks[index];
    _focusedIdNotifier.value = target.id;
    _focusNodes[target.id]?.requestFocus();
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        (index * 56.0).clamp(0.0, _scrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final sceneHeadings = <(int, ScriptBlock)>[];
    for (var i = 0; i < _blocks.length; i++) {
      if (_blocks[i].type == BlockType.sceneHeading) {
        sceneHeadings.add((i, _blocks[i]));
      }
    }

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _debounce?.cancel();
          unawaited(widget.onSave(_syncScriptFromBlocks()));
        }
      },
      child: Scaffold(
      key: _scaffoldKey,
      backgroundColor: cs.surface,
      endDrawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'SCENE NAVIGATOR (${sceneHeadings.length})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              Divider(height: 1, color: cs.outline),
              Expanded(
                child: sceneHeadings.isEmpty
                    ? const Center(child: Text('No scene headings yet.'))
                    : ListView.separated(
                        itemCount: sceneHeadings.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: cs.outline),
                        itemBuilder: (_, idx) {
                          final (blockIndex, sceneBlock) = sceneHeadings[idx];
                          return ListTile(
                            dense: true,
                            title: Text(
                              '${(sceneBlock.sceneNumber?.isNotEmpty ?? false) ? sceneBlock.sceneNumber! : '${idx + 1}'}. ${sceneBlock.text.isEmpty ? 'UNTITLED SCENE' : sceneBlock.text}',
                              style: const TextStyle(
                                fontFamily: 'CourierPrime',
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                            onTap: () => _jumpToBlock(blockIndex),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: ValueListenableBuilder<String>(
          valueListenable: _pageStatsNotifier,
          builder: (context, stats, _) {
            return ValueListenableBuilder<bool>(
              valueListenable: _savingNotifier,
              builder: (context, isSaving, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _script.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      '$stats • ${isSaving ? 'Saving...' : 'Saved'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: cs.onSurface.withValues(alpha: 0.58),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
        actions: [
          if (_focusMode)
            IconButton(
              tooltip: 'Exit Focus Mode',
              icon: const Icon(Icons.fullscreen_exit, size: 20),
              onPressed: () => setState(() => _focusMode = false),
            ),
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo, size: 19),
            onPressed: _undoStack.isEmpty ? null : _undo,
          ),
          IconButton(
            tooltip: 'Redo',
            icon: const Icon(Icons.redo, size: 19),
            onPressed: _redoStack.isEmpty ? null : _redo,
          ),
          if (!_focusMode) ...[
            IconButton(
              tooltip: 'Scene Navigator',
              icon: const Icon(Icons.bookmark_border, size: 19),
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            ),
            IconButton(
              tooltip: 'Export PDF / Fountain / FDX',
              icon: const Icon(Icons.ios_share, size: 19),
              onPressed: () async {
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
              },
            ),
          ],
          PopupMenuButton<String>(
            onSelected: (val) async {
              if (val == 'focus_mode') {
                setState(() => _focusMode = !_focusMode);
              } else if (val == 'scenes') {
                _scaffoldKey.currentState?.openEndDrawer();
              } else if (val == 'corkboard' && widget.onOpenCorkboard != null) {
                final synced = _syncScriptFromBlocks();
                final updated = await widget.onOpenCorkboard!(synced);
                if (updated != null && mounted) {
                  _restoreSnapshot(updated.blocks);
                }
              } else if (val == 'snapshots') {
                await _showSnapshotsSheet();
              } else if (val == 'bible') {
                final synced = _syncScriptFromBlocks();
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(builder: (_) => BibleScreen(script: synced)),
                );
              } else if (val == 'smart_paste') {
                await _showSmartPasteDialog();
              } else if (val == 'lock_scenes') {
                final nextLocked = !_script.scenesLocked;
                if (nextLocked && !widget.monetization.isPro) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Scene Locking (A/B numbering) is a DraftLine Pro feature.'),
                    ),
                  );
                  return;
                }
                if (nextLocked) {
                  _blocks = _normalizeBlocksForSceneLocking(
                    _blocks,
                    locked: false,
                    syncControllerText: true,
                  );
                }
                setState(() {
                  _script = _script.copyWith(scenesLocked: nextLocked);
                  _recomputeSceneNumbersInPlace();
                });
                final synced = _syncScriptFromBlocks();
                setState(() {
                  _script = synced.copyWith(scenesLocked: nextLocked);
                });
                final messenger = ScaffoldMessenger.of(context);
                await widget.onSave(_script);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      nextLocked
                          ? 'Scene numbers locked (new scenes use A/B numbering).'
                          : 'Scene numbers unlocked and renumbered.',
                    ),
                  ),
                );
              } else if (val == 'find') {
                await _showFindReplaceDialog();
              } else if (val == 'tag') {
                await _quickTagActiveBlockToBreakdown();
              } else if (val == 'breakdown' && widget.onOpenBreakdown != null) {
                final synced = _syncScriptFromBlocks();
                final updated = await widget.onOpenBreakdown!(synced);
                if (updated != null && mounted) {
                  setState(() => _script = updated);
                }
              } else if (val == 'revision') {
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
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'focus_mode',
                child: Text(_focusMode ? 'Exit Focus Mode' : 'Focus Mode'),
              ),
              const PopupMenuItem(value: 'scenes', child: Text('Scene Navigator')),
              if (widget.onOpenCorkboard != null)
                const PopupMenuItem(value: 'corkboard', child: Text('Beat Board')),
              const PopupMenuItem(value: 'snapshots', child: Text('Draft Snapshots (Pro)')),
              const PopupMenuItem(value: 'bible', child: Text('Characters & Locations')),
              const PopupMenuItem(value: 'smart_paste', child: Text('Smart Auto-Format Paste (Pro)')),
              PopupMenuItem(
                value: 'lock_scenes',
                child: Text(
                  _script.scenesLocked
                      ? 'Unlock Scene Numbers'
                      : 'Lock Scene Numbers A/B (Pro)',
                ),
              ),
              const PopupMenuItem(value: 'find', child: Text('Find & Replace')),
              const PopupMenuItem(value: 'tag', child: Text('Tag Line to Breakdown')),
              const PopupMenuItem(value: 'breakdown', child: Text('Breakdown Report')),
              const PopupMenuItem(value: 'revision', child: Text('WGA Revision Mode')),
              const PopupMenuItem(value: 'export', child: Text('Export PDF / Fountain / FDX')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Divider(height: 1, color: cs.outline.withValues(alpha: 0.7)),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 56),
              itemCount: _blocks.length + 1,
              itemBuilder: (context, index) {
                if (index == _blocks.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: OutlinedButton.icon(
                      onPressed: () => _insertSmartNextBlock(_blocks.length - 1),
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text(
                        'New Line / Next Element',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  );
                }

                final block = _blocks[index];
                final ctrl = _controllers[block.id];
                final node = _focusNodes[block.id];
                if (ctrl == null || node == null) {
                  return const SizedBox.shrink();
                }
                return ValueListenableBuilder<String?>(
                  valueListenable: _focusedIdNotifier,
                  builder: (context, focusedId, _) {
                    return _ScreenplayBlockRow(
                      key: ValueKey(block.id),
                      block: block,
                      controller: ctrl,
                      focusNode: node,
                      isFocused: block.id == focusedId,
                      showSceneNumbers: _script.scenesLocked,
                      enforceUppercase: _requiresUppercase(block.type),
                      revisionColor: _revisionIndicatorColor(
                        block.revision,
                        cs.primary,
                      ),
                      onChanged: (val) => _onBlockChanged(index, val),
                      onDelete: _blocks.length > 1
                          ? () => _deleteBlock(index)
                          : null,
                    );
                  },
                );
              },
            ),
          ),
          if (keyboardOpen)
            ValueListenableBuilder<String?>(
              valueListenable: _focusedIdNotifier,
              builder: (context, _, __) {
                final active = _activeBlock;
                final characters = _script.uniqueCharacters;
                final List<String> suggestions;
                if (active?.type == BlockType.character) {
                  suggestions = [...characters, ..._characterChips];
                } else if (active?.type == BlockType.sceneHeading) {
                  suggestions = _sceneChips;
                } else {
                  suggestions = const [];
                }

                if (suggestions.isEmpty) return const SizedBox.shrink();
                return Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    border: Border(top: BorderSide(color: cs.outline)),
                  ),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    itemCount: suggestions.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      return ActionChip(
                        label: Text(
                          suggestions[i],
                          style: const TextStyle(
                            fontFamily: 'CourierPrime',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _insertSuggestion(suggestions[i]),
                      );
                    },
                  ),
                );
              },
            ),
          SafeArea(
            top: false,
            child: ValueListenableBuilder<String?>(
              valueListenable: _focusedIdNotifier,
              builder: (context, _, __) {
                final active = _activeBlock;
                return Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: keyboardOpen ? 4 : 5,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    border: Border(
                      top: BorderSide(color: cs.outline.withValues(alpha: 0.7)),
                    ),
                  ),
                  child: Row(
                    children: [
                      _ElementButton(
                        icon: Icons.movie_creation_outlined,
                        label: 'SCENE',
                        compact: keyboardOpen,
                        selected: active?.type == BlockType.sceneHeading,
                        onTap: () => _setFocusedBlockType(BlockType.sceneHeading),
                      ),
                      _ElementButton(
                        icon: Icons.notes,
                        label: 'ACTION',
                        compact: keyboardOpen,
                        selected: active?.type == BlockType.action,
                        onTap: () => _setFocusedBlockType(BlockType.action),
                      ),
                      _ElementButton(
                        icon: Icons.person_outline,
                        label: 'CHAR',
                        compact: keyboardOpen,
                        selected: active?.type == BlockType.character,
                        onTap: () => _setFocusedBlockType(BlockType.character),
                      ),
                      _ElementButton(
                        icon: Icons.format_quote_outlined,
                        label: 'PAR',
                        compact: keyboardOpen,
                        selected: active?.type == BlockType.parenthetical,
                        onTap: () => _setFocusedBlockType(BlockType.parenthetical),
                      ),
                      _ElementButton(
                        icon: Icons.chat_bubble_outline,
                        label: 'DIAL',
                        compact: keyboardOpen,
                        selected: active?.type == BlockType.dialogue,
                        onTap: () => _setFocusedBlockType(BlockType.dialogue),
                      ),
                      _ElementButton(
                        icon: Icons.keyboard_tab,
                        label: 'TRANS',
                        compact: keyboardOpen,
                        selected: active?.type == BlockType.transition,
                        onTap: () => _setFocusedBlockType(BlockType.transition),
                      ),
                    ],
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

class _ScreenplayBlockRow extends StatelessWidget {
  const _ScreenplayBlockRow({
    super.key,
    required this.block,
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.showSceneNumbers,
    required this.enforceUppercase,
    required this.revisionColor,
    required this.onChanged,
    this.onDelete,
  });

  final ScriptBlock block;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final bool showSceneNumbers;
  final bool enforceUppercase;
  final Color revisionColor;
  final ValueChanged<String> onChanged;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;

    final EdgeInsets margin;
    final TextAlign textAlign;
    final FontWeight weight;
    final TextCapitalization caps;
    final String hint;

    switch (block.type) {
      case BlockType.sceneHeading:
        margin = const EdgeInsets.only(top: 18, bottom: 6);
        textAlign = TextAlign.left;
        weight = FontWeight.w700;
        caps = TextCapitalization.characters;
        hint = 'INT. LOCATION - DAY';
      case BlockType.action:
        margin = const EdgeInsets.symmetric(vertical: 5);
        textAlign = TextAlign.left;
        weight = FontWeight.w400;
        caps = TextCapitalization.sentences;
        hint = 'Describe what happens on screen...';
      case BlockType.character:
        margin = EdgeInsets.only(top: 14, left: width * 0.24, right: width * 0.06);
        textAlign = TextAlign.left;
        weight = FontWeight.w700;
        caps = TextCapitalization.characters;
        hint = 'CHARACTER';
      case BlockType.parenthetical:
        margin = EdgeInsets.only(left: width * 0.14, right: width * 0.12);
        textAlign = TextAlign.left;
        weight = FontWeight.w400;
        caps = TextCapitalization.none;
        hint = '(beat)';
      case BlockType.dialogue:
        margin = EdgeInsets.only(left: width * 0.06, right: width * 0.06, bottom: 6);
        textAlign = TextAlign.left;
        weight = FontWeight.w400;
        caps = TextCapitalization.sentences;
        hint = 'Dialogue...';
      case BlockType.transition:
        margin = const EdgeInsets.only(top: 12, bottom: 6);
        textAlign = TextAlign.right;
        weight = FontWeight.w700;
        caps = TextCapitalization.characters;
        hint = 'CUT TO:';
    }

    final sceneNum = block.sceneNumber?.trim() ?? '';
    final renderSceneNum = showSceneNumbers &&
        block.type == BlockType.sceneHeading &&
        sceneNum.isNotEmpty;

    return Padding(
      padding: margin,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (renderSceneNum)
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: cs.outlineVariant, width: 1),
                ),
                child: Text(
                  sceneNum,
                  style: TextStyle(
                    fontFamily: 'CourierPrime',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.primary,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(left: 7, right: 4, top: 2, bottom: 2),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    width: 2,
                    color: isFocused ? cs.primary : Colors.transparent,
                  ),
                ),
              ),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                maxLines: null,
                textInputAction: TextInputAction.newline,
                textAlign: textAlign,
                textCapitalization: caps,
                inputFormatters:
                    enforceUppercase ? [_UpperCaseTextFormatter()] : null,
                style: TextStyle(
                  fontFamily: 'CourierPrime',
                  fontSize: 14.5,
                  height: 1.48,
                  fontWeight: weight,
                  color: cs.onSurface,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: hint,
                  hintStyle: TextStyle(
                    fontFamily: 'CourierPrime',
                    fontSize: 14.5,
                    color: cs.onSurface.withValues(alpha: 0.28),
                  ),
                ),
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 20,
            child: block.isRevised
                ? Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '*',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: 'CourierPrime',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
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
                            color: cs.onSurface.withValues(alpha: 0.38),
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
    required this.icon,
    required this.label,
    required this.compact,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool compact;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = selected
        ? cs.onPrimary
        : cs.onSurface.withValues(alpha: 0.72);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: EdgeInsets.symmetric(vertical: compact ? 6 : 7),
          decoration: BoxDecoration(
            color: selected ? cs.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact) ...[
                Icon(icon, size: 17, color: fg),
                const SizedBox(height: 3),
              ],
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  letterSpacing: 0.35,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
