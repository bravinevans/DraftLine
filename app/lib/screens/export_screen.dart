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

  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    try {
      final permitted = await widget.monetization.authorizePdfExport();
      if (!permitted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Watch the short reward clip to unlock free PDF export.'),
            ),
          );
        }
        return;
      }

      final current = _buildUpdatedScript();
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

      final tmp = await getTemporaryDirectory();
      final file = File('${tmp.path}/${_slugify(current.title)}.pdf');
      await file.writeAsBytes(bytes);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: '${current.title} (Hollywood PDF)',
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportFountain() async {
    setState(() => _exporting = true);
    try {
      final current = _buildUpdatedScript();
      final content = FountainCodec.encode(current);
      final tmp = await getTemporaryDirectory();
      final file = File('${tmp.path}/${_slugify(current.title)}.fountain');
      await file.writeAsString(content);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/plain')],
          subject: '${current.title} (.fountain)',
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportFdx() async {
    if (!widget.monetization.isPro) {
      _showProDialog();
      return;
    }
    setState(() => _exporting = true);
    try {
      final current = _buildUpdatedScript();
      final xml = FdxExporter.export(current);
      final tmp = await getTemporaryDirectory();
      final file = File('${tmp.path}/${_slugify(current.title)}.fdx');
      await file.writeAsString(xml);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/xml')],
          subject: '${current.title} (Final Draft .fdx)',
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showProDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('DraftLine Pro Studio'),
        content: const Text(
          'Unlock Final Draft (.fdx) export, custom PDF watermarks, Scene Index Cards, Script Breakdown tagging, and WGA Revision Colors.',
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
              if (mounted) setState(() {});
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
            subtitle: 'Lossless plain-text industry screenplay markup',
            badge: '.FOUNTAIN',
            onTap: _exporting ? null : _exportFountain,
          ),
          const SizedBox(height: 10),
          _ExportTile(
            title: 'Final Draft (.fdx)',
            subtitle: isPro
                ? 'Industry-standard Final Draft 11/12 XML with scene & revision tags'
                : 'Pro Studio feature — Final Draft 11/12 XML export',
            badge: isPro ? '.FDX' : 'PRO • .FDX',
            onTap: _exporting ? null : _exportFdx,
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
