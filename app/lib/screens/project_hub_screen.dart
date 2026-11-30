import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import '../data/script_repository.dart';
import '../services/monetization_service.dart';
import 'editor_screen.dart';

class _DraftLineMark extends StatelessWidget {
  const _DraftLineMark();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: cs.primary,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.all(5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 2, width: 10, color: cs.onPrimary),
          Container(
            height: 1.5,
            width: 16,
            color: cs.onPrimary.withValues(alpha: 0.75),
          ),
          Align(
            alignment: Alignment.center,
            child: Container(height: 2, width: 9, color: cs.onPrimary),
          ),
          Container(
            height: 1.5,
            width: 14,
            color: cs.onPrimary.withValues(alpha: 0.75),
          ),
        ],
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
  bool _loading = true;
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

  Future<void> _loadScripts() async {
    final list = await widget.repository.loadAll();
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

  Future<void> _importFountain() async {
    const typeGroup = XTypeGroup(
      label: 'Fountain Screenplay',
      extensions: ['fountain', 'txt'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) return;

    final content = await File(file.path).readAsString();
    final imported = FountainCodec.decode(
      content,
      id: 'scr_${DateTime.now().microsecondsSinceEpoch}',
    );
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

  Future<void> _deleteScript(Screenplay script) async {
    await widget.repository.delete(script.id);
    await _loadScripts();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isPro = widget.monetization.isPro;
    final visibleScripts = _filteredScripts;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Row(
          children: [
            _DraftLineMark(),
            SizedBox(width: 10),
            Text(
              'DraftLine',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 21,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Import .fountain',
            icon: const Icon(Icons.file_open_outlined, size: 20),
            onPressed: _importFountain,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              label: Text(
                isPro ? 'PRO STUDIO' : 'GET PRO',
                style: const TextStyle(
                  fontSize: 11,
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
                            'Unlock Scene Index Cards, Draft Snapshots, Script Breakdown tagging, Final Draft (.fdx) export, custom PDF watermarks, and WGA Revision Colors.',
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
                              child: const Text('Buy Lifetime'),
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
                if (_scripts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: (v) => setState(() => _searchQuery = v),
                            decoration: InputDecoration(
                              hintText: 'Search scripts...',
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
                            final pages = HollywoodPaginator.paginate(script.blocks);
                            return InkWell(
                              onTap: () => _openEditor(script),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: cs.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: cs.outline),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            script.title,
                                            style: const TextStyle(
                                              fontFamily: 'CourierPrime',
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${script.sceneCount} scenes  •  ${script.wordCount} words  •  ${pages.formattedPageCount}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: cs.onSurface.withValues(alpha: 0.65),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete',
                                      icon: Icon(
                                        Icons.delete_outline,
                                        size: 20,
                                        color: cs.onSurface.withValues(alpha: 0.55),
                                      ),
                                      onPressed: () => _deleteScript(script),
                                    ),
                                  ],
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
