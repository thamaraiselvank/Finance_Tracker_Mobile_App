/// Rebuilds a statement's table from words and their positions: the text of
/// a typed PDF (from PDFium) or the words OCR found on a scanned page.
///
/// The backend guessed column borders from the headings. That breaks when
/// headings and values are aligned differently, when later pages have no
/// heading, and when text sits above the date. Here the table is found from
/// the values instead, for the whole file at once:
///  1. dates that line up give the date column, and each is a row;
///  2. amounts that line up give the money columns;
///  3. headings (if any) and the running balance say which money column is
///     debit, credit, amount or balance;
///  4. the remaining text columns are sorted into description, reference
///     and value date, and description lines are shared out between rows the
///     way this bank places them (below, around or above the date).
/// The running balance then checks every amount and direction.
library;

import 'dart:math' as math;

import 'statement_parser.dart';
import 'statement_words.dart';

export 'statement_words.dart' show PageWord, groupLines;

/// What was read from a statement.
class StatementLayout {
  const StatementLayout(this.records, {this.balanceBreaks = 0, this.balanceChecked = 0});
  final List<Map<String, dynamic>> records;

  /// Rows where the running balance does not add up (a payment may be
  /// missing or misread), out of [balanceChecked].
  final int balanceBreaks, balanceChecked;
}

// ---------------------------------------------------------------------------
// Columns
// ---------------------------------------------------------------------------

class _Span {
  _Span(this.left, this.right);
  double left, right;
  int count = 1;
  double get center => (left + right) / 2;
  bool touches(double l, double r) => l < right && r > left;
  bool holds(double x) => x >= left && x <= right;
}

/// Groups of spans that overlap sideways, left to right.
List<_Span> _columnsOf(Iterable<(double, double)> spans) {
  final sorted = spans.toList()..sort((a, b) => a.$1.compareTo(b.$1));
  final out = <_Span>[];
  for (final (l, r) in sorted) {
    if (out.isNotEmpty && l < out.last.right) {
      out.last.right = math.max(out.last.right, r);
      out.last.count++;
    } else {
      out.add(_Span(l, r));
    }
  }
  return out;
}

/// Best left-to-right pairing of money columns with money headings.
List<String?> _pairWithHeadings(List<_Span> columns, List<HeaderCell> headings) {
  final memo = <(int, int), (double, List<String?>)>{};
  (double, List<String?>) best(int i, int j) {
    if (i == columns.length) return (0, const []);
    return memo.putIfAbsent((i, j), () {
      final skip = best(i + 1, j);
      var result = (skip.$1 + 1e5, [null, ...skip.$2]);
      for (var k = j; k < headings.length; k++) {
        final c = columns[i], h = headings[k];
        final gap = math.max(0.0, math.max(c.left - h.right, h.left - c.right));
        final rest = best(i + 1, k + 1);
        final cost = gap + 0.2 * (c.center - h.center).abs() + rest.$1;
        if (cost < result.$1) result = (cost, [h.role, ...rest.$2]);
      }
      return result;
    });
  }

  return best(0, 0).$2;
}

// ---------------------------------------------------------------------------
// Rows
// ---------------------------------------------------------------------------

class _Row {
  _Row(this.page, this.y, this.date) : dated = date != null;
  final int page;
  final double y;
  final bool dated;
  DateTime? date;
  final values = <int, MoneyToken>{};
  final used = <PageWord>{};
  String? marker;

  /// A line that only states a balance (opening balance, brought forward).
  bool balanceOnly = false;

  final lines = <List<PageWord>>[];

  double of(int? column) => column == null ? 0 : (values[column]?.value ?? 0);
}

/// Which money column is what.
class _Roles {
  const _Roles({this.debit, this.credit, this.amount, this.balance});
  final int? debit, credit, amount, balance;
  int? indexOf(String role) => switch (role) { 'debit' => debit, 'credit' => credit, 'amount' => amount, 'balance' => balance, _ => null };
  Set<int> get used => {?debit, ?credit, ?amount, ?balance};

  double? balanceOf(_Row r) {
    final m = balance == null ? null : r.values[balance];
    if (m == null) return null;
    return m.marker == 'DR' ? -m.value.abs() : m.value;
  }

  String? amountMarker(_Row r) => (amount == null ? null : r.values[amount]?.marker) ?? r.marker;

  /// The amount and, when the column, a sign or "Cr" / "Dr" says it, the
  /// direction.
  (double, String?) amountOf(_Row r) {
    final d = r.of(debit).abs(), c = r.of(credit).abs();
    if (d > 0 && c == 0) return (d, 'EXPENSE');
    if (c > 0 && d == 0) return (c, 'INCOME');
    if (d > 0 && c > 0) return (0, null);
    final v = r.of(amount);
    if (v == 0) return (0, null);
    return (v.abs(), switch (amountMarker(r)) { 'CR' => 'INCOME', 'DR' => 'EXPENSE', _ => v < 0 ? 'EXPENSE' : null });
  }
}

bool _same(double a, double b) => (a - b).abs() <= 0.02;

/// How the balance changed at each row.
List<double?> _deltas(List<_Row> rows, _Roles roles, bool newestFirst) {
  final out = List<double?>.filled(rows.length, null);
  double? previous;
  for (var n = 0; n < rows.length; n++) {
    final i = newestFirst ? rows.length - 1 - n : n;
    final b = roles.balanceOf(rows[i]);
    if (b == null) continue;
    if (previous != null && !rows[i].balanceOnly) out[i] = ((b - previous) * 100).roundToDouble() / 100;
    previous = b;
  }
  return out;
}

int _matches(List<_Row> rows, _Roles roles, bool newestFirst) {
  final deltas = _deltas(rows, roles, newestFirst);
  var n = 0;
  for (final (i, r) in rows.indexed) {
    final d = deltas[i], a = roles.amountOf(r).$1;
    if (d != null && a > 0 && _same(d.abs(), a)) n++;
  }
  return n;
}

/// How well [roles] explain the rows; [prior] is what the headings suggest.
double _score(List<_Row> rows, _Roles roles, List<String?> prior, List<_Span> columns, double priorWeight) {
  final real = rows.where((r) => !r.balanceOnly).toList();
  if (real.isEmpty) return 0;
  var base = 0.0;
  for (final r in real) {
    final (a, type) = roles.amountOf(r);
    base += a > 0 ? (type == null ? 0.05 : 0.1) : -0.3;
    if (r.of(roles.debit) != 0 && r.of(roles.credit) != 0) base -= 0.5;
  }
  var chain = 0.0;
  if (roles.balance != null) {
    for (final reverse in [false, true]) {
      var s = 0.0;
      final deltas = _deltas(rows, roles, reverse);
      for (final (i, r) in rows.indexed) {
        final d = deltas[i];
        if (d == null) continue;
        final (a, type) = roles.amountOf(r);
        if (a <= 0 || !_same(d.abs(), a)) continue;
        s += type == null ? 0.9 : (type == (d > 0 ? 'INCOME' : 'EXPENSE') ? 1.0 : 0.25);
      }
      chain = math.max(chain, s);
    }
  }
  var agree = 0.0;
  for (var c = 0; c < columns.length; c++) {
    final role = prior[c];
    if (role != null && roles.indexOf(role) == c) agree += priorWeight;
    if (!roles.used.contains(c)) agree -= 0.1 * math.min(1.0, columns[c].count / real.length);
  }
  return (base + chain) / real.length + agree;
}

Iterable<_Roles> _allRoles(int n) sync* {
  final options = [null, for (var i = 0; i < n; i++) i];
  for (final balance in options) {
    for (final debit in options) {
      if (debit != null && debit == balance) continue;
      for (final credit in options) {
        if (debit == null && credit == null) continue;
        if (credit != null && (credit == balance || credit == debit)) continue;
        yield _Roles(debit: debit, credit: credit, balance: balance);
      }
    }
    for (final amount in options) {
      if (amount != null && amount != balance) yield _Roles(amount: amount, balance: balance);
    }
  }
}

final _openingLine = RegExp(r'\b(opening\s+bal(ance)?|brought\s+forward|balance\s+b\s*/?\s*f)\b|^\W*b\s*/\s*f\b', caseSensitive: false);
final _totalLine = RegExp(
  r'^\W*(opening\s+bal|closing\s+bal|brought\s+forward|carried\s+forward|balance\s+(b|c)\s*/?\s*f|b\s*/\s*f\b|c\s*/\s*f\b|(grand\s+|page\s+|sub\s*-?\s*)?totals?\b)|'
  r'\b(dr|debit|cr|credit)\s*count\b|statement\s+summary|account\s+summary',
  caseSensitive: false,
);
final _pageNoise = RegExp(
  r'\bpage\s*(no)?\s*[.:]*\s*\d+(\s*of\s*\d+)?\b|computer[- ]generated|system[- ]generated|does not require (a )?signature|end of statement|'
  r'statement summary|statement of account|^\W*(closing|opening) balance\b|closing balance includes|contents of this statement|registered office|'
  r'^\W*\*{2,}\W*\w*\W*$|^\W*\*\s*[a-z]|^\W*(grand )?total\b',
  caseSensitive: false,
);
final _referenceWord = RegExp(r'^[A-Z]{0,8}\d{5,}[A-Z0-9]*$', caseSensitive: false);
final _plainNumber = RegExp(r'^[-–—]?$|^\d{1,6}$');
final _startsReference = RegExp(r'^(chq|cheque|ref|utr|value date)\b', caseSensitive: false);
final _timeWord = RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$|^[ap]m$', caseSensitive: false);

double _median(List<double> v, double fallback) {
  if (v.isEmpty) return fallback;
  v.sort();
  return v[v.length ~/ 2];
}

// ---------------------------------------------------------------------------
// The statement
// ---------------------------------------------------------------------------

/// The transactions of a statement (see [readStatementPages]).
List<Map<String, dynamic>> parseLayoutPages(List<({List<PageWord> words, bool ocr})> pages) => readStatementPages(pages).records;

StatementLayout readStatementPages(List<({List<PageWord> words, bool ocr})> input) {
  final pages = [for (final p in input) StatementPage(p.words, p.ocr)];
  final header = pages.where((p) => p.header.isNotEmpty).firstOrNull?.header ?? const <HeaderCell>[];
  HeaderCell? heading(String role) => header.where((c) => c.role == role).firstOrNull;
  final dateHeading = heading('date') ?? heading('value_date');
  bool inBody(StatementPage p, double y) => y > p.headerBottom;

  // 1. The date column.
  List<_Span> datesWhere({required bool withMoney}) => _columnsOf([
        for (final p in pages)
          for (final (i, list) in p.dates.indexed)
            for (final d in list)
              if (inBody(p, d.middle) && (!withMoney || p.money[i].any((m) => m.strict))) (d.left, d.right),
      ]);
  var dateColumns = datesWhere(withMoney: true);
  if (dateColumns.isEmpty && dateHeading != null) dateColumns = datesWhere(withMoney: false);
  _Span? dateColumn;
  if (dateColumns.isNotEmpty) {
    if (dateHeading != null) {
      final under = dateColumns.where((c) => c.touches(dateHeading.left, dateHeading.right)).toList()..sort((a, b) => b.count.compareTo(a.count));
      dateColumn = under.firstOrNull;
    }
    final most = dateColumns.map((c) => c.count).reduce(math.max);
    dateColumn ??= dateColumns.firstWhere((c) => c.count * 2 >= most);
  }
  bool isRowDate(StatementPage p, DateToken d) => dateColumn != null && inBody(p, d.middle) && dateColumn.touches(d.left, d.right);

  // 2. The money columns: amounts on the same line as a row's date (or
  // anywhere under the headings, when no date could be read).
  Iterable<(double, double)> moneySpans({required bool strict}) => [
        for (final p in pages)
          for (final (i, list) in p.money.indexed)
            for (final m in list)
              if (inBody(p, m.middle) &&
                  (!strict || m.strict) &&
                  (dateColumn == null ? header.isNotEmpty : m.left >= dateColumn.right && p.dates[i].any((d) => isRowDate(p, d))))
                (m.left, m.right),
      ];
  final numberHeadings = header.where((c) => const {'debit', 'credit', 'amount', 'balance'}.contains(c.role)).toList()
    ..sort((a, b) => a.center.compareTo(b.center));
  var moneyColumns = _columnsOf(moneySpans(strict: true));
  if (moneyColumns.isEmpty && numberHeadings.isNotEmpty) {
    // Amounts without paise ("1,490"): only under the money headings.
    final before = header.where((c) => c.right < numberHeadings.first.left).map((c) => c.right).fold<double>(0, math.max);
    moneyColumns = _columnsOf(moneySpans(strict: false)).where((c) => c.left > before).toList();
  }
  if (moneyColumns.isEmpty) {
    // Amounts on another line than the date (payment app statements).
    moneyColumns = _columnsOf([
      for (final p in pages)
        if (p.dates.any((l) => l.any((d) => isRowDate(p, d))))
          for (final l in p.money)
            for (final m in l)
              if (m.strict && inBody(p, m.middle) && m.left > dateColumn!.right) (m.left, m.right),
    ]);
  }
  if (moneyColumns.length > 6) {
    final keep = (moneyColumns.toList()..sort((a, b) => b.count.compareTo(a.count))).take(6).toSet();
    moneyColumns = moneyColumns.where(keep.contains).toList();
  }
  if (moneyColumns.isEmpty) return const StatementLayout([]);

  // 3. Rows: a date with amounts beside it, and for now also lines with
  // amounts but no date (some banks print a date once a day).
  final rows = <_Row>[];
  for (final (pi, p) in pages.indexed) {
    rows.addAll(_rowsOnPage(pi, p, header, moneyColumns, isRowDate, inBody));
  }
  final anyDated = rows.any((r) => r.dated && r.values.isNotEmpty && !r.balanceOnly);
  if (!anyDated && header.isEmpty) return const StatementLayout([]);

  // 4. What each money column is.
  final sure = [for (final r in rows) if ((r.dated || !anyDated || r.balanceOnly) && r.values.isNotEmpty) r];
  final prior = numberHeadings.isNotEmpty
      ? _pairWithHeadings(moneyColumns, numberHeadings)
      : switch (moneyColumns.length) {
          1 => <String?>['amount'],
          2 => <String?>['amount', 'balance'],
          final n => <String?>[...List.filled(n - 3, null), 'debit', 'credit', 'balance'],
        };
  var roles = const _Roles();
  var bestScore = double.negativeInfinity;
  for (final candidate in _allRoles(moneyColumns.length)) {
    final s = _score(sure, candidate, prior, moneyColumns, numberHeadings.isEmpty ? 0.05 : 0.2);
    if (s > bestScore) (bestScore, roles) = (s, candidate);
  }
  // Numbers in columns that mean nothing are part of the text.
  for (final r in rows) {
    for (final c in r.values.keys.toList()) {
      if (!roles.used.contains(c)) r.used.removeAll(r.values.remove(c)!.words);
    }
  }
  final newestFirst = _matches(sure, roles, true) > _matches(sure, roles, false);
  if (anyDated) _keepUndatedRows(rows, roles, newestFirst, pages);

  // A date on its own is a row only inside the table.
  rows.removeWhere((r) {
    if (r.values.isNotEmpty) return false;
    final onPage = rows.where((x) => x.page == r.page && x.values.isNotEmpty);
    return onPage.isEmpty || r.y < onPage.first.y || r.y > onPage.last.y;
  });

  _fillDescriptions(pages, rows, header, [for (final c in roles.used) moneyColumns[c]], dateColumn);
  return _toRecords(rows, roles, newestFirst, pages);
}

List<_Row> _rowsOnPage(int pi, StatementPage p, List<HeaderCell> header, List<_Span> moneyColumns, bool Function(StatementPage, DateToken) isRowDate,
    bool Function(StatementPage, double) inBody) {
  final h = p.h;
  final rows = <_Row>[];
  void addMoney(_Row r, MoneyToken m) {
    final c = moneyColumns.indexWhere((s) => s.touches(m.left, m.right));
    if (c < 0) return;
    final old = r.values[c];
    if (old != null && (old.middle - r.y).abs() <= (m.middle - r.y).abs()) return;
    r.values[c] = m;
    r.used.addAll(m.words);
  }

  for (final l in p.dates) {
    final d = l.where((d) => isRowDate(p, d)).firstOrNull;
    if (d != null) rows.add(_Row(pi, d.middle, d.date)..used.addAll(d.words));
  }
  rows.sort((a, b) => a.y.compareTo(b.y));
  final loose = <MoneyToken>[];
  for (final m in p.money.expand((l) => l)) {
    if (!inBody(p, m.middle) || !moneyColumns.any((s) => s.touches(m.left, m.right))) continue;
    _Row? near;
    for (final r in rows) {
      if ((r.y - m.middle).abs() <= h * 0.8 && (near == null || (r.y - m.middle).abs() < (near.y - m.middle).abs())) near = r;
    }
    if (near != null) {
      addMoney(near, m);
    } else if (m.strict) {
      loose.add(m);
    }
  }
  // Dates whose amounts are printed on a neighbouring line.
  for (final (i, r) in rows.indexed) {
    if (r.values.isNotEmpty) continue;
    final until = i + 1 < rows.length ? rows[i + 1].y - h * 0.5 : r.y + h * 6;
    final near = loose.where((m) => m.middle > r.y - h * 2 && m.middle < until && m.middle - r.y < h * 6).toList()
      ..sort((a, b) => (a.middle - r.y).abs().compareTo((b.middle - r.y).abs()));
    for (final m in near.where((m) => (m.middle - near.first.middle).abs() < h * 0.6).toList()) {
      addMoney(r, m);
      loose.remove(m);
    }
  }
  loose.sort((a, b) => a.middle.compareTo(b.middle));
  for (final m in loose) {
    var row = rows.where((r) => !r.dated && (r.y - m.middle).abs() < h * 0.6).firstOrNull;
    if (row == null) rows.add(row = _Row(pi, m.middle, null));
    addMoney(row, m);
  }
  rows.sort((a, b) => a.y.compareTo(b.y));

  // The whole printed line: totals and opening balances, and "Dr" / "Cr".
  final dropped = <_Row>{};
  for (final r in rows) {
    final line = [for (final l in p.lines) if (l.any(r.used.contains)) ...l]..sort((a, b) => a.left.compareTo(b.left));
    final text = lineText(line.where((w) => !r.used.contains(w)).toList());
    final opening = _openingLine.hasMatch(text);
    if (r.values.isNotEmpty && (opening || _totalLine.hasMatch(text))) {
      // An opening balance starts the check; totals are left out.
      if (opening && !RegExp(r'\b(closing|total|count)\b', caseSensitive: false).hasMatch(text)) {
        r.balanceOnly = true;
      } else {
        dropped.add(r);
      }
      continue;
    }
    for (final w in line) {
      if (r.used.contains(w)) continue;
      final t = w.text.toUpperCase().replaceAll(RegExp(r'[().]'), '');
      final typed = header.any((c) => c.role == 'drcr' && c.left - h < w.center && w.center < c.right + h);
      final alone = line.every((o) => identical(o, w) || r.used.contains(o) || o.left - w.right > h * 0.8 || w.left - o.right > h * 0.8);
      if (!typed && !alone) continue;
      if (const {'DR', 'DEBIT', 'DEBITED'}.contains(t) || (typed && t == 'D')) r.marker = 'DR';
      if (const {'CR', 'CREDIT', 'CREDITED'}.contains(t) || (typed && t == 'C')) r.marker = 'CR';
      if (r.marker == null) continue;
      r.used.add(w);
      break;
    }
  }
  return [for (final r in rows) if (!dropped.contains(r)) r];
}

/// Lines without a date are rows when the balance agrees, or when the
/// statement has no balance to ask (those are marked for review).
void _keepUndatedRows(List<_Row> rows, _Roles roles, bool newestFirst, List<StatementPage> pages) {
  final kept = <_Row>[];
  for (final r in rows) {
    if (!r.dated && !r.balanceOnly) {
      final amount = roles.amountOf(r).$1;
      final previous = kept.where((x) => x.date != null).lastOrNull;
      if (amount <= 0 || previous == null) continue;
      if (roles.balance != null) {
        final balance = roles.balanceOf(r);
        final before = kept.lastWhere((x) => roles.balanceOf(x) != null, orElse: () => previous);
        final beforeBalance = roles.balanceOf(before);
        if (balance == null || beforeBalance == null) continue;
        if (!_same((balance - beforeBalance).abs(), newestFirst ? roles.amountOf(before).$1 : amount)) continue;
      } else if (previous.page != r.page || r.y - previous.y > pages[r.page].h * 8) {
        continue;
      }
      r.date = previous.date;
    }
    kept.add(r);
  }
  rows
    ..clear()
    ..addAll(kept);
}

// ---------------------------------------------------------------------------
// Records
// ---------------------------------------------------------------------------

StatementLayout _toRecords(List<_Row> rows, _Roles roles, bool newestFirst, List<StatementPage> pages) {
  final deltas = _deltas(rows, roles, newestFirst);
  final checked = deltas.whereType<double>().length;
  final matched = _matches(rows, roles, newestFirst);
  final trustBalance = matched >= 1 && matched * 2 >= checked;
  final markers = {for (final r in rows) ?roles.amountMarker(r)};
  final wrapLength = _hardWrapLength(rows, (r) => pages[r.page].h);
  final textRight = rows.expand((r) => r.lines).fold<double>(0, (m, l) => math.max(m, l.last.right));

  final records = <Map<String, dynamic>>[];
  var breaks = 0;
  for (final (i, r) in rows.indexed) {
    if (r.balanceOnly) continue;
    var (amount, type) = roles.amountOf(r);
    final delta = deltas[i];
    final byBalance = delta == null ? null : (delta > 0 ? 'INCOME' : 'EXPENSE');
    var review = false, verified = false;
    if (delta != null && trustBalance) {
      if (amount == 0) {
        // Both columns filled: the one the balance agrees with.
        amount = [r.of(roles.debit).abs(), r.of(roles.credit).abs()].firstWhere((v) => v > 0 && _same(v, delta.abs()), orElse: () => 0);
      }
      if (amount > 0 && _same(delta.abs(), amount)) {
        type = byBalance;
        verified = true;
      } else {
        breaks++;
        review = true;
        if (amount == 0 && delta != 0) (amount, type) = (delta.abs(), byBalance);
      }
    }
    var description = _joinLines(r.lines, wrapLength, textRight, pages[r.page].h);
    if (type == null && amount > 0) {
      if (markers.length == 1 && markers.single == 'CR') {
        // Card statements mark only what came back: "450.00" / "450.00 Cr".
        type = 'EXPENSE';
      } else {
        type = _typeFromText(description);
        review = true;
      }
    }
    if (description.isEmpty) {
      // Better a row to check than a payment silently lost.
      description = 'No description';
      review = true;
    }

    final words = [...r.lines.expand((l) => l), ...r.used];
    final confidences = [for (final w in words) if (w.confidence >= 0) w.confidence];
    final lowConfidence = confidences.isEmpty || confidences.reduce((a, b) => a + b) / confidences.length < 65;
    // Only a reference number, no name: the description was probably read
    // from the wrong column.
    final referenceLike = RegExp(r'^[A-Za-z0-9/-]{10,}$').hasMatch(description) && !RegExp(r'[A-Za-z]{4,}').hasMatch(description);
    records.add({
      'row_index': records.length,
      'date': r.date == null ? null : isoDate(r.date!),
      'time': null,
      'description': description.length > 255 ? description.substring(0, 255) : description,
      'amount': (amount * 100).roundToDouble() / 100,
      'type': type,
      'category': null,
      'subcategory': null,
      'needs_review': review || r.date == null || type == null || amount <= 0 || referenceLike || (!verified && (lowConfidence || !r.dated)),
      'raw_data': {'ocr_line': lineText(words), 'balance': roles.balanceOf(r)},
    });
  }
  return StatementLayout(records, balanceBreaks: breaks, balanceChecked: trustBalance ? checked : 0);
}

/// The direction some narrations state: "UPI/DR/...", "NEFT CR-...", "Paid to".
String? _typeFromText(String text) {
  if (RegExp(r'^\W*(received from|refund|cashback)\b|[/ -]cr[/ -]|\bcredited\b|\binterest (paid|credit)', caseSensitive: false).hasMatch(text)) return 'INCOME';
  if (RegExp(r'^\W*(paid to|sent to|payment to|money sent)\b|[/ -]dr[/ -]|\bdebited\b|^ach d-|^atw|^pos\b', caseSensitive: false).hasMatch(text)) return 'EXPENSE';
  return null;
}

// ---------------------------------------------------------------------------
// Descriptions
// ---------------------------------------------------------------------------

/// Where a bank prints the description lines next to the row's date.
enum _Placing { below, around, above }

class _PageText {
  _PageText(this.lines, this.anchors, this.canContinue, this.h);

  /// Description lines in this page's table, top to bottom.
  final List<List<PageWord>> lines;
  final List<_Row> anchors;

  /// Lines before the first row may belong to the last row of the page before.
  final bool canContinue;
  final double h;
}

/// The cheapest way to cut [t]'s lines into one run per row. Returns the
/// cost and, for each row, where its run starts.
(double, List<int>) _share(_PageText t, _Placing placing, double gap, int? wrapLength) {
  final ys = [for (final l in t.lines) lineMiddle(l)];
  final n = t.anchors.length, count = ys.length;
  final isReference = [for (final l in t.lines) _startsReference.hasMatch(lineText(l))];
  // Text level with a date is that row's.
  final owner = [for (final y in ys) t.anchors.indexWhere((a) => (a.y - y).abs() < t.h * 0.4)];
  // A line cut at the letter limit goes on in the next one.
  final goesOn = [for (final l in t.lines) wrapLength != null && _printedLength(l, t.h) >= wrapLength];
  // Some banks centre the text with an empty line under it, so half a line
  // off centre costs little.
  double offCentre(double d) => d.abs() * 0.2 + 0.8 * math.max(0.0, d.abs() - gap * 0.5);
  double cost(int k, int from, int to) {
    if (from == to) return t.h * 2;
    final y = t.anchors[k].y;
    var c = switch (placing) {
      _Placing.below => (ys[from] - y).abs(),
      _Placing.above => (ys[to - 1] - y).abs(),
      _Placing.around => offCentre((ys[from] + ys[to - 1]) / 2 - y),
    };
    for (var i = from; i < to; i++) {
      if (owner[i] >= 0 && owner[i] != k) c += t.h * 10;
      if (i == from) continue;
      c += 0.15 * math.max(0.0, ys[i] - ys[i - 1] - gap * 1.2);
    }
    if (from > 0 && goesOn[from - 1]) c += t.h * 2;
    // "Chq: 123" ends a row, it does not start one.
    if (isReference[from] && (ys[from] - y).abs() > t.h * 0.6) c += t.h * 2;
    return c;
  }

  const inf = double.infinity;
  var best = List<double>.filled(count + 1, inf);
  best[0] = 0;
  for (var j = 1; j <= count && t.canContinue && ys[j - 1] < t.anchors.first.y - t.h * 0.6; j++) {
    best[j] = t.h * (placing == _Placing.below ? 0.5 : 1.5);
  }
  final from = List.generate(n, (_) => List<int>.filled(count + 1, 0));
  for (var k = 0; k < n; k++) {
    final next = List<double>.filled(count + 1, inf);
    for (var j = 0; j <= count; j++) {
      for (var i = math.max(0, j - 40); i <= j; i++) {
        if (best[i] == inf) continue;
        final c = best[i] + cost(k, i, j);
        if (c < next[j]) {
          next[j] = c;
          from[k][j] = i;
        }
      }
    }
    best = next;
  }
  if (best[count] == inf) return (inf, const []);
  final starts = List<int>.filled(n, 0);
  var j = count;
  for (var k = n - 1; k >= 0; k--) {
    j = starts[k] = from[k][j];
  }
  return (best[count], starts);
}

/// The text columns of the table, and which of them hold the description.
class _TextColumns {
  _TextColumns(this.columns, this.kinds, this.barriers);
  final List<_Span> columns;
  final List<String> kinds;

  /// The date and money columns.
  final List<_Span> barriers;

  bool blocked(PageWord w) => barriers.any((b) => b.holds(w.center));
  bool known(PageWord w) => blocked(w) || columns.any((c) => c.holds(w.center));

  /// Each description column reaches halfway to what is next to it.
  late final _reach = [
    for (final (i, c) in columns.indexed)
      if (kinds[i] == 'description')
        _Span(
          [...columns, ...barriers].where((e) => !identical(e, c) && e.center < c.center).map((e) => (e.right + c.left) / 2).fold(double.negativeInfinity, math.max),
          [...columns, ...barriers].where((e) => !identical(e, c) && e.center > c.center).map((e) => (e.left + c.right) / 2).fold(double.infinity, math.min),
        ),
  ];
  bool isDescription(PageWord w) => _reach.any((s) => s.holds(w.center));
}

_TextColumns? _findTextColumns(
    List<StatementPage> pages, List<_Row> Function(int) rowsOn, Set<PageWord> used, List<HeaderCell> header, List<_Span> barriers, _Span? dateColumn, double h) {
  // With a row or two, the text may all be above or below them.
  final reach = pages.indexed.fold<int>(0, (n, p) => n + rowsOn(p.$1).length) < 3 ? 4.0 : 0.8;
  final body = <PageWord>[];
  var lineCount = 0;
  for (final (pi, p) in pages.indexed) {
    final on = rowsOn(pi);
    if (on.isEmpty) continue;
    for (final l in p.lines) {
      final y = lineMiddle(l);
      if (y < on.first.y - reach * p.h || y > on.last.y + reach * p.h || y <= p.headerBottom) continue;
      if (_totalLine.hasMatch(lineText(l)) || _pageNoise.hasMatch(lineText(l))) continue;
      lineCount++;
      body.addAll(l.where((w) => !used.contains(w) && !barriers.any((b) => b.holds(w.center))));
    }
  }
  if (body.isEmpty) return null;

  // Columns are what is left between empty vertical strips. A few stray
  // words across a strip don't close it on a long statement.
  const bin = 2.0;
  final cover = List<int>.filled(body.map((w) => w.right).reduce(math.max) ~/ bin + 2, 0);
  for (final w in body) {
    for (var b = math.max(0, w.left ~/ bin); b <= w.right ~/ bin; b++) {
      cover[b]++;
    }
  }
  final limit = lineCount ~/ 60;
  final columns = <_Span>[];
  for (var b = 0; b < cover.length; b++) {
    if (cover[b] <= limit) continue;
    final l = b * bin, r = (b + 1) * bin;
    if (columns.isNotEmpty && l - columns.last.right < h * 0.5 && !barriers.any((x) => x.center > columns.last.right && x.center < l)) {
      columns.last.right = r;
    } else {
      columns.add(_Span(l, r));
    }
  }
  if (columns.isEmpty) columns.add(_Span(body.map((w) => w.left).reduce(math.min), body.map((w) => w.right).reduce(math.max)));

  String kindOf(int index) {
    final c = columns[index];
    final words = body.where((w) => c.holds(w.center)).toList();
    if (words.isEmpty) return 'none';
    double share(bool Function(PageWord) test) => words.where(test).length / words.length;
    bool isDate(PageWord w) => statementDate(w.text) != null;
    if (share(isDate) >= 0.7) return 'value_date';
    final over = {for (final x in header) if (x.left < c.right && x.right > c.left) ?x.role};
    if (over.contains('description')) return 'description';
    final named = over.where((r) => const {'reference', 'value_date', 'other', 'drcr', 'date'}.contains(r)).firstOrNull;
    if (named != null) return named;
    if (dateColumn != null && c.right <= dateColumn.left + h) return 'other';
    if (index > 0 && share((w) => _referenceWord.hasMatch(w.text) || _plainNumber.hasMatch(w.text) || isDate(w)) >= 0.8) return 'reference';
    return 'description';
  }

  final kinds = [for (var i = 0; i < columns.length; i++) kindOf(i)];
  if (!kinds.contains('description')) {
    // Nothing looks like one: the widest text column.
    var widest = 0;
    for (var i = 1; i < columns.length; i++) {
      if (columns[i].right - columns[i].left > columns[widest].right - columns[widest].left) widest = i;
    }
    kinds[widest] = 'description';
  }
  return _TextColumns(columns, kinds, barriers);
}

/// Finds the description column(s) and gives each row its lines.
void _fillDescriptions(List<StatementPage> pages, List<_Row> rows, List<HeaderCell> header, List<_Span> money, _Span? dateColumn) {
  final used = {for (final r in rows) ...r.used};
  List<_Row> rowsOn(int page) => [for (final r in rows) if (r.page == page && !r.balanceOnly) r];
  final h = _median([for (final p in pages) p.h], 14);
  final columns = _findTextColumns(pages, rowsOn, used, header, [?dateColumn, ...money], dateColumn, h);
  if (columns == null) return;
  bool isText(StatementPage p, PageWord w) => w.middle > p.headerBottom && !used.contains(w) && columns.isDescription(w);

  // Lines printed at the same place on several pages are letterhead.
  String place(List<PageWord> l) => '${(lineMiddle(l) / 8).round()}|${lineText(l).replaceAll(RegExp(r'\d'), '#')}';
  final repeated = <String, Set<int>>{};
  for (final (pi, p) in pages.indexed) {
    for (final l in p.lines) {
      repeated.putIfAbsent(place(l), () => {}).add(pi);
    }
  }

  final gaps = <double>[];
  for (final (pi, p) in pages.indexed) {
    final on = rowsOn(pi);
    if (on.isEmpty) continue;
    final ys = [for (final l in groupLines(p.words.where((w) => isText(p, w) && w.middle > on.first.y - p.h && w.middle < on.last.y + p.h))) lineMiddle(l)];
    for (var i = 1; i < ys.length; i++) {
      gaps.add(ys[i] - ys[i - 1]);
    }
  }
  final gap = _median(gaps, h * 2);

  final texts = <_PageText>[];
  for (final (pi, p) in pages.indexed) {
    final on = rowsOn(pi);
    if (on.isEmpty) continue;
    final wholeLine = <PageWord, List<PageWord>>{for (final l in p.lines) for (final w in l) w: l};
    final openingY = rows.where((r) => r.page == pi && r.balanceOnly && r.y < on.first.y).lastOrNull?.y;
    bool noise(List<PageWord> l) {
      final full = wholeLine[l.first]!;
      return !full.any(used.contains) && (_pageNoise.hasMatch(lineText(full)) || _totalLine.hasMatch(lineText(full)));
    }

    // Letterhead, summaries and the like, next to the table.
    bool outside(List<PageWord> l, double distance) {
      final full = wholeLine[l.first]!;
      if (noise(l)) return true;
      if (full.any(used.contains)) return false;
      if (distance > gap * 1.3 && !_startsReference.hasMatch(lineText(l)) && repeated[place(full)]!.length > 1) return true;
      return full.any((w) => !columns.known(w) && !columns.isDescription(w) || (dateColumn != null && dateColumn.holds(w.center) && !_timeWord.hasMatch(w.text)));
    }

    final inside = <List<PageWord>>[], before = <List<PageWord>>[], after = <List<PageWord>>[];
    for (final l in groupLines(p.words.where((w) => isText(p, w)))) {
      final y = lineMiddle(l);
      if (y < on.first.y - p.h * 0.6) {
        before.add(l);
      } else if (y > on.last.y + p.h * 0.6) {
        after.add(l);
      } else if (!noise(l)) {
        inside.add(l);
      }
    }
    var edge = on.first.y;
    for (final l in before.reversed) {
      if (edge - lineMiddle(l) > gap * 2.2 || outside(l, edge - lineMiddle(l)) || (openingY != null && lineMiddle(l) < openingY + p.h * 0.6)) break;
      inside.insert(0, l);
      edge = lineMiddle(l);
    }
    edge = on.last.y;
    for (final l in after) {
      if (lineMiddle(l) - edge > gap * 2.2 || outside(l, lineMiddle(l) - edge)) break;
      inside.add(l);
      edge = lineMiddle(l);
    }
    texts.add(_PageText(inside, on, texts.isNotEmpty && openingY == null, p.h));
  }

  // Where this bank cuts its lines, if many end at the same letter count.
  final lengths = <int, int>{};
  for (final t in texts) {
    for (final l in t.lines) {
      lengths.update(_printedLength(l, t.h), (n) => n + 1, ifAbsent: () => 1);
    }
  }
  int from(int n) => lengths.entries.where((e) => e.key >= n).fold(0, (s, e) => s + e.value);
  final wrapLength = (lengths.keys.where((n) => n >= 20 && lengths[n]! >= 3 && lengths[n]! * 2 >= from(n)).toList()..sort()).lastOrNull;

  var best = _Placing.below;
  var bestCost = double.infinity;
  for (final placing in _Placing.values) {
    var cost = texts.fold<double>(0, (s, t) => s + _share(t, placing, gap, wrapLength).$1);
    // Below is the usual way; text ending at the date is rare, and looks
    // like "below" except at the ends of a page.
    if (placing == _Placing.below) cost *= 0.95;
    if (placing == _Placing.above) cost = cost * 1.5 + h * 2 * texts.length;
    if (cost < bestCost) (bestCost, best) = (cost, placing);
  }
  _Row? lastRow;
  for (final t in texts) {
    final (_, starts) = _share(t, best, gap, wrapLength);
    if (starts.isEmpty) continue;
    lastRow?.lines.addAll(t.lines.sublist(0, starts.first));
    for (var k = 0; k < t.anchors.length; k++) {
      t.anchors[k].lines.addAll(t.lines.sublist(starts[k], k + 1 < starts.length ? starts[k + 1] : t.lines.length));
    }
    lastRow = t.anchors.last;
  }
}

/// Letters in a line as printed, counting wide gaps as two spaces.
int _printedLength(List<PageWord> l, double h) {
  var n = lineText(l).length;
  for (var i = 1; i < l.length; i++) {
    if (l[i].left - l[i - 1].right > h * 0.6) n++;
  }
  return n;
}

/// Some banks cut narrations every N letters, mid-word ("TOUBRO LI" /
/// "MITED"). N when this statement does that, else null.
int? _hardWrapLength(List<_Row> rows, double Function(_Row) h) {
  final lengths = [
    for (final r in rows)
      for (var i = 0; i + 1 < r.lines.length; i++) _printedLength(r.lines[i], h(r)),
  ];
  if (lengths.length < 3) return null;
  final longest = lengths.reduce(math.max);
  final full = lengths.where((n) => n >= longest - 1).length;
  return longest >= 20 && full * 2 >= lengths.length ? longest : null;
}

String _joinLines(List<List<PageWord>> lines, int? wrapLength, double textRight, double h) {
  final out = StringBuffer();
  for (final (i, line) in lines.indexed) {
    final text = lineText(line);
    if (i > 0) {
      final previous = lines[i - 1];
      final before = lineText(previous);
      // Cut at the letter limit, or one long unbroken word that filled the
      // column, or a break after a dash or slash.
      final cut = wrapLength != null && _printedLength(previous, h) >= wrapLength;
      final filled = previous.length == 1 && before.length >= 15 && textRight - previous.last.right < h * 1.5;
      final glue = !_startsReference.hasMatch(text) && (cut || filled || RegExp(r'[/@_]$|\S-$').hasMatch(before));
      if (!glue) out.write(' ');
    }
    out.write(text);
  }
  return out.toString().replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[ :\-|]+|[ :\-|]+$'), '');
}

const _bankNames = [
  'State Bank of India', 'HDFC Bank', 'ICICI Bank', 'Axis Bank', 'Kotak Mahindra Bank', 'Punjab National Bank', 'Bank of Baroda',
  'Canara Bank', 'Union Bank of India', 'IDFC FIRST Bank', 'Yes Bank', 'IndusInd Bank', 'Federal Bank', 'Indian Bank', 'Bank of India',
  'AU Small Finance Bank', 'RBL Bank', 'South Indian Bank', 'Karur Vysya Bank', 'City Union Bank', 'Indian Overseas Bank',
];

/// The bank named in the statement's first pages, if any.
String? detectBank(String text) {
  final lower = text.toLowerCase();
  for (final bank in _bankNames) {
    if (lower.contains(bank.toLowerCase())) return bank;
  }
  return null;
}
