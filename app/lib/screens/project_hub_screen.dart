import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import '../data/script_repository.dart';
import '../services/monetization_service.dart';
import 'editor_screen.dart';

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

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final items = await widget.repository.loadAll();
    if (mounted) {
      setState(() {
        _scripts = items;
        _loading = false;
      });
    }
  }

  Future<void> _createScript() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Screenplay'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            hintText: 'UNTITLED SCRIPT',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (title == null) return;
    final created = widget.repository.createBlankScript(title: title);
    await widget.repository.save(created);
    await _refresh();
    if (mounted) {
      await _openEditor(created);
    }
  }

  Future<void> _importFountain() async {
    const typeGroup = XTypeGroup(
      label: 'Fountain Screenplay',
      extensions: ['fountain', 'txt'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) return;

    final raw = await File(file.path).readAsString();
    final fallbackTitle = file.name.replaceAll(RegExp(r'\.(fountain|txt)$', caseSensitive: false), '').toUpperCase();
    final imported = FountainCodec.decode(raw, fallbackTitle: fallbackTitle);
    await widget.repository.save(imported);
    await _refresh();
    if (mounted) {
      await _openEditor(imported);
    }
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
    await _refresh();
  }

  Future<void> _confirmDelete(Screenplay script) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Script?'),
        content: Text('Delete "${script.title}" permanently from this device?'),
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
    if (ok == true) {
      await widget.repository.delete(script.id);
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: widget.monetization,
      builder: (context, _) {
        final isPro = widget.monetization.isPro;

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: const Text(
              'DraftLine',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.4),
            ),
            actions: [
              IconButton(
                tooltip: 'Import .fountain',
                icon: const Icon(Icons.file_open_outlined, size: 21),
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
                      letterSpacing: 0.8,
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
                                'Unlock Scene Index Cards, Script Breakdown tagging, Final Draft (.fdx) export, custom PDF watermarks, and WGA Revision Colors.',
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
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _createScript,
            icon: const Icon(Icons.add),
            label: const Text(
              'New Script',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                  itemCount: _scripts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final script = _scripts[index];
                    final pagination = HollywoodPaginator.paginate(script.blocks);

                    return InkWell(
                      onTap: () => _openEditor(script),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(color: cs.outline),
                          borderRadius: BorderRadius.circular(8),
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
                                    '${script.sceneCount} scenes  •  ${script.wordCount} words  •  ${pagination.formattedPageCount}',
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
                              onPressed: () => _confirmDelete(script),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
