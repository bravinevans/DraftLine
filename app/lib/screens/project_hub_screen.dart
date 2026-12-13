import '../widgets/draftline_logo.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import 'package:path_provider/path_provider.dart';
import '../data/script_repository.dart';
import '../services/monetization_service.dart';
import 'editor_screen.dart';
import 'studio_intro_screen.dart';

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
    _checkFirstLaunchIntro();
  }

  @override
  void dispose() {
    widget.monetization.removeListener(_onMonetizationChanged);
    super.dispose();
  }

  void _onMonetizationChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _checkFirstLaunchIntro() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final flag = File('${dir.path}/draftline_intro_seen_v1.flag');
      if (await flag.exists()) return;
      await flag.writeAsString('1');
    } catch (_) {
      return;
    }
    if (!mounted) return;
    _openStudioIntro();
  }

  void _openStudioIntro() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (ctx) => StudioIntroScreen(
          onFinish: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  Screenplay _buildWelcomeScript() {
    final now = DateTime.now();
    return Screenplay(
      id: 'scr_welcome_draftline',
      titlePage: const TitlePageMeta(
        title: 'THE LAST TRAIN OUT (SAMPLE)',
        author: 'DraftLine Studio',
      ),
      blocks: const [
        ScriptBlock(
          id: 'w_1',
          type: BlockType.sceneHeading,
          text: 'INT. SUBWAY CAR - NIGHT',
          sceneNumber: '1',
        ),
        ScriptBlock(
          id: 'w_2',
          type: BlockType.action,
          text: 'Fluorescent lights flicker overhead. MAYA (30s) clutches a worn leather briefcase as rain streaks the dark glass.',
        ),
        ScriptBlock(
          id: 'w_3',
          type: BlockType.character,
          text: 'MAYA',
        ),
        ScriptBlock(
          id: 'w_4',
          type: BlockType.parenthetical,
          text: '(checking her watch)',
        ),
        ScriptBlock(
          id: 'w_5',
          type: BlockType.dialogue,
          text: 'If this train stops before Central Station, we take the service tunnel.',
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

  Future<void> _showProStudioSheet() async {
    final cs = Theme.of(context).colorScheme;
    final isLifetime = widget.monetization.isLifetimePro;
    final isPreview = widget.monetization.isPreviewActive;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF09090B),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFDC2626)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.workspace_premium,
                            size: 14,
                            color: Color(0xFFFAFAFA),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'DRAFTLINE PRO STUDIO',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: Color(0xFFFAFAFA),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (isPreview)
                      Text(
                        widget.monetization.previewRemainingLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  isLifetime
                      ? 'Lifetime Pro Studio Unlocked'
                      : 'Pay Once (\$2). Own Every Studio Tool Forever.',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'No subscriptions or recurring fees. Built for working writers who need fast exports and production tools offline.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 16),
                const _ProBenefitRow(
                  icon: Icons.bolt,
                  title: 'Zero Ads — Instant PDF & Fountain Exports',
                  subtitle: 'Free users watch a short ad for PDF & Fountain exports. Pro exports instantly with zero ads.',
                ),
                const _ProBenefitRow(
                  icon: Icons.movie_filter_outlined,
                  title: 'Final Draft (.fdx) Industry Export',
                  subtitle: 'Pro-only Final Draft (.fdx) export—no ads, ready for producers and editors.',
                ),
                const _ProBenefitRow(
                  icon: Icons.view_agenda_outlined,
                  title: 'Beat Board & Scene Index Cards',
                  subtitle: 'Reorder acts, color-code story beats, and edit scene synopses.',
                ),
                const _ProBenefitRow(
                  icon: Icons.lock_outline,
                  title: 'Shooting Script Scene Locking (4A, 4B)',
                  subtitle: 'Lock production scene numbers so added scenes never shift call sheets.',
                ),
                const _ProBenefitRow(
                  icon: Icons.history,
                  title: 'Draft Snapshots & Smart Auto-Format Paste',
                  subtitle: 'Checkpoint drafts before rewrites and convert pasted text into formatted scenes.',
                ),
                const SizedBox(height: 18),
                if (!isLifetime) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final started =
                            await widget.monetization.purchaseLifetimePro();
                        if (!started && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Google Play Billing unavailable right now. Check your connection and try again.',
                              ),
                            ),
                          );
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF09090B),
                        foregroundColor: const Color(0xFFFAFAFA),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.workspace_premium, size: 19),
                      label: const Text(
                        'Unlock Lifetime Pro — \$2 Once',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (isPreview)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await widget.monetization.endPreview();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'End Preview (Return to Free Tier)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    )
                  else if (widget.monetization.canStartPreview)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await widget.monetization.startPreview();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  '5-minute one-time Pro Studio preview activated. Tap PRO PREVIEW anytime to end or upgrade.',
                                ),
                              ),
                            );
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'Try 5-Minute Free Pro Preview (One-Time)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: cs.onSurface.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: cs.outline),
                      ),
                      child: Text(
                        'One-time 5-minute Pro preview used. Unlock Lifetime Pro above for permanent access.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                ] else
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Back to Studio'),
                    ),
                  ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final ok = await widget.monetization.restorePurchases();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Checking Google Play for previous Pro Studio purchases...'
                                  : 'Google Play Billing unavailable offline. Connect and retry.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.restore, size: 17),
                    label: const Text(
                      'Restore Previous Purchase',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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

  String _hexToUnicodeString(String hexRaw) {
    final clean = hexRaw.replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return '';
    final padded = clean.length.isOdd ? '${clean}0' : clean;
    final bytes = <int>[];
    for (var i = 0; i < padded.length; i += 2) {
      final b = int.tryParse(padded.substring(i, i + 2), radix: 16);
      if (b != null) bytes.add(b);
    }
    if (bytes.isEmpty) return '';
    if (bytes.length == 1) {
      return String.fromCharCode(bytes[0]);
    }
    final codes = <int>[];
    final startIdx = (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) ? 2 : 0;
    for (var i = startIdx; i + 1 < bytes.length; i += 2) {
      final code = (bytes[i] << 8) | bytes[i + 1];
      if (code > 0) codes.add(code);
    }
    return String.fromCharCodes(codes);
  }

  void _parseToUnicodeCmap(String cmapText, Map<int, String> targetMap) {
    // Parse beginbfchar ... endbfchar
    for (final sec in RegExp(r'beginbfchar([\s\S]*?)endbfchar').allMatches(cmapText)) {
      final body = sec.group(1) ?? '';
      for (final pair in RegExp(r'<([0-9A-Fa-f\s]+)>\s*<([0-9A-Fa-f\s]+)>').allMatches(body)) {
        final srcHex = (pair.group(1) ?? '').replaceAll(RegExp(r'\s+'), '');
        final dstHex = pair.group(2) ?? '';
        final srcCode = int.tryParse(srcHex, radix: 16);
        if (srcCode != null) {
          targetMap[srcCode] = _hexToUnicodeString(dstHex);
        }
      }
    }

    // Parse beginbfrange ... endbfrange
    for (final sec in RegExp(r'beginbfrange([\s\S]*?)endbfrange').allMatches(cmapText)) {
      final body = sec.group(1) ?? '';
      final rangePat = RegExp(
        r'<([0-9A-Fa-f\s]+)>\s*<([0-9A-Fa-f\s]+)>\s*(?:<([0-9A-Fa-f\s]+)>|\[([\s\S]*?)\])',
      );
      for (final r in rangePat.allMatches(body)) {
        final lo = int.tryParse((r.group(1) ?? '').replaceAll(RegExp(r'\s+'), ''), radix: 16);
        final hi = int.tryParse((r.group(2) ?? '').replaceAll(RegExp(r'\s+'), ''), radix: 16);
        if (lo == null || hi == null || hi < lo || (hi - lo) > 4096) continue;

        final singleDst = r.group(3);
        final arrayDst = r.group(4);
        if (singleDst != null) {
          final dstStartStr = _hexToUnicodeString(singleDst);
          if (dstStartStr.isNotEmpty) {
            final baseUnit = dstStartStr.codeUnitAt(dstStartStr.length - 1);
            final prefix = dstStartStr.substring(0, dstStartStr.length - 1);
            for (var code = lo; code <= hi; code++) {
              targetMap[code] = '$prefix${String.fromCharCode(baseUnit + (code - lo))}';
            }
          }
        } else if (arrayDst != null) {
          final items = RegExp(r'<([0-9A-Fa-f\s]+)>').allMatches(arrayDst).toList();
          for (var offset = 0; offset <= (hi - lo) && offset < items.length; offset++) {
            targetMap[lo + offset] = _hexToUnicodeString(items[offset].group(1) ?? '');
          }
        }
      }
    }
  }

  String _decodePdfHexString(String hexRaw, Map<int, String>? cmap) {
    final clean = hexRaw.replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return '';
    final padded = clean.length.isOdd ? '${clean}0' : clean;
    final bytes = <int>[];
    for (var i = 0; i < padded.length; i += 2) {
      final b = int.tryParse(padded.substring(i, i + 2), radix: 16);
      if (b != null) bytes.add(b);
    }
    if (bytes.isEmpty) return '';

    if (cmap != null && cmap.isNotEmpty) {
      final usesTwoByteCodes = cmap.keys.any((k) => k > 0xFF) || bytes.length.isEven;
      if (usesTwoByteCodes && bytes.length >= 2) {
        final out = StringBuffer();
        var matched = 0;
        for (var i = 0; i + 1 < bytes.length; i += 2) {
          final gid = (bytes[i] << 8) | bytes[i + 1];
          final mapped = cmap[gid];
          if (mapped != null) {
            out.write(mapped);
            matched++;
          } else if (gid >= 32 && gid <= 126) {
            out.writeCharCode(gid);
          }
        }
        if (matched > 0) return out.toString();
      } else {
        final out = StringBuffer();
        var matched = 0;
        for (final b in bytes) {
          final mapped = cmap[b];
          if (mapped != null) {
            out.write(mapped);
            matched++;
          } else if (b >= 32 && b <= 126) {
            out.writeCharCode(b);
          }
        }
        if (matched > 0) return out.toString();
      }
    }

    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      final codes = <int>[];
      for (var i = 2; i + 1 < bytes.length; i += 2) {
        codes.add((bytes[i] << 8) | bytes[i + 1]);
      }
      return String.fromCharCodes(codes);
    }
    return latin1.decode(bytes, allowInvalid: true);
  }

  String _decodePdfLiteralString(String lit) {
    final out = StringBuffer();
    for (var i = 0; i < lit.length; i++) {
      final ch = lit[i];
      if (ch == r'\' && i + 1 < lit.length) {
        final next = lit[i + 1];
        if (next == 'n') {
          out.write('\n');
          i++;
        } else if (next == 'r') {
          out.write('\r');
          i++;
        } else if (next == 't') {
          out.write('\t');
          i++;
        } else if (next == '(' || next == ')' || next == r'\') {
          out.write(next);
          i++;
        } else if (next.codeUnitAt(0) >= 48 && next.codeUnitAt(0) <= 55) {
          var oct = next;
          var consumed = 1;
          while (consumed < 3 &&
              i + 1 + consumed < lit.length &&
              lit.codeUnitAt(i + 1 + consumed) >= 48 &&
              lit.codeUnitAt(i + 1 + consumed) <= 55) {
            oct += lit[i + 1 + consumed];
            consumed++;
          }
          final code = int.tryParse(oct, radix: 8);
          if (code != null) out.writeCharCode(code);
          i += consumed;
        } else {
          out.write(next);
          i++;
        }
      } else {
        out.write(ch);
      }
    }
    return out.toString();
  }

  double _estimateTextAdvanceEm(
    String text, {
    String? baseFont,
    Map<int, double>? charWidths,
  }) {
    if (text.isEmpty) return 0.0;
    final fontLower = (baseFont ?? '').toLowerCase();
    final isMono = fontLower.contains('courier') ||
        fontLower.contains('mono') ||
        fontLower.contains('consolas') ||
        fontLower.contains('typewriter');

    var totalEm = 0.0;
    for (var i = 0; i < text.length; i++) {
      final cu = text.codeUnitAt(i);
      if (charWidths != null && charWidths.containsKey(cu)) {
        final w = charWidths[cu]!;
        if (w > 0) {
          totalEm += w / 1000.0;
          continue;
        }
      }
      if (isMono) {
        totalEm += 0.600;
        continue;
      }
      // Calibrated Helvetica/Arial proportional glyph widths (in em)
      switch (cu) {
        case 32: // space
        case 33: // !
        case 39: // '
        case 44: // ,
        case 46: // .
        case 58: // :
        case 59: // ;
        case 73: // I
        case 96: // `
        case 105: // i
        case 106: // j
        case 108: // l
        case 124: // |
          totalEm += 0.278;
        case 34: // "
        case 40: // (
        case 41: // )
        case 45: // -
        case 47: // /
        case 91: // [
        case 93: // ]
        case 123: // {
        case 125: // }
          totalEm += 0.333;
        case 102: // f
        case 116: // t
          totalEm += 0.340;
        case 114: // r
          totalEm += 0.389;
        case 68: // D
        case 71: // G
        case 72: // H
        case 78: // N
        case 79: // O
        case 81: // Q
        case 82: // R
        case 85: // U
        case 119: // w
          totalEm += 0.722;
        case 109: // m
          totalEm += 0.833;
        case 77: // M
          totalEm += 0.889;
        case 87: // W
          totalEm += 0.944;
        default:
          if (cu >= 65 && cu <= 90) {
            totalEm += 0.667;
          } else {
            totalEm += 0.556;
          }
      }
    }
    return totalEm;
  }

  void _parsePdfContentStream(
    String contentStream, {
    required int pageIndex,
    required List<_PdfTextRun> runs,
    required Map<String, int> fontResToObj,
    required Map<int, int> fontObjToCmapObj,
    required Map<int, Map<int, String>> cmapByObj,
    required Map<int, String> mergedCmap,
    required Map<int, String> fontObjToBaseFont,
    required Map<int, Map<int, double>> fontObjToWidths,
  }) {
    final len = contentStream.length;
    var i = 0;
    var inText = false;
    var ctm = _PdfMatrix.identity;
    final ctmStack = <_PdfMatrix>[];
    var tm = _PdfMatrix.identity;
    var tlm = _PdfMatrix.identity;
    var fontSize = 12.0;
    var leading = 14.0;
    var charSpace = 0.0;
    var wordSpace = 0.0;
    var horizScale = 1.0;
    String? activeFontRes;
    final operands = <Object>[];

    Map<int, String> currentCmap() {
      if (activeFontRes != null) {
        final fontObj = fontResToObj[activeFontRes];
        if (fontObj != null) {
          final cmapObj = fontObjToCmapObj[fontObj];
          if (cmapObj != null && cmapByObj.containsKey(cmapObj)) {
            return cmapByObj[cmapObj]!;
          }
        }
      }
      return mergedCmap;
    }

    String? currentBaseFont() {
      if (activeFontRes == null) return null;
      final fontObj = fontResToObj[activeFontRes];
      return fontObj != null ? fontObjToBaseFont[fontObj] : null;
    }

    Map<int, double>? currentWidths() {
      if (activeFontRes == null) return null;
      final fontObj = fontResToObj[activeFontRes];
      return fontObj != null ? fontObjToWidths[fontObj] : null;
    }

    bool isWs(int c) =>
        c == 32 || c == 10 || c == 13 || c == 9 || c == 12 || c == 0;
    bool isDelim(int c) =>
        c == 40 ||
        c == 41 ||
        c == 60 ||
        c == 62 ||
        c == 91 ||
        c == 93 ||
        c == 123 ||
        c == 125 ||
        c == 47 ||
        c == 37;

    double? opNum(int idx) {
      if (idx < 0 || idx >= operands.length) return null;
      final v = operands[idx];
      return v is double ? v : null;
    }

    void moveTextLine(double tx, double ty) {
      final td = _PdfMatrix(1, 0, 0, 1, tx, ty);
      tlm = td.multiply(tlm);
      tm = tlm;
    }

    String readLiteral() {
      i++;
      final raw = StringBuffer();
      var depth = 1;
      while (i < len && depth > 0) {
        final ch = contentStream[i];
        if (ch == r'\' && i + 1 < len) {
          raw.write(ch);
          raw.write(contentStream[i + 1]);
          i += 2;
          continue;
        }
        if (ch == '(') {
          depth++;
          raw.write(ch);
        } else if (ch == ')') {
          depth--;
          if (depth > 0) raw.write(ch);
        } else {
          raw.write(ch);
        }
        i++;
      }
      return _decodePdfLiteralString(raw.toString());
    }

    String readHex() {
      i++;
      final hex = StringBuffer();
      while (i < len && contentStream[i] != '>') {
        hex.write(contentStream[i]);
        i++;
      }
      if (i < len && contentStream[i] == '>') i++;
      return _decodePdfHexString(hex.toString(), currentCmap());
    }

    void emitText(String text, {double extraEmShift = 0.0}) {
      if (text.isEmpty) return;
      final combined = tm.multiply(ctm);
      final (devX, devY) = combined.transformPoint(0.0, 0.0);
      final effectiveSize =
          (fontSize * combined.scaleY).abs().clamp(4.0, 72.0);
      final widthEm = _estimateTextAdvanceEm(
        text,
        baseFont: currentBaseFont(),
        charWidths: currentWidths(),
      );
      var spaceCount = 0;
      for (var k = 0; k < text.length; k++) {
        if (text.codeUnitAt(k) == 32) spaceCount++;
      }
      final advanceLocal =
          ((widthEm + extraEmShift) * fontSize +
              text.length * charSpace +
              spaceCount * wordSpace) *
          horizScale;
      final (endDevX, _) = combined.transformPoint(advanceLocal, 0.0);
      runs.add(
        _PdfTextRun(
          pageIndex: pageIndex,
          x: devX,
          endX: endDevX >= devX ? endDevX : devX + advanceLocal.abs(),
          y: devY,
          fontSize: effectiveSize,
          text: text,
        ),
      );
      tm = _PdfMatrix(1, 0, 0, 1, advanceLocal, 0).multiply(tm);
    }

    void emitOperandsText() {
      final chunk = StringBuffer();
      for (final op in operands) {
        if (op is String && !op.startsWith('/')) {
          chunk.write(op);
        }
      }
      emitText(chunk.toString());
    }

    while (i < len) {
      final c = contentStream.codeUnitAt(i);
      if (isWs(c)) {
        i++;
        continue;
      }
      if (c == 37) {
        while (i < len &&
            contentStream.codeUnitAt(i) != 10 &&
            contentStream.codeUnitAt(i) != 13) {
          i++;
        }
        continue;
      }
      if (c == 40) {
        operands.add(readLiteral());
        continue;
      }
      if (c == 60) {
        if (i + 1 < len && contentStream.codeUnitAt(i + 1) == 60) {
          i += 2;
          continue;
        }
        operands.add(readHex());
        continue;
      }
      if (c == 62) {
        i += (i + 1 < len && contentStream.codeUnitAt(i + 1) == 62) ? 2 : 1;
        continue;
      }
      if (c == 91) {
        i++;
        final parts = StringBuffer();
        while (i < len && contentStream.codeUnitAt(i) != 93) {
          final ac = contentStream.codeUnitAt(i);
          if (isWs(ac)) {
            i++;
          } else if (ac == 40) {
            parts.write(readLiteral());
          } else if (ac == 60 &&
              !(i + 1 < len && contentStream.codeUnitAt(i + 1) == 60)) {
            parts.write(readHex());
          } else {
            final numStart = i;
            while (i < len &&
                !isWs(contentStream.codeUnitAt(i)) &&
                !isDelim(contentStream.codeUnitAt(i))) {
              i++;
            }
            if (i == numStart) {
              i++;
            } else {
              final kern = double.tryParse(
                contentStream.substring(numStart, i),
              );
              // Negative TJ kerning <= -160 thousandths of an em represents a word space
              if (kern != null &&
                  kern <= -120.0 &&
                  parts.isNotEmpty &&
                  !parts.toString().endsWith(' ')) {
                parts.write(' ');
              }
            }
          }
        }
        if (i < len && contentStream.codeUnitAt(i) == 93) i++;
        operands.add(parts.toString());
        continue;
      }
      if (c == 47) {
        i++;
        final nameStart = i;
        while (i < len &&
            !isWs(contentStream.codeUnitAt(i)) &&
            !isDelim(contentStream.codeUnitAt(i))) {
          i++;
        }
        operands.add('/${contentStream.substring(nameStart, i)}');
        continue;
      }

      final tokStart = i;
      while (i < len &&
          !isWs(contentStream.codeUnitAt(i)) &&
          !isDelim(contentStream.codeUnitAt(i))) {
        i++;
      }
      if (i == tokStart) {
        i++;
        continue;
      }
      final tok = contentStream.substring(tokStart, i);

      final numVal = double.tryParse(tok);
      if (numVal != null) {
        operands.add(numVal);
        continue;
      }

      if (tok == 'q') {
        ctmStack.add(ctm);
      } else if (tok == 'Q') {
        if (ctmStack.isNotEmpty) {
          ctm = ctmStack.removeLast();
        }
      } else if (tok == 'cm' && operands.length >= 6) {
        final a = opNum(operands.length - 6);
        final b = opNum(operands.length - 5);
        final cVal = opNum(operands.length - 4);
        final d = opNum(operands.length - 3);
        final e = opNum(operands.length - 2);
        final f = opNum(operands.length - 1);
        if (a != null &&
            b != null &&
            cVal != null &&
            d != null &&
            e != null &&
            f != null) {
          ctm = _PdfMatrix(a, b, cVal, d, e, f).multiply(ctm);
        }
      } else if (tok == 'BT') {
        inText = true;
        tm = _PdfMatrix.identity;
        tlm = _PdfMatrix.identity;
      } else if (tok == 'ET') {
        inText = false;
      } else if (inText) {
        if (tok == 'Tf' && operands.length >= 2) {
          final fOp = operands[operands.length - 2];
          final szOp = opNum(operands.length - 1);
          if (fOp is String && fOp.startsWith('/')) {
            activeFontRes = fOp.substring(1);
          }
          if (szOp != null && szOp.abs() > 0.1) {
            fontSize = szOp.abs();
          }
        } else if (tok == 'Tc' && operands.isNotEmpty) {
          final v = opNum(operands.length - 1);
          if (v != null) charSpace = v;
        } else if (tok == 'Tw' && operands.isNotEmpty) {
          final v = opNum(operands.length - 1);
          if (v != null) wordSpace = v;
        } else if (tok == 'Tz' && operands.isNotEmpty) {
          final v = opNum(operands.length - 1);
          if (v != null && v > 0) horizScale = v / 100.0;
        } else if (tok == 'TL' && operands.isNotEmpty) {
          final lOp = opNum(operands.length - 1);
          if (lOp != null) leading = lOp;
        } else if (tok == 'Tj' || tok == 'TJ') {
          emitOperandsText();
        } else if (tok == "'" && operands.isNotEmpty) {
          moveTextLine(0.0, -leading);
          emitOperandsText();
        } else if (tok == '"' && operands.length >= 3) {
          final aw = opNum(operands.length - 3);
          final ac = opNum(operands.length - 2);
          if (aw != null) wordSpace = aw;
          if (ac != null) charSpace = ac;
          moveTextLine(0.0, -leading);
          final strOp = operands.last;
          if (strOp is String && !strOp.startsWith('/')) {
            emitText(strOp);
          }
        } else if (tok == 'T*') {
          moveTextLine(0.0, -leading);
        } else if ((tok == 'Td' || tok == 'TD') && operands.length >= 2) {
          final tx = opNum(operands.length - 2) ?? 0.0;
          final ty = opNum(operands.length - 1) ?? 0.0;
          if (tok == 'TD') leading = -ty;
          moveTextLine(tx, ty);
        } else if (tok == 'Tm' && operands.length >= 6) {
          final a = opNum(operands.length - 6);
          final b = opNum(operands.length - 5);
          final cVal = opNum(operands.length - 4);
          final d = opNum(operands.length - 3);
          final e = opNum(operands.length - 2);
          final f = opNum(operands.length - 1);
          if (a != null &&
              b != null &&
              cVal != null &&
              d != null &&
              e != null &&
              f != null) {
            tm = _PdfMatrix(a, b, cVal, d, e, f);
            tlm = tm;
          }
        }
      }
      operands.clear();
    }
  }

  String _extractPlainTextFromPdfBytes(List<int> bytes) {
    final rawLatin = latin1.decode(bytes, allowInvalid: true);
    final fontResToObj = <String, int>{};
    final fontObjToCmapObj = <int, int>{};
    final fontObjToBaseFont = <int, String>{};
    final fontObjToWidths = <int, Map<int, double>>{};
    final pendingWidthsRef = <int, (int firstChar, int widthsObj)>{};
    final arrayObjMap = <int, List<double>>{};
    final cmapByObj = <int, Map<int, String>>{};
    final mergedCmap = <int, String>{};
    final streamByObj = <int, String>{};
    final streamObjOrder = <int>[];
    final pageContentObjLists = <List<int>>[];

    for (final fm in RegExp(r'/Font\s*<<([\s\S]*?)>>').allMatches(rawLatin)) {
      final dictBody = fm.group(1) ?? '';
      for (final entry in RegExp(
        r'/([A-Za-z0-9_.-]+)\s+(\d+)\s+\d+\s+R',
      ).allMatches(dictBody)) {
        final resName = entry.group(1);
        final objId = int.tryParse(entry.group(2) ?? '');
        if (resName != null && objId != null) {
          fontResToObj[resName] = objId;
        }
      }
    }

    final objMatches = RegExp(
      r'(\d+)\s+\d+\s+obj\b',
    ).allMatches(rawLatin).toList();
    for (var idx = 0; idx < objMatches.length; idx++) {
      final m = objMatches[idx];
      final objNum = int.tryParse(m.group(1) ?? '') ?? -1;
      final objStart = m.end;
      final endObjIdx = rawLatin.indexOf('endobj', objStart);
      final objEnd = endObjIdx != -1
          ? endObjIdx
          : (idx + 1 < objMatches.length
              ? objMatches[idx + 1].start
              : rawLatin.length);
      if (objEnd <= objStart) continue;

      final objHeaderAndBody = rawLatin.substring(objStart, objEnd);
      final trimmedObj = objHeaderAndBody.trim();

      // Standalone numeric array object (e.g. indirect /Widths [ 278 278 ... ])
      if (objNum != -1 &&
          trimmedObj.startsWith('[') &&
          trimmedObj.endsWith(']')) {
        final nums = <double>[];
        for (final nm in RegExp(r'-?\d+(?:\.\d+)?').allMatches(trimmedObj)) {
          final v = double.tryParse(nm.group(0)!);
          if (v != null) nums.add(v);
        }
        if (nums.isNotEmpty) {
          arrayObjMap[objNum] = nums;
        }
      }

      // Font metadata (/BaseFont, /FirstChar, inline or indirect /Widths)
      if (objNum != -1) {
        final bfMatch = RegExp(
          r'/BaseFont\s*/([A-Za-z0-9_+.-]+)',
        ).firstMatch(objHeaderAndBody);
        if (bfMatch != null) {
          fontObjToBaseFont[objNum] = bfMatch.group(1)!;
        }
        final fcMatch = RegExp(
          r'/FirstChar\s+(\d+)',
        ).firstMatch(objHeaderAndBody);
        if (fcMatch != null) {
          final firstChar = int.tryParse(fcMatch.group(1)!) ?? 0;
          final inlineW = RegExp(
            r'/Widths\s*\[([\s\S]*?)\]',
          ).firstMatch(objHeaderAndBody);
          final refW = RegExp(
            r'/Widths\s+(\d+)\s+\d+\s+R',
          ).firstMatch(objHeaderAndBody);
          if (inlineW != null) {
            final map = <int, double>{};
            var code = firstChar;
            for (final nm in RegExp(
              r'-?\d+(?:\.\d+)?',
            ).allMatches(inlineW.group(1)!)) {
              final v = double.tryParse(nm.group(0)!);
              if (v != null) map[code] = v;
              code++;
            }
            if (map.isNotEmpty) fontObjToWidths[objNum] = map;
          } else if (refW != null) {
            final wObj = int.tryParse(refW.group(1)!);
            if (wObj != null) {
              pendingWidthsRef[objNum] = (firstChar, wObj);
            }
          }
        }
      }

      // Capture /Type /Page objects and their /Contents stream object IDs
      if (RegExp(r'/Type\s*/Page\b(?!s)').hasMatch(objHeaderAndBody)) {
        final singleRef = RegExp(
          r'/Contents\s+(\d+)\s+\d+\s+R',
        ).firstMatch(objHeaderAndBody);
        final arrayRef = RegExp(
          r'/Contents\s*\[([\s\S]*?)\]',
        ).firstMatch(objHeaderAndBody);
        final refs = <int>[];
        if (singleRef != null) {
          final id = int.tryParse(singleRef.group(1) ?? '');
          if (id != null) refs.add(id);
        } else if (arrayRef != null) {
          for (final rm in RegExp(
            r'(\d+)\s+\d+\s+R',
          ).allMatches(arrayRef.group(1) ?? '')) {
            final id = int.tryParse(rm.group(1) ?? '');
            if (id != null) refs.add(id);
          }
        }
        if (refs.isNotEmpty) {
          pageContentObjLists.add(refs);
        }
      }

      final tuMatch = RegExp(
        r'/ToUnicode\s+(\d+)\s+\d+\s+R',
      ).firstMatch(objHeaderAndBody);
      if (tuMatch != null && objNum != -1) {
        final tuObj = int.tryParse(tuMatch.group(1) ?? '');
        if (tuObj != null) {
          fontObjToCmapObj[objNum] = tuObj;
        }
      }

      final sRel = objHeaderAndBody.indexOf('stream');
      if (sRel == -1) continue;
      if (sRel >= 3 && objHeaderAndBody.substring(sRel - 3, sRel) == 'end') {
        continue;
      }

      final dictPart = objHeaderAndBody.substring(0, sRel);
      var dataStart = objStart + sRel + 6;
      if (dataStart < bytes.length && bytes[dataStart] == 13) dataStart++;
      if (dataStart < bytes.length && bytes[dataStart] == 10) {
        dataStart++;
      } else {
        continue;
      }

      final eIdx = rawLatin.indexOf('endstream', dataStart);
      if (eIdx == -1 || eIdx > objEnd + 9) continue;

      var dataEnd = eIdx;
      if (dataEnd > dataStart && bytes[dataEnd - 1] == 10) dataEnd--;
      if (dataEnd > dataStart && bytes[dataEnd - 1] == 13) dataEnd--;
      if (dataEnd <= dataStart) continue;

      String? decodedStream;
      if (dictPart.contains('/FlateDecode')) {
        try {
          final inflated = zlib.decode(bytes.sublist(dataStart, dataEnd));
          decodedStream = latin1.decode(inflated, allowInvalid: true);
        } catch (_) {
          continue;
        }
      } else if (!dictPart.contains('/DCTDecode') &&
          !dictPart.contains('/JPXDecode')) {
        decodedStream = latin1.decode(
          bytes.sublist(dataStart, dataEnd),
          allowInvalid: true,
        );
      }

      if (decodedStream == null) continue;
      if (decodedStream.contains('beginbfchar') ||
          decodedStream.contains('beginbfrange')) {
        final map = <int, String>{};
        _parseToUnicodeCmap(decodedStream, map);
        if (map.isNotEmpty) {
          if (objNum != -1) cmapByObj[objNum] = map;
          mergedCmap.addAll(map);
        }
      } else if (decodedStream.contains('BT')) {
        final key = objNum != -1 ? objNum : -(streamObjOrder.length + 1);
        streamByObj[key] = decodedStream;
        streamObjOrder.add(key);
      }
    }

    // Resolve indirect /Widths N 0 R references
    for (final entry in pendingWidthsRef.entries) {
      final (firstChar, wObj) = entry.value;
      final arr = arrayObjMap[wObj];
      if (arr != null) {
        final map = <int, double>{};
        for (var k = 0; k < arr.length; k++) {
          map[firstChar + k] = arr[k];
        }
        fontObjToWidths[entry.key] = map;
      }
    }

    // Group content streams by PDF Page so pages never interleave or reorder
    final pagesStreams = <List<String>>[];
    final usedStreamObjs = <int>{};
    for (final objRefs in pageContentObjLists) {
      final pageStreams = <String>[];
      for (final ref in objRefs) {
        final st = streamByObj[ref];
        if (st != null) {
          pageStreams.add(st);
          usedStreamObjs.add(ref);
        }
      }
      if (pageStreams.isNotEmpty) {
        pagesStreams.add(pageStreams);
      }
    }
    if (pagesStreams.isEmpty) {
      for (final key in streamObjOrder) {
        pagesStreams.add([streamByObj[key]!]);
      }
    } else {
      for (final key in streamObjOrder) {
        if (!usedStreamObjs.contains(key)) {
          pagesStreams.add([streamByObj[key]!]);
        }
      }
    }

    final runs = <_PdfTextRun>[];
    for (var pIdx = 0; pIdx < pagesStreams.length; pIdx++) {
      for (final stream in pagesStreams[pIdx]) {
        _parsePdfContentStream(
          stream,
          pageIndex: pIdx,
          runs: runs,
          fontResToObj: fontResToObj,
          fontObjToCmapObj: fontObjToCmapObj,
          cmapByObj: cmapByObj,
          mergedCmap: mergedCmap,
          fontObjToBaseFont: fontObjToBaseFont,
          fontObjToWidths: fontObjToWidths,
        );
      }
    }

    final rawLines = <String>[];
    for (var pIdx = 0; pIdx < pagesStreams.length; pIdx++) {
      final pageRuns = runs.where((r) => r.pageIndex == pIdx).toList();
      if (pageRuns.isEmpty) continue;

      final lineClusters = <List<_PdfTextRun>>[];
      for (final run in pageRuns) {
        List<_PdfTextRun>? matchedCluster;
        final tol = (run.fontSize * 0.32).clamp(2.5, 5.5);
        for (final cluster in lineClusters) {
          if ((run.y - cluster.first.y).abs() <= tol) {
            matchedCluster = cluster;
            break;
          }
        }
        if (matchedCluster != null) {
          matchedCluster.add(run);
        } else {
          lineClusters.add([run]);
        }
      }

      // Sort lines top-to-bottom in canonical PDF device coordinates (+Y is up)
      lineClusters.sort((a, b) => b.first.y.compareTo(a.first.y));

      if (rawLines.isNotEmpty) {
        rawLines.add('');
      }

      double? prevLineY;
      for (final cluster in lineClusters) {
        cluster.sort((a, b) => a.x.compareTo(b.x));
        final lineY = cluster.first.y;
        final lineFont = cluster.first.fontSize;
        if (prevLineY != null && (prevLineY - lineY) > lineFont * 1.55) {
          rawLines.add('');
        }
        prevLineY = lineY;

        final lineBuf = StringBuffer();
        double? prevEndX;
        for (final r in cluster) {
          final rawPart = r.text;
          if (rawPart.trim().isEmpty) continue;
          if (lineBuf.isEmpty) {
            lineBuf.write(rawPart.trimLeft());
          } else {
            final cur = lineBuf.toString();
            final trimmedLeft = rawPart.trimLeft();
            final hadLeadingSpace = rawPart.length != trimmedLeft.length;
            final gap = prevEndX != null ? (r.x - prevEndX) : 0.0;
            final punctBoundary =
                RegExp(r'[:;,.!?)\]]$').hasMatch(cur) &&
                RegExp(r'''^[A-Za-z0-9(\["']''').hasMatch(trimmedLeft);
            final needsSpace =
                hadLeadingSpace ||
                (!cur.endsWith(' ') &&
                    (gap > r.fontSize * 0.085 ||
                        (punctBoundary && gap >= -r.fontSize * 0.05)) &&
                    !RegExp(r'^[,.;:!?)\]]').hasMatch(trimmedLeft) &&
                    !cur.endsWith('(') &&
                    !cur.endsWith('['));
            if (needsSpace && !cur.endsWith(' ')) {
              lineBuf.write(' ');
            }
            lineBuf.write(trimmedLeft);
          }
          prevEndX = r.endX;
        }
        final assembled = lineBuf
            .toString()
            .replaceAll(RegExp(r'\s{2,}'), ' ')
            .trim();
        final isRunningStamp = RegExp(
          r'^(?:\d+\.?|script\s+pro|page\s+\d+(?:\s+of\s+\d+)?)$',
          caseSensitive: false,
        ).hasMatch(assembled);
        if (assembled.isNotEmpty && !isRunningStamp) {
          rawLines.add(assembled);
        }
      }
    }

    final cleanedPdfLines = _reflowExtractedPdfLines(rawLines);
    rawLines
      ..clear()
      ..addAll(cleanedPdfLines);

    final firstSceneIdx = rawLines.indexWhere(
      (l) => RegExp(
        r'^(INT\.|EXT\.|INT\./EXT\.|I/E\.)',
        caseSensitive: false,
      ).hasMatch(l),
    );
    if (firstSceneIdx > 0) {
      final headerLines = rawLines
          .sublist(0, firstSceneIdx)
          .where((l) => l.isNotEmpty)
          .toList();
      final bodyLines = rawLines.sublist(firstSceneIdx);
      final fountainHeader = <String>[];
      if (headerLines.isNotEmpty) {
        fountainHeader.add('Title: ${headerLines.first}');
      }
      final writtenByIdx = headerLines.indexWhere(
        (l) =>
            l.toLowerCase().startsWith('written by') ||
            l.toLowerCase().startsWith('by '),
      );
      if (writtenByIdx != -1) {
        fountainHeader.add('Credit: ${headerLines[writtenByIdx]}');
        if (writtenByIdx + 1 < headerLines.length) {
          fountainHeader.add('Author: ${headerLines[writtenByIdx + 1]}');
        }
      }
      return '${fountainHeader.join('\n')}\n\n${bodyLines.join('\n')}';
    }

    return rawLines.join('\n');
  }

  List<String> _reflowExtractedPdfLines(List<String> lines) {
    final sceneStart = RegExp(
      r'^(INT\.?/EXT\.?|INT\.?|EXT\.?|I/E\.?)(?:\s+|\s*[-–—]\s*)',
      caseSensitive: false,
    );
    final transEnd = RegExp(
      r'(?:TO:|FADE IN:|FADE OUT\.|CUT TO BLACK\.)$',
    );
    final shotPrefix = RegExp(
      r'^(?:NEW ANGLE|ANGLE ON|CLOSE ON|CLOSE UP|WIDE SHOT|POV|INSERT|BACK TO)\b',
    );

    final inlineDialStart = RegExp(
      r"^[A-Za-z][A-Za-z0-9 .'\-()]{1,28}:\s*\S",
    );
    bool isScene(String s) => sceneStart.hasMatch(s);
    bool isInlineDial(String s) =>
        inlineDialStart.hasMatch(s) && !s.toLowerCase().startsWith('http');
    bool isTrans(String s) =>
        (s.startsWith('>') && !s.endsWith('<')) ||
        (transEnd.hasMatch(s) && s == s.toUpperCase());
    bool isCharCue(String s) =>
        s.length <= 42 &&
        !isScene(s) &&
        !isTrans(s) &&
        !shotPrefix.hasMatch(s) &&
        !s.startsWith('(') &&
        RegExp(r'[A-Z]').hasMatch(s) &&
        s == s.toUpperCase();

    // 1. Normalize INT - / EXT - sluglines and collapse blank lines right after character cues
    final normalized = <String>[];
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim();
      if (line.isEmpty) {
        final prevNonEmpty =
            normalized.isNotEmpty ? normalized.last : '';
        var nextNonEmpty = '';
        for (var j = i + 1; j < lines.length; j++) {
          if (lines[j].trim().isNotEmpty) {
            nextNonEmpty = lines[j].trim();
            break;
          }
        }
        if (prevNonEmpty.isNotEmpty &&
            isCharCue(prevNonEmpty) &&
            nextNonEmpty.isNotEmpty &&
            !isScene(nextNonEmpty) &&
            !isTrans(nextNonEmpty) &&
            !isCharCue(nextNonEmpty)) {
          continue;
        }
        if (normalized.isNotEmpty && normalized.last.isNotEmpty) {
          normalized.add('');
        }
        continue;
      }

      line = line.replaceFirstMapped(sceneStart, (m) {
        final p = m.group(1)!.toUpperCase();
        if (p.startsWith('INT') && p.contains('EXT')) return 'INT./EXT. ';
        if (p.startsWith('I/E')) return 'I/E. ';
        if (p.startsWith('INT')) return 'INT. ';
        return 'EXT. ';
      });
      normalized.add(line);
    }

    // 2. Unwrap hard-wrapped lines within action and dialogue paragraphs
    final out = <String>[];
    var inDialogue = false;
    for (final line in normalized) {
      if (line.isEmpty) {
        inDialogue = false;
        if (out.isNotEmpty && out.last.isNotEmpty) out.add('');
        continue;
      }
      if (isScene(line) || isTrans(line)) {
        inDialogue = false;
        out.add(line);
        continue;
      }
      if (isCharCue(line)) {
        inDialogue = true;
        out.add(line);
        continue;
      }
      if (inDialogue) {
        if (line.startsWith('(') && line.endsWith(')')) {
          out.add(line);
        } else if (out.isNotEmpty &&
            out.last.isNotEmpty &&
            !isCharCue(out.last) &&
            !(out.last.startsWith('(') && out.last.endsWith(')'))) {
          out[out.length - 1] = '${out.last} $line';
        } else {
          out.add(line);
        }
        continue;
      }
      if (isInlineDial(line)) {
        inDialogue = false;
        out.add(line);
        continue;
      }
      if (out.isNotEmpty &&
          out.last.isNotEmpty &&
          !isScene(out.last) &&
          !isTrans(out.last) &&
          !isInlineDial(out.last) &&
          !shotPrefix.hasMatch(out.last)) {
        out[out.length - 1] = '${out.last} $line';
      } else {
        out.add(line);
      }
    }
    return out;
  }

  String _smartAutoFormatScreenplayText(String raw) {
    final cleanedLines = raw
        .split(RegExp(r'\r?\n'))
        .map(
          (l) => l
              .trim()
              .replaceFirst(
                RegExp(
                  r'\s+page\s+\d+(?:\s+of\s+\d+)?$',
                  caseSensitive: false,
                ),
                '',
              )
              .trim(),
        )
        .where(
          (l) => !RegExp(
            r'^page\s+\d+(?:\s+of\s+\d+)?$',
            caseSensitive: false,
          ).hasMatch(l),
        )
        .toList();

    final looseScenePat = RegExp(
      r'^(?:scene\s*\d+\s*[-:.]\s*)?(int|ext|int/ext|int\./ext|i/e|interior|exterior)\.?\s+(.+)$',
      caseSensitive: false,
    );
    final inlineDialoguePat =
        RegExp(r"^([A-Za-z][A-Za-z0-9 .'\-()]{1,28}):\s*(.+)$");
    final standaloneCharPat = RegExp(r"^([A-Za-z][A-Za-z0-9 .'\-()]{1,28})$");
    final transPat = RegExp(
      r'^(cut to|cut to black|smash cut to|match cut to|jump cut to|dissolve to|wipe to|fade in|fade out|fade to|fade to black|iris in|iris out):?\.?$',
      caseSensitive: false,
    );
    final metaHeaderPat = RegExp(
      r'^(Title|Credit|Author|Source|Draft date|Contact):\s*(.+)$',
      caseSensitive: false,
    );

    final metaLines = <String>[];
    var bodyStart = 0;

    // Preserve any existing Fountain Title Page key-value headers
    while (bodyStart < cleanedLines.length) {
      final l = cleanedLines[bodyStart];
      if (l.isEmpty) {
        bodyStart++;
        continue;
      }
      if (metaHeaderPat.hasMatch(l)) {
        metaLines.add(l);
        bodyStart++;
      } else {
        break;
      }
    }

    // Detect an unformatted title banner before the opening transition or scene
    if (metaLines.isEmpty) {
      final firstBodyIdx = cleanedLines.indexWhere(
        (l) =>
            l.isNotEmpty &&
            (looseScenePat.hasMatch(l) || transPat.hasMatch(l)),
      );
      if (firstBodyIdx > 0) {
        final preLines = cleanedLines
            .sublist(0, firstBodyIdx)
            .where((l) => l.isNotEmpty)
            .toList();
        if (preLines.length <= 3 &&
            preLines.every((l) => !RegExp(r'[.!?]$').hasMatch(l))) {
          var rawTitle = preLines.first;
          rawTitle = rawTitle.replaceFirst(
            RegExp(
              r'\s*[-–—]\s*(unformatted|plain\s*text|sample|draft|screenplay).*$',
              caseSensitive: false,
            ),
            '',
          );
          if (rawTitle.trim().isNotEmpty) {
            metaLines.add('Title: ${rawTitle.trim().toUpperCase()}');
          }
          for (var k = 1; k < preLines.length; k++) {
            final extra = preLines[k];
            if (RegExp(r'^(written\s+by|by)\b', caseSensitive: false)
                .hasMatch(extra)) {
              metaLines.add('Credit: $extra');
            } else if (metaLines.any((m) => m.startsWith('Credit:'))) {
              metaLines.add('Author: $extra');
            }
          }
          bodyStart = firstBodyIdx;
        }
      }
    }

    final out = <String>[];
    if (metaLines.isNotEmpty) {
      out.addAll(metaLines);
      out.add('');
    }

    var inDialogue = false;

    void ensureBlankLine() {
      if (out.isNotEmpty && out.last.isNotEmpty) {
        out.add('');
      }
    }

    bool isBlockBoundary(String line) {
      return line.isEmpty ||
          looseScenePat.hasMatch(line) ||
          transPat.hasMatch(line) ||
          inlineDialoguePat.hasMatch(line);
    }

    for (var i = bodyStart; i < cleanedLines.length; i++) {
      final line = cleanedLines[i];
      if (line.isEmpty) {
        inDialogue = false;
        ensureBlankLine();
        continue;
      }

      // 1. Implicit or unpunctuated scene headings (e.g. "int harbor terminal night")
      final sm = looseScenePat.firstMatch(line);
      if (sm != null && line.length <= 75 && !line.endsWith('.')) {
        inDialogue = false;
        var prefix = sm.group(1)!.toUpperCase();
        if (prefix == 'INTERIOR') prefix = 'INT';
        if (prefix == 'EXTERIOR') prefix = 'EXT';
        if (prefix == 'INT/EXT') prefix = 'INT./EXT';
        var rest = sm.group(2)!.trim().toUpperCase();
        if (!RegExp(
          r'\b(DAY|NIGHT|DAWN|DUSK|CONTINUOUS|LATER|MORNING|EVENING)\b',
        ).hasMatch(rest)) {
          rest = '$rest - DAY';
        } else if (!rest.contains(' - ')) {
          rest = rest.replaceFirstMapped(
            RegExp(
              r'\s+(DAY|NIGHT|DAWN|DUSK|CONTINUOUS|LATER|MORNING|EVENING)$',
            ),
            (m) => ' - ${m.group(1)}',
          );
        }
        ensureBlankLine();
        out.add('$prefix. $rest');
        out.add('');
        continue;
      }

      // 2. Transitions ("cut to", "fade in", "fade out")
      final tm = transPat.firstMatch(line);
      if (tm != null) {
        inDialogue = false;
        var t = tm.group(1)!.toUpperCase();
        if (t.endsWith('TO')) t = '$t:';
        if (t == 'FADE IN') t = 'FADE IN:';
        if (t == 'FADE OUT') t = 'FADE OUT.';
        if (t == 'CUT TO BLACK') t = 'CUT TO BLACK.';
        ensureBlankLine();
        out.add(t);
        out.add('');
        continue;
      }

      // 3. Inline "CHARACTER: Dialogue" or "CHARACTER: (paren) Dialogue"
      final dm = inlineDialoguePat.firstMatch(line);
      if (dm != null && !line.toLowerCase().startsWith('http')) {
        final speaker = dm.group(1)!.trim().toUpperCase();
        var speech = dm.group(2)!.trim();
        ensureBlankLine();
        out.add(speaker);
        final parenLead = RegExp(r'^(\([^)]+\))\s*(.+)$').firstMatch(speech);
        if (parenLead != null) {
          out.add(parenLead.group(1)!);
          speech = parenLead.group(2)!;
        }
        out.add(speech);
        inDialogue = true;
        continue;
      }

      // 4. Standalone character name on its own line followed immediately by dialogue
      if (standaloneCharPat.hasMatch(line) &&
          line.split(RegExp(r'\s+')).length <= 4 &&
          !line.endsWith('.') &&
          !line.endsWith('!') &&
          !line.endsWith('?') &&
          i + 1 < cleanedLines.length) {
        final nextLine = cleanedLines[i + 1];
        if (!isBlockBoundary(nextLine) && nextLine.length <= 140) {
          ensureBlankLine();
          out.add(line.toUpperCase());
          inDialogue = true;
          continue;
        }
      }

      // 5. Parenthetical inside an active dialogue block
      if (inDialogue && line.startsWith('(') && line.endsWith(')')) {
        out.add(line);
        continue;
      }

      // 6. Regular action or continuation of dialogue (merge soft-wrapped lines)
      if (out.isNotEmpty &&
          out.last.isNotEmpty &&
          !(inDialogue &&
              (out.last == out.last.toUpperCase() ||
                  (out.last.startsWith('(') && out.last.endsWith(')'))))) {
        out[out.length - 1] = '${out.last} $line';
      } else {
        out.add(line);
      }
    }

    return out.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  Future<void> _showImportModeDialog() async {
    final isPro = widget.monetization.isPro;
    final cs = Theme.of(context).colorScheme;
    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text(
          'Import Script',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Choose your script format:',
              style: TextStyle(
                fontSize: 13,
                color: cs.onSurface.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop('fdx'),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(14),
                side: BorderSide(color: cs.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.description_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isPro
                              ? 'Final Draft (.fdx)'
                              : 'Final Draft (.fdx) • Pro',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isPro
                        ? 'Final Draft XML (.fdx) — imports scenes, dialogue & revisions'
                        : 'Pro Studio feature (\$2 Lifetime, zero ads) — imports .fdx directly',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop('fountain'),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(14),
                side: BorderSide(color: cs.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.description_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isPro
                              ? 'Fountain / WGA PDF'
                              : 'Fountain / WGA PDF • Ad',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isPro
                        ? 'Fountain (.fountain) or WGA PDF — imports scenes directly'
                        : 'Watch a short ad to import .fountain or formatted WGA PDF',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('plain'),
              style: FilledButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_fix_high, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isPro
                              ? 'Plain Text (Auto-Format)'
                              : 'Plain Text (Auto-Format • Ad)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isPro
                        ? 'Unformatted .txt or .pdf — structures scenes, characters & dialogue'
                        : 'Unformatted .txt or .pdf — watch a short ad to auto-format into screenplay',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (mode == null || !mounted) return;

    if (mode == 'fdx' && !widget.monetization.isPro) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Final Draft (.fdx) import is a Pro Studio feature (\$2 Lifetime, zero ads).',
            ),
          ),
        );
      return;
    }

    await _importScriptWithMode(mode: mode);
  }

  Future<void> _importScriptWithMode({required String mode}) async {
    final file = await openFile();
    if (file == null) return;

    final nameLower = Uri.decodeFull(file.name).toLowerCase().trim();
    final pathLower = Uri.decodeFull(file.path).toLowerCase().trim();
    bool hasExt(String ext) =>
        nameLower.endsWith(ext) || pathLower.endsWith(ext);

    final bytes = await file.readAsBytes();
    final startsWithPdfMagic = bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D;

    var isPdf = hasExt('.pdf') || startsWithPdfMagic;
    var isFdx = !isPdf && hasExt('.fdx');
    var isFountain = !isPdf && !isFdx && hasExt('.fountain');
    var isTxt = !isPdf && !isFdx && !isFountain && hasExt('.txt');

    String? decodedText;
    if (!isPdf) {
      decodedText = utf8.decode(bytes, allowMalformed: true);
      if (!isFdx &&
          RegExp(r'<FinalDraft\b', caseSensitive: false)
              .hasMatch(decodedText)) {
        isFdx = true;
      } else if (!isFdx && !isFountain && !isTxt) {
        if (mode == 'fountain') {
          isFountain = true;
        } else if (mode == 'plain') {
          isTxt = true;
        }
      }
    }

    if (!isFdx && !isFountain && !isPdf && !isTxt) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Unsupported file. Select a .fdx, .fountain, .pdf, or .txt script.',
              ),
            ),
          );
      }
      return;
    }

    if (isFdx && !widget.monetization.isPro) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Final Draft (.fdx) import is a Pro Studio feature (\$2 Lifetime, zero ads).',
              ),
            ),
          );
      }
      return;
    }

    final baseName = file.name.trim().isNotEmpty
        ? Uri.decodeFull(file.name.trim())
        : Uri.decodeFull(file.path.split('/').last);
    final fallbackTitle = baseName
        .replaceAll(
          RegExp(r'\.(fdx|fountain|pdf|txt)$', caseSensitive: false),
          '',
        )
        .toUpperCase();
    final newId = 'scr_${DateTime.now().microsecondsSinceEpoch}';

    if (isFdx) {
      final xml = decodedText ?? utf8.decode(bytes, allowMalformed: true);
      final imported = FdxImporter.import(
        xml,
        id: newId,
        fallbackTitle: fallbackTitle,
      );
      await widget.repository.save(imported);
      await _loadScripts();
      if (!mounted) return;
      _openEditor(imported);
      return;
    }

    String content;
    if (isPdf) {
      content = _extractPlainTextFromPdfBytes(bytes);
      if (content.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not extract selectable text from this PDF (scanned/image PDF).',
              ),
            ),
          );
        }
        return;
      }
    } else {
      content = decodedText ?? utf8.decode(bytes, allowMalformed: true);
    }

    final isPlainText = mode == 'plain';
    if (!widget.monetization.isPro) {
      final allowed = await widget.monetization.authorizePdfExport();
      if (!allowed) {
        if (!mounted) return;
        final actionLabel =
            isPlainText ? 'Smart Auto-Format' : 'Fountain import';
        final msg = widget.monetization.isCooldownActive
            ? 'Hourly ad limit reached — next free $actionLabel in ${widget.monetization.cooldownRemainingLabel} (or Go Pro)'
            : 'Finish the short clip to unlock $actionLabel';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
        return;
      }
    }

    if (isPlainText) {
      content = _smartAutoFormatScreenplayText(content);
    }

    if (!mounted) return;

    var imported = FountainCodec.decode(
      content,
      id: newId,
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

  void _showPrivacyPolicyDialog() {
    const policyUrl = 'https://bravinevans.github.io/DraftLine/privacy.html';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Text(
            '1. Local Storage\nAll screenplays, breakdowns, beat boards, and exports stay locally on your device. DraftLine has no accounts or cloud servers.\n\n'
            '2. Google AdMob\nOptional rewarded video ads on the free tier use Google AdMob, which may process your Android Advertising ID and ad diagnostics.\n\n'
            '3. Google Play Billing\nThe one-time Lifetime Pro upgrade (draftline_pro_lifetime) is processed securely by Google Play Billing.\n\n'
            '4. Contact\nbravinevans1@gmail.com\n\n'
            'Full policy:\n$policyUrl',
            style: TextStyle(fontSize: 13, height: 1.45),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(const ClipboardData(text: policyUrl));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Privacy Policy URL copied.')),
              );
            },
            child: const Text('Copy URL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLifetime = widget.monetization.isLifetimePro;
    final isPreview = widget.monetization.isPreviewActive;
    final isPro = widget.monetization.isPro;
    final visibleScripts = _filteredScripts;
    final totalWords = _scripts.fold<int>(0, (sum, s) => sum + s.wordCount);

    final String badgeText;
    if (isLifetime) {
      badgeText = 'PRO STUDIO';
    } else if (isPreview) {
      badgeText = 'PRO PREVIEW';
    } else {
      badgeText = 'GET PRO';
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: cs.surface,
        elevation: 0,
        title: Row(
          children: [
            const DraftLineLogoMark(size: 34),
            const SizedBox(width: 10),
            const Text(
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
            tooltip: 'Studio Intro',
            icon: const Icon(Icons.play_circle_outline, size: 20),
            onPressed: _openStudioIntro,
          ),
          IconButton(
            tooltip: 'Privacy Policy',
            icon: const Icon(Icons.privacy_tip_outlined, size: 20),
            onPressed: _showPrivacyPolicyDialog,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 2),
            child: GestureDetector(
              onTap: _showProStudioSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isPro
                        ? const [Color(0xFF09090B), Color(0xFF18181B)]
                        : const [Color(0xFF09090B), Color(0xFF18181B)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isPro
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF09090B),
                    width: 1.1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.workspace_premium,
                      size: 14,
                      color: const Color(0xFFFAFAFA),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      badgeText,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: Color(0xFFFAFAFA),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Divider(height: 1, color: cs.outline),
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
                        isLifetime
                            ? 'LIFETIME PRO'
                            : (isPreview
                                ? 'PREVIEW (${widget.monetization.previewRemainingLabel.toUpperCase()})'
                                : 'OFFLINE STUDIO'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: isPro
                              ? const Color(0xFF09090B)
                              : cs.onSurface.withValues(alpha: 0.65),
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
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 152),
                          itemCount: visibleScripts.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, idx) {
                            final script = visibleScripts[idx];
                            final pageLabel =
                                _cachedPageLabels[script.id] ?? '1/8 pg';
                            final sceneCount = script.sceneCount;
                            final wordCount = script.wordCount;
                            final author = script.titlePage.author.trim();

                            return InkWell(
                              onTap: () => _openEditor(script),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  14,
                                  6,
                                  14,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: cs.outline),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.03),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 54,
                                      height: 68,
                                      decoration: BoxDecoration(
                                        color: cs.onSurface.withValues(
                                          alpha: 0.035,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: cs.outline),
                                      ),
                                      child: Stack(
                                        children: [
                                          const Positioned(
                                            top: 6,
                                            left: 6,
                                            child: _BrassBrad(),
                                          ),
                                          Center(
                                            child: Icon(
                                              Icons.movie_creation_outlined,
                                              size: 22,
                                              color: const Color(0xFF09090B)
                                                  .withValues(alpha: 0.9),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  script.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontFamily: 'CourierPrime',
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 15.5,
                                                    letterSpacing: -0.2,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: cs.onSurface
                                                      .withValues(alpha: 0.04),
                                                  border: Border.all(
                                                    color: cs.outline,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                ),
                                                child: Text(
                                                  pageLabel.toUpperCase(),
                                                  style: const TextStyle(
                                                    fontFamily: 'CourierPrime',
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            _openingSlugline(script),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'CourierPrime',
                                              fontSize: 12,
                                              color: cs.onSurface
                                                  .withValues(alpha: 0.72),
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
                                                  .withValues(alpha: 0.54),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      icon: Icon(
                                        Icons.more_vert,
                                        size: 19,
                                        color: cs.onSurface
                                            .withValues(alpha: 0.55),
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
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'hub_import_fab',
            onPressed: _showImportModeDialog,
            backgroundColor: cs.surface,
            foregroundColor: cs.onSurface,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: cs.outline),
            ),
            icon: const Icon(Icons.file_open_outlined, size: 19),
            label: const Text(
              'Import',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            heroTag: 'hub_new_script_fab',
            onPressed: _createNewScript,
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            icon: const Icon(Icons.add),
            label: const Text(
              'New Script',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProBenefitRow extends StatelessWidget {
  const _ProBenefitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 17, color: const Color(0xFF09090B)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: cs.onSurface.withValues(alpha: 0.68),
                  ),
                ),
              ],
            ),
          ),
        ],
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
          colors: [Color(0xFFFAFAFA), Color(0xFFDC2626)],
        ),
        border: Border.all(color: const Color(0xFF991B1B), width: 0.6),
      ),
    );
  }
}

class _PdfTextRun {
  const _PdfTextRun({
    required this.pageIndex,
    required this.x,
    required this.endX,
    required this.y,
    required this.fontSize,
    required this.text,
  });

  final int pageIndex;
  final double x;
  final double endX;
  final double y;
  final double fontSize;
  final String text;
}

class _PdfMatrix {
  const _PdfMatrix(this.a, this.b, this.c, this.d, this.e, this.f);

  static const identity = _PdfMatrix(1, 0, 0, 1, 0, 0);

  final double a;
  final double b;
  final double c;
  final double d;
  final double e;
  final double f;

  _PdfMatrix multiply(_PdfMatrix m) {
    return _PdfMatrix(
      a * m.a + b * m.c,
      a * m.b + b * m.d,
      c * m.a + d * m.c,
      c * m.b + d * m.d,
      e * m.a + f * m.c + m.e,
      e * m.b + f * m.d + m.f,
    );
  }

  (double, double) transformPoint(double x, double y) {
    return (x * a + y * c + e, x * b + y * d + f);
  }

  double get scaleY => d.abs() > 1e-6 ? d.abs() : c.abs();
}
