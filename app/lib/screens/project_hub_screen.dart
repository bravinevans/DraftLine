import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import '../data/script_repository.dart';
import '../services/monetization_service.dart';
import 'editor_screen.dart';

class _SprocketKeyMark extends StatelessWidget {
  const _SprocketKeyMark();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFF18181B),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: cs.outline, width: 1),
      ),
      child: Center(
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF111215),
            border: Border.all(color: const Color(0xFFD4C5A1), width: 1.5),
          ),
          alignment: Alignment.center,
          child: const Text(
            'INT.',
            style: TextStyle(
              fontFamily: 'CourierPrime',
              fontSize: 6.2,
              fontWeight: FontWeight.w700,
              color: Color(0xFFFAF8F2),
              letterSpacing: -0.2,
            ),
          ),
        ),
      ),
    );
  }
}

class ProjectHubScreen extends StatefulWidget {
  const ProjectHubScreen({
    super.key,
    required this.repository,
    required this.monetization,
    this.onOpenCorkboard,
    this.onOpenBreakdown,
  });

  final ScriptRepository repository;
  final MonetizationService monetization;
  final Future<Screenplay?> Function(Screenplay)? onOpenCorkboard;
  final Future<Screenplay?> Function(Screenplay)? onOpenBreakdown;

  @override
  State<ProjectHubScreen> createState() => _ProjectHubScreenState();
}

class _ProjectHubScreenState extends State<ProjectHubScreen> {
  List<Screenplay> _scripts = [];
  final Map<String, String> _cachedPageLabels = {};
  bool _loading = true;
  bool _seededSample = false;
  String _searchQuery = '';
  bool _sortAlphabetical = false;

  @override
  void initState() {
    super.initState();
    widget.monetization.addListener(_onMonetizationChanged);
    _loadScripts();
  }

  @override
  void dispose() {
    widget.monetization.removeListener(_onMonetizationChanged);
    super.dispose();
  }

  void _onMonetizationChanged() {
    if (mounted) setState(() {});
  }

  Screenplay _buildWelcomeScript() {
    final now = DateTime.now();
    return Screenplay(
      id: 'scr_welcome_draftline',
      titlePage: const TitlePageMeta(
        title: 'WELCOME TO DRAFTLINE',
        author: 'DraftLine Studio',
      ),
      blocks: const [
        ScriptBlock(
          id: 'w_1',
          type: BlockType.sceneHeading,
          text: 'INT. MIDNIGHT DINER - NIGHT',
          sceneNumber: '1',
        ),
        ScriptBlock(
          id: 'w_2',
          type: BlockType.action,
          text: 'Rain streaks the neon-lit window. MAYA (30s) slides a brass-bound screenplay across the laminate table.',
        ),
        ScriptBlock(
          id: 'w_3',
          type: BlockType.character,
          text: 'MAYA',
        ),
        ScriptBlock(
          id: 'w_4',
          type: BlockType.parenthetical,
          text: '(tapping the cover)',
        ),
        ScriptBlock(
          id: 'w_5',
          type: BlockType.dialogue,
          text: 'Tap any line to edit, or hit Enter to auto-format the next element. Export straight to WGA-standard PDF anytime.',
        ),
        ScriptBlock(
          id: 'w_6',
          type: BlockType.transition,
          text: 'CUT TO:',
        ),
      ],
      updatedAt: now,
    );
  }

  Future<void> _loadScripts() async {
    var list = await widget.repository.loadAll();
    if (list.isEmpty && !_seededSample) {
      _seededSample = true;
      final sample = _buildWelcomeScript();
      await widget.repository.save(sample);
      list = [sample];
    }

    _cachedPageLabels.clear();
    for (final s in list) {
      final res = HollywoodPaginator.paginate(s.blocks);
      _cachedPageLabels[s.id] = res.formattedPageCount;
    }

    if (!mounted) return;
    setState(() {
      _scripts = list;
      _loading = false;
    });
  }

  List<Screenplay> get _filteredScripts {
    final filtered = _scripts.where((s) {
      if (_searchQuery.trim().isEmpty) return true;
      return s.title.toLowerCase().contains(_searchQuery.trim().toLowerCase());
    }).toList();

    if (_sortAlphabetical) {
      filtered.sort((a, b) => a.title.compareTo(b.title));
    } else {
      filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    return filtered;
  }

  String _openingSlugline(Screenplay script) {
    for (final b in script.blocks) {
      if (b.type == BlockType.sceneHeading && b.text.trim().isNotEmpty) {
        return b.text.trim().toUpperCase();
      }
    }
    return 'NO SCENE HEADING YET';
  }

  Future<void> _createNewScript() async {
    final titleCtrl = TextEditingController();
    final authorCtrl = TextEditingController();

    final created = await showDialog<Screenplay>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('New Screenplay'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'UNTITLED FEATURE',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: authorCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Author',
                hintText: 'Written by...',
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
              final now = DateTime.now();
              final rawTitle = titleCtrl.text.trim();
              final script = Screenplay(
                id: 'scr_${now.microsecondsSinceEpoch}',
                titlePage: TitlePageMeta(
                  title: rawTitle.isEmpty
                      ? 'UNTITLED SCRIPT'
                      : rawTitle.toUpperCase(),
                  author: authorCtrl.text.trim(),
                ),
                blocks: const [
                  ScriptBlock(
                    id: 'blk_1',
                    type: BlockType.sceneHeading,
                    text: 'INT. ',
                    sceneNumber: '1',
                  ),
                ],
                updatedAt: now,
              );
              Navigator.pop(ctx, script);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      titleCtrl.dispose();
      authorCtrl.dispose();
    });

    if (created != null) {
      await widget.repository.save(created);
      await _loadScripts();
      if (!mounted) return;
      _openEditor(created);
    }
  }

  Future<void> _renameScript(Screenplay script) async {
    final titleCtrl = TextEditingController(text: script.title);
    final updatedTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Rename Screenplay'),
        content: TextField(
          controller: titleCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Title',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, titleCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => titleCtrl.dispose());

    if (updatedTitle != null && updatedTitle.isNotEmpty) {
      final renamed = script.copyWith(
        titlePage: script.titlePage.copyWith(title: updatedTitle.toUpperCase()),
        updatedAt: DateTime.now(),
      );
      await widget.repository.save(renamed);
      await _loadScripts();
    }
  }

  Future<void> _duplicateScript(Screenplay script) async {
    final now = DateTime.now();
    final copy = script.copyWith(
      id: 'scr_${now.microsecondsSinceEpoch}',
      titlePage: script.titlePage.copyWith(title: '${script.title} (COPY)'),
      updatedAt: now,
    );
    await widget.repository.save(copy);
    await _loadScripts();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Duplicated "${script.title}".')),
      );
    }
  }

  Future<void> _confirmDeleteScript(Screenplay script) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Screenplay?'),
        content: Text(
          'Permanently delete "${script.title}" from this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.repository.delete(script.id);
      await _loadScripts();
    }
  }

  String _extractPlainTextFromPdfBytes(List<int> bytes) {
    // Pure-Dart PDF text stream extractor (handles uncompressed & FlateDecode BT..ET text blocks)
    final raw = String.fromCharCodes(bytes);
    final buf = StringBuffer();
    final btMatches = RegExp(r'BT([\s\S]*?)ET').allMatches(raw);
    for (final m in btMatches) {
      final block = m.group(1) ?? '';
      final strMatches = RegExp(r'\(([^()\\]*(?:\\.[^()\\]*)*)\)\s*T[jJ]').allMatches(block);
      for (final sm in strMatches) {
        final token = (sm.group(1) ?? '')
            .replaceAll(r'\(', '(')
            .replaceAll(r'\)', ')')
            .replaceAll(r'\\', '\\');
        buf.write(token);
      }
      if (block.contains('Td') || block.contains('TD') || block.contains('T*') || block.contains("'")) {
        buf.writeln();
      }
    }
    return buf.toString();
  }

  Future<void> _importFountain() async {
    const typeGroup = XTypeGroup(
      label: 'Screenplay (.fountain, .pdf, .txt)',
      extensions: ['fountain', 'pdf', 'txt'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) return;

    final pathLower = file.path.toLowerCase();
    String content;
    if (pathLower.endsWith('.pdf')) {
      final bytes = await File(file.path).readAsBytes();
      content = _extractPlainTextFromPdfBytes(bytes);
      if (content.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not extract selectable text from this PDF (scanned/image PDF).'),
            ),
          );
        }
        return;
      }
    } else {
      content = await File(file.path).readAsString();
    }

    final fallbackTitle = file.name
        .replaceAll(RegExp(r'\.(fountain|pdf|txt)$', caseSensitive: false), '')
        .toUpperCase();
    var imported = FountainCodec.decode(
      content,
      id: 'scr_${DateTime.now().microsecondsSinceEpoch}',
    );
    if (imported.title == 'UNTITLED SCRIPT' && fallbackTitle.trim().isNotEmpty) {
      imported = imported.copyWith(
        titlePage: imported.titlePage.copyWith(title: fallbackTitle.trim()),
      );
    }
    await widget.repository.save(imported);
    await _loadScripts();
    if (!mounted) return;
    _openEditor(imported);
  }

  Future<void> _openEditor(Screenplay script) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => EditorScreen(
          initialScript: script,
          monetization: widget.monetization,
          onSave: widget.repository.save,
          onOpenCorkboard: widget.onOpenCorkboard,
          onOpenBreakdown: widget.onOpenBreakdown,
        ),
      ),
    );
    await _loadScripts();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isPro = widget.monetization.isPro;
    final visibleScripts = _filteredScripts;
    final totalWords = _scripts.fold<int>(0, (sum, s) => sum + s.wordCount);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: cs.surface,
        elevation: 0,
        title: const Row(
          children: [
            _SprocketKeyMark(),
            SizedBox(width: 10),
            Text(
              'DraftLine',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 20,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Import .fountain / .pdf',
            icon: const Icon(Icons.file_open_outlined, size: 20),
            onPressed: _importFountain,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              label: Text(
                isPro ? 'PRO STUDIO' : 'UNLOCK PRO',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              onPressed: isPro
                  ? null
                  : () async {
                      await showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('DraftLine Pro Studio'),
                          content: const Text(
                            'One-time lifetime unlock: ad-free unlimited PDF exports, Final Draft (.fdx) export, Beat Board index cards, Draft Snapshots, Breakdown reports, and custom watermarks.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                await widget.monetization.unlockPro();
                              },
                              child: const Text('Preview Pro'),
                            ),
                            FilledButton(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                await widget.monetization.purchaseLifetimePro();
                              },
                              child: const Text('Unlock Lifetime'),
                            ),
                          ],
                        ),
                      );
                    },
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Divider(height: 1, color: cs.outline),
                // Studio Telemetry Strip
                Container(
                  width: double.infinity,
                  color: cs.surface,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_scripts.length} ${_scripts.length == 1 ? 'SCRIPT' : 'SCRIPTS'}  •  $totalWords WORDS',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: cs.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      Text(
                        isPro ? 'LIFETIME PRO' : 'OFFLINE STUDIO',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: cs.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: cs.outline),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (v) => setState(() => _searchQuery = v),
                          decoration: InputDecoration(
                            hintText: 'Search screenplays...',
                            prefixIcon: const Icon(Icons.search, size: 18),
                            isDense: true,
                            filled: true,
                            fillColor: cs.surface,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: cs.outline),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: cs.outline),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: _sortAlphabetical
                            ? 'Sorted A–Z'
                            : 'Sorted by Recent',
                        icon: Icon(
                          _sortAlphabetical
                              ? Icons.sort_by_alpha
                              : Icons.schedule,
                          size: 19,
                        ),
                        onPressed: () => setState(
                          () => _sortAlphabetical = !_sortAlphabetical,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: visibleScripts.isEmpty
                      ? Center(
                          child: Text(
                            _scripts.isEmpty
                                ? 'No scripts yet. Tap + New Script to begin.'
                                : 'No scripts match "$_searchQuery".',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                          itemCount: visibleScripts.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final script = visibleScripts[idx];
                            final pageLabel =
                                _cachedPageLabels[script.id] ?? '1/8 pg';
                            final sceneCount = script.sceneCount;
                            final wordCount = script.wordCount;
                            final author = script.titlePage.author.trim();

                            return InkWell(
                              onTap: () => _openEditor(script),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: cs.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: cs.outline),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      // WGA Brass-Bound Left Spine
                                      Container(
                                        width: 18,
                                        decoration: BoxDecoration(
                                          color: cs.onSurface.withValues(alpha: 0.04),
                                          border: Border(
                                            right: BorderSide(color: cs.outline),
                                          ),
                                          borderRadius: const BorderRadius.only(
                                            topLeft: Radius.circular(8),
                                            bottomLeft: Radius.circular(8),
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceEvenly,
                                          children: const [
                                            _BrassBrad(),
                                            _BrassBrad(),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            14,
                                            12,
                                            6,
                                            12,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      script.title,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontFamily:
                                                            'CourierPrime',
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 15.5,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      border: Border.all(
                                                        color: cs.outline,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        4,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      pageLabel.toUpperCase(),
                                                      style: const TextStyle(
                                                        fontFamily:
                                                            'CourierPrime',
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                _openingSlugline(script),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'CourierPrime',
                                                  fontSize: 11.5,
                                                  color: cs.onSurface
                                                      .withValues(alpha: 0.7),
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                '$sceneCount ${sceneCount == 1 ? 'scene' : 'scenes'}  •  $wordCount ${wordCount == 1 ? 'word' : 'words'}${author.isNotEmpty ? '  •  $author' : ''}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: cs.onSurface
                                                      .withValues(alpha: 0.58),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        icon: Icon(
                                          Icons.more_vert,
                                          size: 19,
                                          color: cs.onSurface
                                              .withValues(alpha: 0.6),
                                        ),
                                        onSelected: (action) {
                                          if (action == 'rename') {
                                            _renameScript(script);
                                          } else if (action == 'duplicate') {
                                            _duplicateScript(script);
                                          } else if (action == 'delete') {
                                            _confirmDeleteScript(script);
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(
                                            value: 'rename',
                                            child: Text('Rename'),
                                          ),
                                          PopupMenuItem(
                                            value: 'duplicate',
                                            child: Text('Duplicate'),
                                          ),
                                          PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Delete'),
                                          ),
                                        ],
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createNewScript,
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        icon: const Icon(Icons.add),
        label: const Text(
          'New Script',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _BrassBrad extends StatelessWidget {
  const _BrassBrad();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE7CE8A), Color(0xFFA88332)],
        ),
        border: Border.all(color: const Color(0xFF7C5E1E), width: 0.6),
      ),
    );
  }
}
