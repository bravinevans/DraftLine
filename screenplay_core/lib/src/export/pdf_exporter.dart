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
  }) async {
    final doc = pw.Document(
      title: script.titlePage.title,
      author: script.titlePage.author,
      creator: 'DraftLine Screenwriting Studio',
    );

    final courier = pw.Font.courier();
    final courierBold = pw.Font.courierBold();

    final baseStyle = pw.TextStyle(
      font: courier,
      fontSize: 12,
      lineSpacing: 2,
      color: PdfColors.black,
    );

    final boldStyle = baseStyle.copyWith(font: courierBold);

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
          if (context.pageNumber == 1) return pw.SizedBox.shrink();
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Text('${context.pageNumber}.', style: baseStyle),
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
          for (final b in script.blocks) {
            final text = b.text.trim();
            if (text.isEmpty) continue;

            widgets.add(_buildBlockWidget(b, baseStyle, boldStyle));
          }
          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildBlockWidget(
    ScriptBlock b,
    pw.TextStyle baseStyle,
    pw.TextStyle boldStyle,
  ) {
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
        displayText = text.toUpperCase();
        align = pw.TextAlign.left;
      case BlockType.action:
        padding = const pw.EdgeInsets.only(top: 6, bottom: 6);
        style = baseStyle;
        displayText = text;
        align = pw.TextAlign.left;
      case BlockType.character:
        padding = const pw.EdgeInsets.only(
          top: 12,
          left: 2.2 * PdfPageFormat.inch,
        );
        style = boldStyle;
        displayText = text.toUpperCase();
        align = pw.TextAlign.left;
      case BlockType.parenthetical:
        padding = const pw.EdgeInsets.only(
          left: 1.6 * PdfPageFormat.inch,
          right: 1.5 * PdfPageFormat.inch,
        );
        style = baseStyle;
        displayText = text.startsWith('(') ? text : '($text)';
        align = pw.TextAlign.left;
      case BlockType.dialogue:
        padding = const pw.EdgeInsets.only(
          left: 1.0 * PdfPageFormat.inch,
          right: 1.5 * PdfPageFormat.inch,
          bottom: 4,
        );
        style = baseStyle;
        displayText = text;
        align = pw.TextAlign.left;
      case BlockType.transition:
        padding = const pw.EdgeInsets.only(top: 12, bottom: 6);
        style = boldStyle;
        displayText = text.toUpperCase();
        align = pw.TextAlign.right;
    }

    return pw.Padding(
      padding: padding,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Text(
              displayText,
              style: style,
              textAlign: align,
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
