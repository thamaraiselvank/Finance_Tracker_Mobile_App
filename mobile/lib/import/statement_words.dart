/// Words on a statement page, and what they can be: lines, amounts, dates
/// and column headings. Used by layout_parser.dart to rebuild the table.
/// Positions are in pixels at 200 dpi.
library;

import 'dart:math' as math;

import 'statement_parser.dart';

/// One word on a page. [confidence] is 0-100, or -1 when unknown.
class PageWord {
  const PageWord(this.text, {required this.left, required this.top, required this.width, required this.height, this.confidence = 100});

  final String text;
  final double left, top, width, height, confidence;
  double get center => left + width / 2;
  double get right => left + width;
  double get bottom => top + height;
  double get middle => top + height / 2;

  @override
  String toString() => 'PageWord($text @ $left,$top)';
}

/// Words that share a line, left to right. Word boxes are the ink of the
/// letters, so two words are on one line when they overlap vertically (a
/// dash is far shorter than a capital letter).
List<List<PageWord>> groupLines(Iterable<PageWord> words) {
  final sorted = words.where((w) => w.text.trim().isNotEmpty).toList()..sort((a, b) => a.middle.compareTo(b.middle));
  final lines = <List<PageWord>>[];
  var top = 0.0, bottom = 0.0;
  for (final w in sorted) {
    final overlap = math.min(bottom, w.bottom) - math.max(top, w.top);
    final smaller = math.max(1.0, math.min(bottom - top, w.height));
    if (lines.isEmpty || overlap < smaller * 0.5) {
      lines.add([w]);
      (top, bottom) = (w.top, w.bottom);
    } else {
      lines.last.add(w);
      // Follow the tallest word, so lines can't chain into each other.
      if (w.height > bottom - top) (top, bottom) = (w.top, w.bottom);
    }
  }
  for (final l in lines) {
    l.sort((a, b) => a.left.compareTo(b.left));
  }
  return lines;
}

String lineText(List<PageWord> l) => l.map((w) => w.text).join(' ');

double lineMiddle(List<PageWord> l) => (l.map((w) => w.top).reduce(math.min) + l.map((w) => w.bottom).reduce(math.max)) / 2;

/// Cleans one page's words: text printed twice (fake bold) is kept once,
/// and numbers cut in two ("1,490" ".00") are joined.
List<PageWord> tidyWords(List<PageWord> words) {
  final out = <PageWord>[];
  for (final line in groupLines(words)) {
    var first = true;
    for (final w in line) {
      if (!first) {
        final p = out.last;
        final h = math.max(p.height, w.height);
        if (p.text == w.text && (p.left - w.left).abs() < h * 0.25) continue;
        final gap = w.left - p.right;
        final joined = p.text + w.text;
        final cut = RegExp(r'[.,]$').hasMatch(p.text) || RegExp(r'^[.,]').hasMatch(w.text);
        if (gap < h * (cut ? 0.6 : 0.25) &&
            RegExp(r'^\d[\d,]*[.,]?$').hasMatch(p.text) &&
            RegExp(r'^[.,]?\d[\d,.]*$').hasMatch(w.text) &&
            RegExp(r'^\d[\d,]*\.\d{2}$').hasMatch(joined)) {
          final top = math.min(p.top, w.top);
          out.last = PageWord(joined,
              left: p.left, top: top, width: w.right - p.left, height: math.max(p.bottom, w.bottom) - top, confidence: math.min(p.confidence, w.confidence));
          continue;
        }
      }
      first = false;
      out.add(w);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Money
// ---------------------------------------------------------------------------

class MoneyToken {
  MoneyToken(this.left, this.right, this.middle, this.value, this.strict, this.marker, this.words);
  final double left, right, middle, value;

  /// Surely money ("1,490.00", "₹500"), not just a number.
  final bool strict;

  /// 'CR' / 'DR' written next to it.
  final String? marker;
  final List<PageWord> words;
}

final _moneyWord = RegExp(
  r'^\(?([-+−–]?)(₹|rs\.?|inr)?([-+−–]?)(\d[\d,]*(?:\.\d{1,2})?|\.\d{2})\)?(-?)\(?(cr|dr|c|d)?\.?\)?$',
  caseSensitive: false,
);
final _markerWord = RegExp(r'^[(\[]?(cr|dr)\.?[)\]]?$', caseSensitive: false);
final _currencyWord = RegExp(r'^[-+−–]?(₹|rs\.?|inr)?[-+−–]?$', caseSensitive: false);

MoneyToken? _moneyOf(String text, List<PageWord> words, bool ocr) {
  var t = text;
  // OCR can read the decimal point as a comma: "1,490,00".
  if (ocr && RegExp(r'^\d{1,3}(?:[.,]\d{2,3})*[.,]\d{2}$').hasMatch(t)) {
    t = '${t.substring(0, t.length - 3).replaceAll('.', ',')}.${t.substring(t.length - 2)}';
  }
  final m = _moneyWord.firstMatch(t);
  if (m == null) return null;
  final digits = m[4]!;
  final whole = digits.split('.').first.replaceAll(',', '');
  final commas = RegExp(r'^\d{1,3}(,\d{2,3})+(\.\d+)?$').hasMatch(digits);
  if (whole.length > 11 || (digits.contains(',') && !commas)) return null;
  final strict = RegExp(r'\.\d{2}$').hasMatch(digits) || m[2] != null;
  if (!strict && !commas && whole.length > 7) return null;
  var value = double.tryParse(digits.replaceAll(',', ''));
  if (value == null) return null;
  const minus = {'-', '−', '–'};
  if (minus.contains(m[1]) || minus.contains(m[3]) || m[5] == '-' || RegExp(r'^\([^()]*\)$').hasMatch(t)) value = -value;
  final marker = switch (m[6]?.toLowerCase()) { 'cr' || 'c' => 'CR', 'dr' || 'd' => 'DR', _ => null };
  return MoneyToken(words.first.left, words.last.right, words.last.middle, value, strict, marker, words);
}

/// The amounts on a line, with a currency sign or "Cr" / "Dr" beside them.
List<MoneyToken> moneyOnLine(List<PageWord> line, double h, {bool ocr = false}) {
  final out = <MoneyToken>[];
  for (var i = 0; i < line.length; i++) {
    MoneyToken? m;
    var last = i;
    if (i + 1 < line.length && _currencyWord.hasMatch(line[i].text) && line[i + 1].left - line[i].right < h * 1.5) {
      // "₹ 500", "- ₹1,200", "Rs. 450.00"
      var end = i + 1;
      if (end + 1 < line.length && _currencyWord.hasMatch(line[end].text)) end++;
      final words = line.sublist(i, end + 1);
      m = _moneyOf(words.map((x) => x.text).join(), words, ocr);
      if (m != null) last = end;
    }
    m ??= _moneyOf(line[i].text, [line[i]], ocr);
    if (m == null) continue;
    if (m.marker == null && last + 1 < line.length) {
      final next = line[last + 1];
      final mark = _markerWord.firstMatch(next.text);
      if (mark != null && next.left - m.right < h * 2) {
        m = MoneyToken(m.left, m.right, m.middle, m.value, m.strict, mark[1]!.toUpperCase(), [...m.words, next]);
        last++;
      }
    }
    out.add(m);
    i = last;
  }
  return out;
}

// ---------------------------------------------------------------------------
// Dates
// ---------------------------------------------------------------------------

class DateToken {
  DateToken(this.left, this.right, this.middle, this.date, this.words);
  final double left, right, middle;
  final DateTime date;
  final List<PageWord> words;
}

/// The date a piece of text is, e.g. "17/02/24", "15 Nov 2026",
/// "Nov 15, 2026", "01NOV26".
DateTime? statementDate(String text) {
  var t = text.trim().replaceAll(RegExp(r"['’]"), ' ').replaceAll(RegExp(r'[,.]+$'), '');
  final glued = RegExp(r'^(\d{1,2})([A-Za-z]{3})[- ]?(\d{4}|\d{2})$').firstMatch(t);
  if (glued != null) t = '${glued[1]}-${glued[2]}-${glued[3]}';
  t = t.replaceAll(RegExp(r'\s*([-/])\s*'), '-').replaceAll(RegExp(r'\s+'), ' ');
  final d = parseImportDate(t);
  return d == null || d.year < 1990 || d.year > 2099 ? null : d;
}

final _partialDate = RegExp(r'^\d{1,2}[-/ ]?([A-Za-z]{3,9}|\d{1,2}[-/])[-/, ]*$|^[A-Za-z]{3,9} \d{1,2},?$');
final _yearWord = RegExp(r'^[-/]?(20)?\d{2}$');

/// The dates on a line. [all] is the page, for "01 Nov" with "2026" under it.
List<DateToken> datesOnLine(List<PageWord> line, double h, List<PageWord> all) {
  final out = <DateToken>[];
  for (var i = 0; i < line.length; i++) {
    for (var n = 1; n <= 5 && i + n <= line.length; n++) {
      if (n > 1 && line[i + n - 1].left - line[i + n - 2].right > h * 1.5) break;
      final words = line.sublist(i, i + n);
      final text = lineText(words);
      if (text.length > 24) break;
      var date = statementDate(text);
      var used = words;
      if (date == null && _partialDate.hasMatch(text) && (i + n >= line.length || line[i + n].left - words.last.right > h * 0.6)) {
        final l = words.first.left, r = words.last.right, b = words.first.bottom;
        final below = all.where((w) => w.top > b - h * 0.3 && w.top - b < h * 1.6 && w.left < r && w.right > l && _yearWord.hasMatch(w.text)).toList();
        if (below.length == 1) {
          date = statementDate('$text ${below.single.text.replaceAll(RegExp(r'^[-/]'), '')}') ?? statementDate('$text${below.single.text}');
          used = [...words, below.single];
        }
      }
      if (date != null) {
        out.add(DateToken(words.first.left, words.last.right, words.first.middle, date, used));
        i += n - 1;
        break;
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Headings
// ---------------------------------------------------------------------------

class HeaderCell {
  HeaderCell(this.left, this.right, this.text);
  double left, right;
  String text;
  String? get role => headingRole(text);
  double get center => (left + right) / 2;
}

/// What a heading says its column holds, e.g. "Withdrawal Amt." -> debit.
String? headingRole(String text) {
  final w = normalizeHeader(text).split(' ').where((x) => x.isNotEmpty).toList();
  if (w.isEmpty) return null;
  bool any(Set<String> s) => w.any(s.contains);
  bool starts(List<String> p) => w.any((x) => p.any(x.startsWith));
  if (starts(['balance', 'closingbal']) || any({'bal', 'runningbalance', 'availablebalance'})) return 'balance';
  if (any({'date', 'dt', 'txndate', 'trandate', 'trxndate', 'transactiondate', 'postdate', 'postingdate', 'valuedate', 'valuedt'})) {
    return starts(['value']) && !any({'txn', 'transaction', 'tran'}) ? 'value_date' : 'date';
  }
  final debit = starts(['debit', 'withdraw']) || any({'dr', 'paidout', 'spent'}) || (any({'out'}) && any({'money', 'paid'}));
  final credit = starts(['credit', 'deposit']) || any({'cr', 'paidin'}) || (any({'in'}) && any({'money', 'paid'}));
  if (debit && credit) return any({'amount', 'amt', 'withdrawals', 'deposits', 'withdrawal', 'deposit'}) ? 'amount' : 'drcr';
  if (debit) return 'debit';
  if (credit) return 'credit';
  if (any({'amount', 'amt', 'amountinr', 'amountrs', 'transactionamount', 'txnamount'})) return 'amount';
  if (starts(['particular', 'narration', 'description', 'detail', 'remark', 'merchant', 'payee', 'activity']) ||
      starts(['transactiondet', 'transactionrem', 'transactionpart', 'transactiondes', 'transactionnar'])) {
    return 'description';
  }
  if (starts(['ref', 'cheque', 'chq', 'utr', 'instrument'])) return 'reference';
  if (any({'type'})) return 'drcr';
  if (any({'id', 'no', 'number', 'mode', 'branch', 'code', 'sl', 'sr', 'time', 'location'})) return 'other';
  if (w.length <= 2 && any({'transaction', 'transactions', 'txn'})) return 'description';
  return null;
}

/// The kind of heading a word is on its own, so that "Debit Credit" printed
/// close together stay two headings.
String? _strongKind(String word) {
  final n = normalizeHeader(word);
  if (n.startsWith('transaction') || n == 'txn') return null;
  final r = headingRole(word);
  if (r == 'value_date') return 'date';
  return const {'date', 'debit', 'credit', 'balance', 'reference', 'description', 'amount'}.contains(r) ? r : null;
}

bool _conflicts(String? a, String? b) {
  if (a == null || b == null || a == b) return false;
  const named = {'debit', 'credit', 'balance'}; // "Withdrawal Amt.", "Balance Amount"
  return !((b == 'amount' && named.contains(a)) || (a == 'amount' && named.contains(b)));
}

List<HeaderCell> _headerCells(List<List<PageWord>> lines) {
  final cells = <HeaderCell>[];
  for (final line in lines) {
    final chunks = <HeaderCell>[];
    String? kind;
    PageWord? previous;
    for (final w in line) {
      final k = _strongKind(w.text);
      final slash = w.text.startsWith('/') || (previous?.text.endsWith('/') ?? false);
      if (previous != null && w.left - previous.right < math.max(w.height, previous.height) * 0.9 && (slash || !_conflicts(kind, k))) {
        chunks.last.right = math.max(chunks.last.right, w.right);
        chunks.last.text += ' ${w.text}';
        kind ??= k;
      } else {
        chunks.add(HeaderCell(w.left, w.right, w.text));
        kind = k;
      }
      previous = w;
    }
    for (final c in chunks) {
      // Second line of a heading: "Withdrawal" over "Amt."
      HeaderCell? above;
      for (final cell in cells) {
        final overlap = math.min(cell.right, c.right) - math.max(cell.left, c.left);
        if (overlap > 0.3 * math.min(cell.right - cell.left, c.right - c.left) && !_conflicts(_strongKind(cell.text), _strongKind(c.text))) above = cell;
      }
      if (above == null) {
        cells.add(c);
      } else {
        above.text += ' ${c.text}';
        above.left = math.min(above.left, c.left);
        above.right = math.max(above.right, c.right);
      }
    }
  }
  return cells;
}

int _roleCount(List<HeaderCell> cells) => {for (final c in cells) ?c.role}.length;

bool _isHeader(List<HeaderCell> cells) {
  final r = {for (final c in cells) ?c.role};
  return (r.contains('date') || r.contains('value_date')) &&
      (r.contains('debit') || r.contains('credit') || r.contains('amount')) &&
      (r.contains('description') || r.contains('balance'));
}

// ---------------------------------------------------------------------------
// A page
// ---------------------------------------------------------------------------

/// One page with its amounts, dates and heading found.
class StatementPage {
  StatementPage(List<PageWord> rawWords, this.ocr) : words = tidyWords(rawWords) {
    final heights = [for (final w in words) if (RegExp(r'[A-Za-z0-9]{2}').hasMatch(w.text)) w.height]..sort();
    h = heights.isEmpty ? 14.0 : math.max(6.0, heights[heights.length ~/ 2]);
    lines = groupLines(words);
    money = [for (final l in lines) moneyOnLine(l, h, ocr: ocr)];
    dates = [for (final l in lines) datesOnLine(l, h, words)];
    _findHeader();
  }

  final List<PageWord> words;
  final bool ocr;

  /// The usual letter height.
  late final double h;
  late final List<List<PageWord>> lines;
  late final List<List<MoneyToken>> money;
  late final List<List<DateToken>> dates;
  List<HeaderCell> header = const [];

  /// Bottom of the heading, or -1 when this page has none.
  double headerBottom = -1;

  void _findHeader() {
    for (var i = 0; i < lines.length; i++) {
      (int, List<HeaderCell>)? best;
      for (var size = 1; size <= 4 && i + size <= lines.length; size++) {
        final last = i + size - 1;
        if (dates[last].isNotEmpty || money[last].any((m) => m.strict)) break;
        if (size > 1 && lineMiddle(lines[last]) - lineMiddle(lines[last - 1]) > h * 3.2) break;
        final cells = _headerCells(lines.sublist(i, i + size));
        if (_isHeader(cells) && (best == null || _roleCount(cells) > _roleCount(best.$2))) best = (last, cells);
      }
      if (best == null) continue;
      // Leave out lines above the heading that add nothing to it.
      var cells = best.$2;
      for (var start = i + 1; start <= best.$1; start++) {
        final fewer = _headerCells(lines.sublist(start, best.$1 + 1));
        if (!_isHeader(fewer) || _roleCount(fewer) < _roleCount(cells)) break;
        cells = fewer;
      }
      header = cells;
      headerBottom = lines[best.$1].map((w) => w.bottom).reduce(math.max);
      return;
    }
  }
}
