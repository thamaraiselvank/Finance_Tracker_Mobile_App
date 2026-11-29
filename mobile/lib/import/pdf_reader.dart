/// Reads the words of a PDF statement on the phone.
///
/// Typed PDFs (almost all bank e-statements): text and positions come from
/// PDFium (pdfrx). Scanned pages with no text are drawn at 200 dpi and read
/// with Google ML Kit's offline text recognition. Nothing leaves the phone;
/// the password is used only to open the file and is not stored.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'layout_parser.dart';
import 'table_reader.dart';

typedef PdfPageWords = ({List<PageWord> words, bool ocr});

/// The words of each page, plus the text of the first pages (to tell which
/// bank the statement is from).
class PdfWords {
  const PdfWords(this.pages, this.firstPagesText);
  final List<PdfPageWords> pages;
  final String firstPagesText;
}

/// Turns PDF bytes into positioned words. A fake is used in tests.
abstract class StatementPdfReader {
  Future<PdfWords> read(Uint8List bytes, {String? password});
}

const maxPdfPages = 200;
const maxOcrPages = 20;

/// Positions are converted from PDF points (1/72 inch) to pixels at 200 dpi.
const _scale = 200 / 72;

class PdfiumStatementReader implements StatementPdfReader {
  const PdfiumStatementReader();

  @override
  Future<PdfWords> read(Uint8List bytes, {String? password}) async {
    await pdfrxFlutterInitialize();
    final PdfDocument doc;
    try {
      doc = await PdfDocument.openData(bytes, passwordProvider: createSimplePasswordProvider(password));
    } on PdfPasswordException {
      throw UnreadableFileException(password == null || password.isEmpty
          ? 'This PDF is locked. Enter its password and try again (banks often use part of your name, date of birth or customer ID).'
          : 'That password did not open the PDF. Check it and try again.');
    } catch (_) {
      throw const UnreadableFileException('Could not read this PDF. It may be damaged; try downloading the statement again.');
    }
    try {
      if (doc.pages.length > maxPdfPages) {
        throw const UnreadableFileException('This PDF has more than $maxPdfPages pages. Please split it into smaller statements.');
      }
      final pages = <PdfPageWords>[];
      final firstText = StringBuffer();
      var ocrPages = 0;
      TextRecognizer? recognizer;
      try {
        for (final (i, page) in doc.pages.indexed) {
          final raw = await page.loadText();
          final words = raw == null ? <PageWord>[] : wordsFromChars(raw.fullText, uprightRects(raw.charRects, page.rotation, page.width, page.height), page.height);
          final hasText = words.fold<int>(0, (n, w) => n + w.text.length) >= 40;
          if (looksReadable(words) || (hasText && ocrPages >= maxOcrPages)) {
            pages.add((words: words, ocr: false));
            if (i < 2) firstText.writeln(raw!.fullText);
            continue;
          }
          if (ocrPages >= maxOcrPages) {
            throw const UnreadableFileException(
                'This statement needs text recognition on more than $maxOcrPages scanned pages. Please split it into smaller files.');
          }
          ocrPages++;
          recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
          final ocrWords = await _ocrPage(page, recognizer);
          if (hasText && !looksReadable(ocrWords)) {
            // Terms and conditions, a cover page: nothing more in the picture.
            pages.add((words: words, ocr: false));
            if (i < 2) firstText.writeln(raw!.fullText);
            continue;
          }
          pages.add((words: ocrWords, ocr: true));
          if (i < 2) firstText.writeln(ocrWords.map((w) => w.text).join(' '));
        }
      } finally {
        await recognizer?.close();
      }
      return PdfWords(pages, firstText.toString());
    } finally {
      await doc.dispose();
    }
  }

  Future<List<PageWord>> _ocrPage(PdfPage page, TextRecognizer recognizer) async {
    final width = (page.width * _scale).round(), height = (page.height * _scale).round();
    final image = await page.render(fullWidth: width.toDouble(), fullHeight: height.toDouble(), width: width, height: height, backgroundColor: 0xFFFFFFFF);
    if (image == null) return [];
    final Uint8List png;
    try {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(image.pixels, image.width, image.height, ui.PixelFormat.bgra8888, completer.complete);
      final decoded = await completer.future;
      png = (await decoded.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      decoded.dispose();
    } finally {
      image.dispose();
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/finverse_statement_page_${DateTime.now().microsecondsSinceEpoch}.png');
    await file.writeAsBytes(png, flush: true);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(file.path));
      return [
        for (final block in result.blocks)
          for (final line in block.lines)
            for (final e in line.elements)
              PageWord(
                e.text,
                left: e.boundingBox.left,
                top: e.boundingBox.top,
                width: e.boundingBox.width,
                height: e.boundingBox.height,
                confidence: e.confidence == null ? -1 : e.confidence! * 100,
              ),
      ];
    } finally {
      if (await file.exists()) await file.delete();
    }
  }
}

/// Splits a page's characters into words: at spaces and line breaks, and
/// where two characters are visibly apart (table cells often have no space
/// character between them). [rects] are in PDF points, origin bottom-left.
///
/// The rectangles are the ink of each letter, not its line: a "." is tiny and
/// low, a "-" floats in the middle and a "1" is thin. So letters are compared
/// with the page's usual letter height, not with each other.
List<PageWord> wordsFromChars(String text, List<PdfRect> rects, double pageHeight) {
  // Letters outside the basic plane take two UTF-16 units but one rectangle.
  final runes = text.runes.toList();
  final chars = runes.length == rects.length ? [for (final r in runes) String.fromCharCode(r)] : text.split('');
  final n = chars.length < rects.length ? chars.length : rects.length;

  final letter = RegExp(r'[A-Za-z0-9]');
  final heights = [for (var i = 0; i < n; i++) if (rects[i].isNotEmpty && letter.hasMatch(chars[i])) rects[i].top - rects[i].bottom]..sort();
  final typical = heights.isEmpty ? 6.0 : heights[heights.length ~/ 2];

  final words = <PageWord>[];
  final buffer = StringBuffer();
  double left = 0, top = 0, right = 0, bottom = 0;

  void flush() {
    if (buffer.isEmpty) return;
    words.add(PageWord(buffer.toString(),
        left: left * _scale, top: (pageHeight - top) * _scale, width: (right - left) * _scale, height: (top - bottom) * _scale));
    buffer.clear();
  }

  for (var i = 0; i < n; i++) {
    // PDFium marks a dash at the end of a line with this character.
    final ch = chars[i] == '\u0002' ? '-' : chars[i];
    if (ch.trim().isEmpty || ch == '\u0000' || ch == '￾') {
      flush();
      continue;
    }
    final r = rects[i];
    if (r.isEmpty) {
      if (buffer.isNotEmpty) buffer.write(ch);
      continue;
    }
    if (buffer.isNotEmpty) {
      // Letters of a word are about this big; headings can be bigger.
      final h = (top - bottom) > typical * 0.8 ? top - bottom : typical * 0.8;
      final slack = h * 0.25;
      final sameLine = r.bottom <= top + slack && r.top >= bottom - slack;
      if (!sameLine || r.left - right > h * 0.6 || r.left < left - slack) flush();
    }
    if (buffer.isEmpty) {
      (left, top, right, bottom) = (r.left, r.top, r.right, r.bottom);
    } else {
      if (r.left < left) left = r.left;
      if (r.right > right) right = r.right;
      if (r.top > top) top = r.top;
      if (r.bottom < bottom) bottom = r.bottom;
    }
    buffer.write(ch);
  }
  flush();
  return words;
}

/// Turns the letter rectangles of a sideways page the way the page is shown.
/// [width] and [height] are the page's size as shown.
List<PdfRect> uprightRects(List<PdfRect> rects, PdfPageRotation rotation, double width, double height) => switch (rotation) {
      PdfPageRotation.none => rects,
      PdfPageRotation.clockwise90 => [for (final r in rects) PdfRect(r.bottom, height - r.left, r.top, height - r.right)],
      PdfPageRotation.clockwise180 => [for (final r in rects) PdfRect(width - r.right, height - r.bottom, width - r.left, height - r.top)],
      PdfPageRotation.clockwise270 => [for (final r in rects) PdfRect(width - r.top, r.right, width - r.bottom, r.left)],
    };

/// Whether typed text can be a statement page. False when the letters come
/// out as symbols (the PDF hides its alphabet) or there are no dates or
/// amounts: then the page is worth reading as a picture.
bool looksReadable(List<PageWord> words) {
  final text = words.map((w) => w.text).join(' ');
  if (text.length < 40) return false;
  final odd = text.runes.where((c) => c < 0x20 || (c >= 0xE000 && c <= 0xF8FF) || c == 0xFFFD).length;
  if (odd * 5 > text.length) return false;
  return RegExp(r'\d[.,]\d{2}\b').hasMatch(text) && RegExp(r'\d[-/ .]\w{2,3}[-/ .]\d|[A-Za-z]{3} \d{1,2},? \d{4}').hasMatch(text);
}
