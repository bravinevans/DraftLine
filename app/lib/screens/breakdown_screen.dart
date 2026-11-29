import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import 'package:share_plus/share_plus.dart';

class BreakdownScreen extends StatefulWidget {
  const BreakdownScreen({
    super.key,
    required this.script,
  });

  final Screenplay script;

  @override
  State<BreakdownScreen> createState() => _BreakdownScreenState();
}

class _BreakdownScreenState extends State<BreakdownScreen> {
  late Screenplay _script;
  late List<SceneCard> _scenes;
  String? _selectedSceneId;

  @override
  void initState() {
    super.initState();
    _script = widget.script;
    _scenes = HollywoodPaginator.buildSceneCards(
      blocks: _script.blocks,
      existingMeta: _script.sceneMeta,
    );
    if (_scenes.isNotEmpty) {
      _selectedSceneId = _scenes.first.sceneBlockId;
    }
  }

  List<BreakdownTag> get _visibleTags {
    if (_selectedSceneId == null) return _script.breakdownTags;
    return _script.breakdownTags
        .where((t) => t.sceneBlockId == _selectedSceneId)
        .toList();
  }

  Future<void> _addTagDialog() async {
    if (_selectedSceneId == null) return;
    final labelCtrl = TextEditingController();
    var category = BreakdownCategory.props;

    final created = await showDialog<BreakdownTag>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Tag Production Element'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<BreakdownCategory>(
                    initialValue: category,
                    decoration: const InputDecoration(
                      labelText: 'Department Category',
                      border: OutlineInputBorder(),
                    ),
                    items: BreakdownCategory.values.map((c) {
                      return DropdownMenuItem(
                        value: c,
                        child: Text(c.displayName),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Element Name',
                      hintText: 'e.g. Worn leather briefcase',
                      border: OutlineInputBorder(),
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
                    final text = labelCtrl.text.trim();
                    if (text.isEmpty) return;
                    Navigator.pop(
                      ctx,
                      BreakdownTag(
                        id: 'tag_${DateTime.now().microsecondsSinceEpoch}',
                        sceneBlockId: _selectedSceneId!,
                        category: category,
                        label: text,
                      ),
                    );
                  },
                  child: const Text('Add Tag'),
                ),
              ],
            );
          },
        );
      },
    );

    if (created != null) {
      setState(() {
        _script = _script.copyWith(
          breakdownTags: [..._script.breakdownTags, created],
          updatedAt: DateTime.now(),
        );
      });
    }
    labelCtrl.dispose();
  }

  void _removeTag(String tagId) {
    setState(() {
      _script = _script.copyWith(
        breakdownTags:
            _script.breakdownTags.where((t) => t.id != tagId).toList(),
        updatedAt: DateTime.now(),
      );
    });
  }

  Future<void> _shareSummary() async {
    final buf = StringBuffer();
    buf.writeln('SCRIPT BREAKDOWN — ${_script.title}');
    buf.writeln('=' * 40);
    for (final scene in _scenes) {
      buf.writeln('\n${scene.sceneNumber}. ${scene.heading} (${scene.formattedEighths})');
      final tags = _script.breakdownTags
          .where((t) => t.sceneBlockId == scene.sceneBlockId)
          .toList();
      if (tags.isEmpty) {
        buf.writeln('  (No elements tagged)');
      } else {
        for (final t in tags) {
          buf.writeln('  - [${t.category.displayName}] ${t.label}');
        }
      }
    }
    await SharePlus.instance.share(
      ShareParams(
        text: buf.toString(),
        subject: '${_script.title} — Script Breakdown Sheet',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tags = _visibleTags;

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
          title: const Text(
            'Script Breakdown',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              tooltip: 'Share Breakdown Sheet',
              icon: const Icon(Icons.ios_share, size: 20),
              onPressed: _shareSummary,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _selectedSceneId == null ? null : _addTagDialog,
          icon: const Icon(Icons.add),
          label: const Text(
            'Tag Element',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: _scenes.isEmpty
            ? const Center(
                child: Text('Add at least one Scene Heading to tag elements.'),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _selectedSceneId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Active Scene',
                      border: OutlineInputBorder(),
                    ),
                    items: _scenes.map((s) {
                      return DropdownMenuItem(
                        value: s.sceneBlockId,
                        child: Text(
                          '${s.sceneNumber}. ${s.heading} (${s.formattedEighths})',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedSceneId = v),
                  ),
                  const SizedBox(height: 18),
                  ...BreakdownCategory.values.map((category) {
                    final catTags =
                        tags.where((t) => t.category == category).toList();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        border: Border.all(color: cs.outline),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.displayName,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (catTags.isEmpty)
                            Text(
                              'None tagged',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurface.withValues(alpha: 0.45),
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: catTags.map((tag) {
                                return Chip(
                                  label: Text(
                                    tag.label,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onDeleted: () => _removeTag(tag.id),
                                  visualDensity: VisualDensity.compact,
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
      ),
    );
  }
}
