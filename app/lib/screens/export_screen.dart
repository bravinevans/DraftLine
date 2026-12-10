import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenplay_core/screenplay_core.dart';
import 'package:share_plus/share_plus.dart';
import '../services/monetization_service.dart';

class ExportScreen extends StatefulWidget {
  const ExportScreen({
    super.key,
    required this.script,
    required this.monetization,
    required this.onScriptUpdated,
  });

  final Screenplay script;
  final MonetizationService monetization;
  final ValueChanged<Screenplay> onScriptUpdated;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  late TextEditingController _titleCtrl;
  late TextEditingController _authorCtrl;
  late TextEditingController _creditCtrl;
  late TextEditingController _draftDateCtrl;
  late TextEditingController _contactCtrl;
  late TextEditingController _watermarkCtrl;

  bool _includeTitlePage = true;
  bool _exporting = false;
  String? _selectedSideCharacter;

  String _baseCharacterName(String raw) {
    return raw
        .replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '')
        .trim()
        .toUpperCase();
  }

  Map<String, int> _characterSceneCounts() {
    final counts = <String, int>{};
    final seenInScene = <String>{};
    for (final b in widget.script.blocks) {
      if (b.type == BlockType.sceneHeading) {
        seenInScene.clear();
      } else if (b.type == BlockType.character) {
        final name = _baseCharacterName(b.text);
        if (name.isNotEmpty && seenInScene.add(name)) {
          counts[name] = (counts[name] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  List<ScriptBlock> _filterBlocksForCharacterSides(String targetCharacter) {
    final target = _baseCharacterName(targetCharacter);
    final result = <ScriptBlock>[];
    var currentScene = <ScriptBlock>[];
    var sceneHasTarget = false;

    void flushScene() {
      if (currentScene.isNotEmpty && sceneHasTarget) {
        result.addAll(currentScene);
      }
      currentScene = <ScriptBlock>[];
      sceneHasTarget = false;
    }

    for (final b in widget.script.blocks) {
      if (b.type == BlockType.sceneHeading) {
        flushScene();
        currentScene.add(b);
      } else {
        if (b.type == BlockType.character &&
            _baseCharacterName(b.text) == target) {
          sceneHasTarget = true;
        }
        currentScene.add(b);
      }
    }
    flushScene();
    return result;
  }

  @override
  void initState() {
    super.initState();
    final tp = widget.script.titlePage;
    _titleCtrl = TextEditingController(text: tp.title);
    _authorCtrl = TextEditingController(text: tp.author);
    _creditCtrl = TextEditingController(text: tp.credit);
    _draftDateCtrl = TextEditingController(text: tp.draftDate);
    _contactCtrl = TextEditingController(text: tp.contact);
    _watermarkCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _authorCtrl.dispose();
    _creditCtrl.dispose();
    _draftDateCtrl.dispose();
    _contactCtrl.dispose();
    _watermarkCtrl.dispose();
    super.dispose();
  }

  Screenplay _buildUpdatedScript() {
    final updated = widget.script.copyWith(
      titlePage: TitlePageMeta(
        title: _titleCtrl.text.trim().isEmpty
            ? 'UNTITLED SCRIPT'
            : _titleCtrl.text.trim().toUpperCase(),
        credit: _creditCtrl.text.trim(),
        author: _authorCtrl.text.trim(),
        draftDate: _draftDateCtrl.text.trim(),
        contact: _contactCtrl.text.trim(),
      ),
      updatedAt: DateTime.now(),
    );
    widget.onScriptUpdated(updated);
    return updated;
  }

  String _slugify(String input) {
    final slug = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return slug.isEmpty ? 'screenplay' : slug;
  }

  Future<ByteData?> _loadAssetFont(String assetPath) async {
    try {
      return await rootBundle.load(assetPath);
    } catch (_) {
      return null;
    }
  }

  static const MethodChannel _downloadsChannel =
      MethodChannel('io.github.bravinevans.draftline/downloads');

  Future<void> _saveToDownloadsAndNotify({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
    required String shareSubject,
  }) async {
    final tmp = await getTemporaryDirectory();
    final tempFile = File('${tmp.path}/$fileName');
    await tempFile.writeAsBytes(bytes);

    String savedPath = 'Downloads/$fileName';
    try {
      final res = await _downloadsChannel.invokeMethod<String>('saveToDownloads', {
        'fileName': fileName,
        'mimeType': mimeType,
        'bytes': bytes,
      });
      if (res != null && res.isNotEmpty) {
        savedPath = res;
      }
    } catch (_) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(tempFile.path, mimeType: mimeType)],
          subject: shareSubject,
        ),
      );
      return;
    }

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          dismissDirection: DismissDirection.horizontal,
          duration: const Duration(seconds: 4),
          content: Text('Saved to $savedPath'),
          action: SnackBarAction(
            label: 'Share',
            onPressed: () {
              SharePlus.instance.share(
                ShareParams(
                  files: [XFile(tempFile.path, mimeType: mimeType)],
                  subject: shareSubject,
                ),
              );
            },
          ),
        ),
      );
    Timer(const Duration(seconds: 4), () {
      messenger.hideCurrentSnackBar();
    });
  }

  Future<bool> _authorizeWithFeedback() async {
    if (!widget.monetization.isPro && !widget.monetization.isHourlyAdCapReached && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 4),
            content: Text('Loading reward ad before export...'),
          ),
        );
    }
    return widget.monetization.authorizePdfExport();
  }

  void _showExportBlockedSnackBar(String formatLabel) {
    if (!mounted) return;
    final msg = widget.monetization.isCooldownActive
        ? 'Hourly ad limit reached — next free export in ${widget.monetization.cooldownRemainingLabel} (or Go Pro)'
        : 'Finish the short clip to unlock free $formatLabel export';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _exportPdf({
    String? overrideTitle,
    List<ScriptBlock>? overrideBlocks,
  }) async {
    final isSidesExport = overrideBlocks != null;
    setState(() => _exporting = true);
    try {
      final permitted =
          isSidesExport ? true : await _authorizeWithFeedback();
      if (!permitted) {
        _showExportBlockedSnackBar('PDF');
        return;
      }

      final baseScript = _buildUpdatedScript();
      final current = isSidesExport
          ? baseScript.copyWith(
              titlePage: TitlePageMeta(
                title: overrideTitle ?? '${baseScript.title} — SIDES',
                credit: baseScript.titlePage.credit,
                author: baseScript.titlePage.author,
                draftDate: baseScript.titlePage.draftDate,
                contact: baseScript.titlePage.contact,
              ),
              blocks: overrideBlocks,
            )
          : baseScript;
      final watermark = widget.monetization.isPro ? _watermarkCtrl.text.trim() : null;

      final regFont = await _loadAssetFont('assets/fonts/CourierPrime-Regular.ttf');
      final boldFont = await _loadAssetFont('assets/fonts/CourierPrime-Bold.ttf');
      final italicFont = await _loadAssetFont('assets/fonts/CourierPrime-Italic.ttf');
      final boldItalicFont =
          await _loadAssetFont('assets/fonts/CourierPrime-BoldItalic.ttf');

      final bytes = await PdfExporter.export(
        current,
        watermarkText: watermark,
        includeTitlePage: _includeTitlePage,
        regularFontData: regFont,
        boldFontData: boldFont,
        italicFontData: italicFont,
        boldItalicFontData: boldItalicFont,
      );

      await _saveToDownloadsAndNotify(
        fileName: '${_slugify(current.title)}.pdf',
        mimeType: 'application/pdf',
        bytes: Uint8List.fromList(bytes),
        shareSubject: '${current.title} (Hollywood PDF)',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportFountain() async {
    setState(() => _exporting = true);
    try {
      final allowed = await _authorizeWithFeedback();
      if (!allowed || !mounted) {
        _showExportBlockedSnackBar('Fountain');
        return;
      }
      final current = _buildUpdatedScript();
      final content = FountainCodec.encode(current);
      await _saveToDownloadsAndNotify(
        fileName: '${_slugify(current.title)}.fountain',
        mimeType: 'text/plain',
        bytes: Uint8List.fromList(content.codeUnits),
        shareSubject: '${current.title} (.fountain)',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportFdx() async {
    if (!widget.monetization.isPro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Final Draft (.fdx) is a Pro Studio feature (\$2 Lifetime, zero ads).',
          ),
        ),
      );
      return;
    }
    setState(() => _exporting = true);
    try {
      final current = _buildUpdatedScript();
      final xml = FdxExporter.export(current);
      await _saveToDownloadsAndNotify(
        fileName: '${_slugify(current.title)}.fdx',
        mimeType: 'application/xml',
        bytes: Uint8List.fromList(xml.codeUnits),
        shareSubject: '${current.title} (Final Draft .fdx)',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportCharacterSides(String characterName) async {
    if (!widget.monetization.isPro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Character Sides PDF is a Pro Studio feature (\$2 Lifetime, zero ads).',
          ),
        ),
      );
      return;
    }

    final filteredBlocks = _filterBlocksForCharacterSides(characterName);
    if (filteredBlocks.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No scenes found with dialogue for $characterName.'),
        ),
      );
      return;
    }

    final baseTitle = _titleCtrl.text.trim().isEmpty
        ? widget.script.title
        : _titleCtrl.text.trim().toUpperCase();
    await _exportPdf(
      overrideTitle: '$baseTitle — $characterName SIDES',
      overrideBlocks: filteredBlocks,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pagination = HollywoodPaginator.paginate(widget.script.blocks);
    final isPro = widget.monetization.isPro;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Export & Title Page',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outline),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.script.title,
                      style: const TextStyle(
                        fontFamily: 'CourierPrime',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.script.sceneCount} scenes  •  ${widget.script.wordCount} words  •  ${pagination.formattedPageCount}',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    border: Border.all(color: cs.outline),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    widget.script.activeRevision.name.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'WGA TITLE PAGE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Title',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _creditCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Credit',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _authorCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Author',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _draftDateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Draft Date',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _contactCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Contact / WGA Reg',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include WGA Title Page in PDF'),
            value: _includeTitlePage,
            onChanged: (v) => setState(() => _includeTitlePage = v),
          ),
          TextField(
            controller: _watermarkCtrl,
            enabled: isPro,
            decoration: InputDecoration(
              labelText: isPro
                  ? 'Custom PDF Watermark (Optional)'
                  : 'Custom PDF Watermark (Pro)',
              hintText: 'e.g. DO NOT COPY — TABLE READ DRAFT',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'EXPORT FORMATS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          _ExportTile(
            title: 'Hollywood PDF',
            subtitle: isPro
                ? 'US Letter 8.5"×11", Courier Prime 12pt, WGA margins & revision asterisks'
                : 'US Letter 8.5"×11", Courier Prime 12pt (Ad-supported free export)',
            badge: 'PDF',
            onTap: _exporting ? null : _exportPdf,
          ),
          const SizedBox(height: 10),
          _ExportTile(
            title: 'Fountain (.fountain)',
            subtitle: 'Plain-text screenplay markup (Ad-supported free export)',
            badge: '.FOUNTAIN',
            onTap: _exporting ? null : _exportFountain,
          ),
          const SizedBox(height: 10),
          _ExportTile(
            title: 'Final Draft (.fdx)',
            subtitle: isPro
                ? 'Industry-standard Final Draft 11/12 XML with scene & revision tags'
                : 'Pro Studio only — Final Draft 11/12 XML (No ads)',
            badge: isPro ? '.FDX' : 'PRO • .FDX',
            onTap: _exporting ? null : _exportFdx,
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final charCounts = _characterSceneCounts();
              final characters = charCounts.keys.toList();
              final activeChar = characters.contains(_selectedSideCharacter)
                  ? _selectedSideCharacter
                  : (characters.isNotEmpty ? characters.first : null);

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.outline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Character Sides (PDF)',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pro Studio only — Audition & table-read PDF filtered to one character',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurface.withValues(alpha: 0.65),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: cs.outline),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isPro ? 'SIDES' : 'PRO • SIDES',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (characters.isEmpty)
                      Text(
                        'Add character cues to your script to export Character Sides.',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: cs.onSurface.withValues(alpha: 0.6),
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: cs.outline),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: activeChar,
                                  isExpanded: true,
                                  items: characters.map((name) {
                                    final count = charCounts[name] ?? 0;
                                    return DropdownMenuItem<String>(
                                      value: name,
                                      child: Text(
                                        '$name ($count ${count == 1 ? 'scene' : 'scenes'})',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'CourierPrime',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: _exporting
                                      ? null
                                      : (val) => setState(
                                            () => _selectedSideCharacter = val,
                                          ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            onPressed: (_exporting || activeChar == null)
                                ? null
                                : () => _exportCharacterSides(activeChar),
                            icon: const Icon(Icons.ios_share, size: 17),
                            label: const Text(
                              'Sides PDF',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ExportTile extends StatelessWidget {
  const _ExportTile({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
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
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outline),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                badge,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.ios_share, size: 18),
          ],
        ),
      ),
    );
  }
}
