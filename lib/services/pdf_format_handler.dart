import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/toc_entry.dart';
import 'book_format_handler.dart';
import 'toc_parser.dart';

class PdfFormatHandler implements BookFormatHandler {
  @override
  List<String> get supportedExtensions => ['pdf'];

  @override
  Future<TocExtractionResult> extractTableOfContents(String filePath) async {
    final document = await PdfDocument.openFile(filePath);

    try {
      final totalPages = document.pages.length;

      // ── Path 1: built-in PDF outline (bookmarks) ──────────────────────────
      // pdfrx exposes the PDF's bookmark tree directly — no OCR needed.
      // This works for most well-structured PDFs (O'Reilly, Springer, etc.).
      final outline = await document.loadOutline();
      if (outline.isNotEmpty) {
        return TocExtractionResult(
          entries: _outlineToEntries(outline, 0),
          totalPages: totalPages,
        );
      }

      // ── Path 2: OCR + regex fallback ──────────────────────────────────────
      // For PDFs with no embedded outline (scanned books, older PDFs, etc.),
      // we render the first few pages as images and run ML Kit OCR on them.
      final textBuffer = StringBuffer();
      final pagesToScan = totalPages < 8 ? totalPages : 8;

      for (int i = 0; i < pagesToScan; i++) {
        // pdfrx pages are 0-indexed
        final page = document.pages[i];

        // Render at 2x resolution for better OCR accuracy.
        // pdfrx renders to raw RGBA pixels (no JPEG encoding step needed).
        final pdfImage = await page.render(
          fullWidth: page.width * 2,
          fullHeight: page.height * 2,
        );

        if (pdfImage == null) continue;

        // ML Kit can read raw RGBA bytes directly — no temp file needed.
        // This is faster and cleaner than the pdfx approach.
        final inputImage = InputImage.fromBytes(
          bytes: pdfImage.pixels,
          metadata: InputImageMetadata(
            size: Size(pdfImage.width.toDouble(), pdfImage.height.toDouble()),
            rotation: InputImageRotation.rotation0deg,
            format: InputImageFormat.bgra8888, // PDFium (Android) renders in BGRA order
            bytesPerRow: pdfImage.width * 4, // 4 bytes per pixel (B, G, R, A)
          ),
        );

        final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        try {
          final result = await recognizer.processImage(inputImage);
          textBuffer.writeln(result.text);
        } finally {
          await recognizer.close();
        }
      }

      return TocExtractionResult(
        entries: TocParser().parse(textBuffer.toString()),
        totalPages: totalPages,
      );
    } finally {
      // Always release native (PDFium) memory
      document.dispose();
    }
  }

  // Converts pdfrx's nested outline tree into a flat list with depth values.
  List<TocEntry> _outlineToEntries(List<PdfOutlineNode> nodes, int depth) {
    final entries = <TocEntry>[];
    for (final node in nodes) {
      entries.add(TocEntry(
        number: '',
        title: node.title,
        // dest.pageNumber is 1-indexed in pdfrx
        pageNumber: node.dest?.pageNumber,
        depth: depth,
      ));
      if (node.children.isNotEmpty) {
        entries.addAll(_outlineToEntries(node.children, depth + 1));
      }
    }
    return entries;
  }

  @override
  Widget buildReader(String filePath, {int initialPage = 0}) {
    // PdfViewer.file handles pinch-to-zoom on mobile out of the box
    return PdfViewer.file(filePath);
  }
}
