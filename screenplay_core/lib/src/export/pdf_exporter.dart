import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/screenplay.dart';
import '../models/script_block.dart';

class PdfExporter {
  static Future<Uint8List> export(
    Screenplay script, {
    String? watermarkText,
    bool includeTitlePage = true,
    ByteData? regularFontData,
    ByteData? boldFontData,
    ByteData? italicFontData,
    ByteData? boldItalicFontData,
  }) async {
    final doc = pw.Document(
      title: script.titlePage.title,
      author: script.titlePage.author,
      creator: 'DraftLine Screenwriting Studio',
    );

    final regBytes = regularFontData ?? _loadLocalFont('CourierPrime-Regular.ttf');
    final boldBytes = boldFontData ?? _loadLocalFont('CourierPrime-Bold.ttf');
    final italicBytes = italicFontData ?? _loadLocalFont('CourierPrime-Italic.ttf');
    final boldItalicBytes =
        boldItalicFontData ?? _loadLocalFont('CourierPrime-BoldItalic.ttf');

    final pw.Font courier =
        regBytes != null ? pw.Font.ttf(regBytes) : pw.Font.courier();
    final pw.Font courierBold =
        boldBytes != null ? pw.Font.ttf(boldBytes) : pw.Font.courierBold();
    final pw.Font courierItalic = italicBytes != null
        ? pw.Font.ttf(italicBytes)
        : pw.Font.courierOblique();
    final pw.Font courierBoldItalic = boldItalicBytes != null
        ? pw.Font.ttf(boldItalicBytes)
        : pw.Font.courierBoldOblique();

    final baseStyle = pw.TextStyle(
      font: courier,
      fontBold: courierBold,
      fontItalic: courierItalic,
      fontBoldItalic: courierBoldItalic,
      fontSize: 12,
      lineSpacing: 2,
      color: PdfColors.black,
    );

    final boldStyle = baseStyle.copyWith(
      font: courierBold,
      fontWeight: pw.FontWeight.bold,
    );

    // 1. WGA Standard Title Page
    if (includeTitlePage) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.letter,
          margin: const pw.EdgeInsets.only(
            left: 1.5 * PdfPageFormat.inch,
            right: 1.0 * PdfPageFormat.inch,
            top: 1.0 * PdfPageFormat.inch,
            bottom: 1.0 * PdfPageFormat.inch,
          ),
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Spacer(flex: 3),
                pw.Center(
                  child: pw.Text(
                    script.titlePage.title.toUpperCase(),
                    style: boldStyle,
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                if (script.titlePage.credit.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 18),
                  pw.Center(
                    child: pw.Text(
                      script.titlePage.credit,
                      style: baseStyle,
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                ],
                if (script.titlePage.author.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 12),
                  pw.Center(
                    child: pw.Text(
                      script.titlePage.author,
                      style: baseStyle,
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                ],
                pw.Spacer(flex: 4),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(script.titlePage.contact, style: baseStyle),
                    pw.Text(script.titlePage.draftDate, style: baseStyle),
                  ],
                ),
              ],
            );
          },
        ),
      );
    }

    // Pre-process blocks for WGA automatic (CONT'D) when same character resumes after Action
    final normalizedBlocks = _applyAutomaticContd(script.blocks);

    // 2. Script Body Pages (US Letter 8.5"x11", 1.5" left margin, 1.0" top/right/bottom)
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.only(
          left: 1.5 * PdfPageFormat.inch,
          right: 1.0 * PdfPageFormat.inch,
          top: 1.0 * PdfPageFormat.inch,
          bottom: 1.0 * PdfPageFormat.inch,
        ),
        header: (context) {
          final scriptPage =
              includeTitlePage ? context.pageNumber - 1 : context.pageNumber;
          if (scriptPage <= 1) return pw.SizedBox.shrink();
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Text('$scriptPage.', style: baseStyle),
          );
        },
        footer: (context) {
          if (watermarkText == null || watermarkText.trim().isEmpty) {
            return pw.SizedBox.shrink();
          }
          return pw.Container(
            alignment: pw.Alignment.center,
            margin: const pw.EdgeInsets.only(top: 8),
            child: pw.Text(
              watermarkText.toUpperCase(),
              style: baseStyle.copyWith(
                fontSize: 9,
                color: PdfColors.grey500,
              ),
            ),
          );
        },
        build: (context) {
          final widgets = <pw.Widget>[];
          for (var i = 0; i < normalizedBlocks.length; i++) {
            final b = normalizedBlocks[i];
            final text = b.text.trim();
            if (text.isEmpty) continue;

            // Split long dialogue blocks (> 14 lines) with WGA (MORE) and CHARACTER (CONT'D)
            if (b.type == BlockType.dialogue && text.length > 480) {
              final prevSpeaker = _findPrecedingCharacter(normalizedBlocks, i);
              widgets.addAll(
                _buildSplitDialogueWidgets(b, prevSpeaker, baseStyle, boldStyle),
              );
            } else {
              widgets.add(
                _buildBlockWidget(
                  b,
                  baseStyle,
                  boldStyle,
                  showSceneNumbers: script.scenesLocked,
                ),
              );
            }
          }
          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static List<ScriptBlock> _applyAutomaticContd(List<ScriptBlock> blocks) {
    final result = <ScriptBlock>[];
    String? lastSpeakerBase;
    var hadActionSinceLastSpeech = false;

    for (final b in blocks) {
      if (b.type == BlockType.sceneHeading) {
        lastSpeakerBase = null;
        hadActionSinceLastSpeech = false;
        result.add(b);
      } else if (b.type == BlockType.action) {
        if (b.text.trim().isNotEmpty) {
          hadActionSinceLastSpeech = true;
        }
        result.add(b);
      } else if (b.type == BlockType.character) {
        final rawUpper = b.text.trim().toUpperCase();
        final baseName = rawUpper
            .replaceAll(RegExp(r"\s*\((V\.O\.|O\.S\.|O\.C\.|CONT'D)\)\s*$"), '')
            .trim();
        final alreadyTagged = rawUpper.contains('(CONT\'D)') ||
            rawUpper.contains('(V.O.)') ||
            rawUpper.contains('(O.S.)');

        if (!alreadyTagged &&
            lastSpeakerBase != null &&
            baseName == lastSpeakerBase &&
            hadActionSinceLastSpeech) {
          result.add(b.copyWith(text: '$rawUpper (CONT\'D)'));
        } else {
          result.add(b);
        }
        lastSpeakerBase = baseName;
        hadActionSinceLastSpeech = false;
      } else {
        result.add(b);
      }
    }
    return result;
  }

  static String _findPrecedingCharacter(List<ScriptBlock> blocks, int index) {
    for (var i = index - 1; i >= 0; i--) {
      if (blocks[i].type == BlockType.character) {
        return blocks[i]
            .text
            .trim()
            .toUpperCase()
            .replaceAll(RegExp(r"\s*\(CONT'D\)\s*$"), '');
      }
      if (blocks[i].type == BlockType.sceneHeading) break;
    }
    return 'CHARACTER';
  }

  static List<pw.Widget> _buildSplitDialogueWidgets(
    ScriptBlock b,
    String speaker,
    pw.TextStyle baseStyle,
    pw.TextStyle boldStyle,
  ) {
    final words = b.text.trim().split(RegExp(r'\s+'));
    final mid = words.length ~/ 2;
    final firstHalf = words.sublist(0, mid).join(' ');
    final secondHalf = words.sublist(mid).join(' ');

    return [
      _buildBlockWidget(b.copyWith(text: firstHalf), baseStyle, boldStyle),
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 2.2 * PdfPageFormat.inch, bottom: 6),
        child: pw.Text('(MORE)', style: baseStyle),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, left: 2.2 * PdfPageFormat.inch),
        child: pw.Text('$speaker (CONT\'D)', style: baseStyle),
      ),
      _buildBlockWidget(b.copyWith(text: secondHalf), baseStyle, boldStyle),
    ];
  }

  static ByteData? _loadLocalFont(String filename) {
    for (final path in [
      'assets/fonts/$filename',
      '../app/assets/fonts/$filename',
    ]) {
      final file = File(path);
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        return ByteData.sublistView(bytes);
      }
    }
    return null;
  }

  /// Wraps text strictly on word boundaries for 10-pitch 12pt Courier Prime
  /// so dart_pdf never breaks a word mid-syllable at column edges.
  static String _wrapAtWordBoundaries(String input, int maxChars) {
    final paragraphs = input.split('\n');
    final wrappedParagraphs = <String>[];

    for (final para in paragraphs) {
      final trimmed = para.trim();
      if (trimmed.isEmpty) {
        wrappedParagraphs.add('');
        continue;
      }
      final words = trimmed.split(RegExp(r'\s+'));
      final lines = <String>[];
      var current = StringBuffer();

      for (final word in words) {
        if (current.isEmpty) {
          if (word.length <= maxChars) {
            current.write(word);
          } else {
            for (var i = 0; i < word.length; i += maxChars) {
              final end = (i + maxChars < word.length) ? i + maxChars : word.length;
              lines.add(word.substring(i, end));
            }
          }
        } else if (current.length + 1 + word.length <= maxChars) {
          current.write(' $word');
        } else {
          lines.add(current.toString());
          current = StringBuffer();
          if (word.length <= maxChars) {
            current.write(word);
          } else {
            for (var i = 0; i < word.length; i += maxChars) {
              final end = (i + maxChars < word.length) ? i + maxChars : word.length;
              lines.add(word.substring(i, end));
            }
          }
        }
      }
      if (current.isNotEmpty) {
        lines.add(current.toString());
      }
      wrappedParagraphs.add(lines.join('\n'));
    }

    return wrappedParagraphs.join('\n');
  }

  static pw.Widget _buildBlockWidget(
    ScriptBlock b,
    pw.TextStyle baseStyle,
    pw.TextStyle boldStyle, {
    bool showSceneNumbers = false,
  }) {
    final text = b.text.trim();
    final revisionStar = b.isRevised ? '*' : ' ';

    final pw.EdgeInsets padding;
    final pw.TextStyle style;
    final String displayText;
    final pw.TextAlign align;

    switch (b.type) {
      case BlockType.sceneHeading:
        padding = const pw.EdgeInsets.only(top: 18, bottom: 6);
        style = boldStyle;
        displayText = _wrapAtWordBoundaries(text.toUpperCase(), 54);
        align = pw.TextAlign.left;
      case BlockType.action:
        padding = const pw.EdgeInsets.only(top: 6, bottom: 6);
        style = baseStyle;
        displayText = _wrapAtWordBoundaries(text, 54);
        align = pw.TextAlign.left;
      case BlockType.character:
        padding = const pw.EdgeInsets.only(
          top: 12,
          left: 2.2 * PdfPageFormat.inch,
        );
        style = baseStyle;
        displayText = _wrapAtWordBoundaries(text.toUpperCase(), 34);
        align = pw.TextAlign.left;
      case BlockType.parenthetical:
        padding = const pw.EdgeInsets.only(
          left: 1.6 * PdfPageFormat.inch,
          right: 1.5 * PdfPageFormat.inch,
        );
        style = baseStyle;
        final wrapped = text.startsWith('(') ? text : '($text)';
        displayText = _wrapAtWordBoundaries(wrapped, 23);
        align = pw.TextAlign.left;
      case BlockType.dialogue:
        padding = const pw.EdgeInsets.only(
          left: 1.0 * PdfPageFormat.inch,
          right: 1.5 * PdfPageFormat.inch,
          bottom: 4,
        );
        style = baseStyle;
        displayText = _wrapAtWordBoundaries(text, 31);
        align = pw.TextAlign.left;
      case BlockType.transition:
        padding = const pw.EdgeInsets.only(top: 12, bottom: 6);
        style = baseStyle;
        displayText = _wrapAtWordBoundaries(text.toUpperCase(), 30);
        align = pw.TextAlign.right;
    }

    final sceneNum = b.sceneNumber?.trim() ?? '';
    final renderSceneNum =
        showSceneNumbers && b.type == BlockType.sceneHeading && sceneNum.isNotEmpty;

    return pw.Padding(
      padding: padding,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (renderSceneNum)
            pw.SizedBox(
              width: 38,
              child: pw.Text(
                sceneNum,
                style: boldStyle,
              ),
            ),
          pw.Expanded(
            child: pw.Text(
              displayText,
              style: style,
              textAlign: align,
            ),
          ),
          if (renderSceneNum)
            pw.SizedBox(
              width: 38,
              child: pw.Text(
                sceneNum,
                style: boldStyle,
                textAlign: pw.TextAlign.right,
              ),
            ),
          pw.SizedBox(
            width: 14,
            child: pw.Text(
              revisionStar,
              style: boldStyle,
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
