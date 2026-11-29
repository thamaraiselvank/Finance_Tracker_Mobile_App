/// Reads real PDF files (made here, with invented people and payments) the
/// way the app does, in the layouts of different banks. Hand-placed words
/// are not enough: the PDF library reports the ink of each letter, and that
/// is what broke dates and amounts before.
library;

import 'dart:io';
import 'dart:math';

import 'package:finance_tracker_mobile/import/layout_parser.dart';
import 'package:finance_tracker_mobile/import/pdf_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' as p;
import 'package:pdfrx/pdfrx.dart';

/// A payment as printed. Positive amounts are money in.
class Pay {
  Pay(this.date, this.text, this.amount, this.balance);
  final DateTime date;
  final String text;
  final double amount, balance;
}

String two(int n) => n.toString().padLeft(2, '0');
String dmy(DateTime d, [String s = '/']) => '${two(d.day)}$s${two(d.month)}$s${d.year}';
String dmyShort(DateTime d) => '${two(d.day)}/${two(d.month)}/${two(d.year % 100)}';
const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// 1,08,272.30, or 108,272.30 when not [lakh].
String money(double v, {bool lakh = true}) {
  final s = v.abs().toStringAsFixed(2).split('.');
  if (s[0].length <= 3) return s.join('.');
  var head = s[0].substring(0, s[0].length - 3);
  final tail = s[0].substring(s[0].length - 3);
  final step = lakh ? 2 : 3;
  final parts = <String>[];
  while (head.length > step) {
    parts.insert(0, head.substring(head.length - step));
    head = head.substring(0, head.length - step);
  }
  return '${[head, ...parts].join(',')},$tail.${s[1]}';
}

const texts = [
  'UPI-ASHAKUMARI-PAYTM-11112222@PAYTM-PYTM0123456-400000000001-UPI',
  'UPI-RAVI  G-RAVIG1111@OKSBI-SBIN0016403-400000000002-UPI',
  'ACH D- SAMPLE INSURANCE-3000000000424',
  'UPI-MEENA SHAH-MEENASHAH111@OKHDFCBANK-HDFC0004013-400000000003-CAR RENT',
  'NEFT CR-ICIC0000001-EXAMPLE AND COMPANY LIMITED-ASHA KUMARI K-CMS4000000004 SALARY',
  'CREDIT INTEREST CAPITALISED',
  'ME DC SI 400000XXXXXX1111 SAMPLE SOFTWARE INDIA',
  'POS 400000XXXXXX1111 11 MART',
  'UPI-1 STOP SHOP-1STOP.1@YBL-YESB0YBLUPI-411111111111-PAYMENT FROM PHONE',
];

/// [n] payments with awkward amounts (ones, round numbers, lakhs, paise).
List<Pay> payments(int n, {int seed = 7, bool paise = true}) {
  final random = Random(seed);
  const amounts = [1.0, 11.11, 1490.0, 10000.0, 4201.0, 111111.11, 2.0, 37920.5, 16.0, 999.99, 1100.1];
  var date = DateTime.utc(2024, 1, 1);
  var balance = paise ? 136407.45 : 136407.0;
  final out = <Pay>[];
  for (var i = 0; i < n; i++) {
    if (random.nextInt(3) > 0) date = date.add(const Duration(days: 1));
    final text = texts[random.nextInt(texts.length)];
    var a = amounts[random.nextInt(amounts.length)] + i;
    if (!paise) a = a.roundToDouble();
    if (!(text.contains(' CR-') || text.contains('INTEREST') || balance - a < 1000)) a = -a;
    balance = ((balance + a) * 100).roundToDouble() / 100;
    out.add(Pay(date, text, a, balance));
  }
  return out;
}

List<String> hardWrap(String text, int n) => [for (var i = 0; i < text.length; i += n) text.substring(i, min(text.length, i + n))];

/// Draws text at exact places, in points from the top left of an A4 page.
class Canvas {
  Canvas({this.serif = false, this.rotate = p.PdfPageRotation.none});
  final bool serif;
  final p.PdfPageRotation rotate;
  final doc = p.PdfDocument();
  late final font = serif ? p.PdfFont.times(doc) : p.PdfFont.helvetica(doc);
  final double height = p.PdfPageFormat.a4.height;
  late p.PdfGraphics g;

  void page() => g = p.PdfPage(doc, pageFormat: p.PdfPageFormat.a4, rotate: rotate).getGraphics();

  double width(String s, double size) => font.stringMetrics(s).advanceWidth * size;

  void left(double x, double y, String s, [double size = 7.5]) {
    if (s.isNotEmpty) g.drawString(font, size, s, x, height - y);
  }

  void right(double x, double y, String s, [double size = 7.5]) => left(x - width(s, size), y, s, size);
  void center(double x, double y, String s, [double size = 7.5]) => left(x - width(s, size) / 2, y, s, size);
  void line(double x1, double y1, double x2, double y2) {
    g.drawLine(x1, height - y1, x2, height - y2);
    g.strokePath();
  }

  Future<StatementLayout> read() async {
    final pdf = await PdfDocument.openData(await doc.save());
    final pages = <PdfPageWords>[];
    for (final page in pdf.pages) {
      final raw = (await page.loadText())!;
      pages.add((words: wordsFromChars(raw.fullText, uprightRects(raw.charRects, page.rotation, page.width, page.height), page.height), ocr: false));
    }
    await pdf.dispose();
    return readStatementPages(pages);
  }
}

String squeeze(Object? s) => s.toString().replaceAll(RegExp(r'\s'), '');

void check(StatementLayout layout, List<Pay> expected, {bool exactText = true, bool firstReviewed = false}) {
  final rows = layout.records;
  for (var i = 0; i < min(rows.length, expected.length); i++) {
    final r = rows[i], e = expected[i];
    final reason = 'row $i: $r';
    expect(r['date'], e.date.toIso8601String().substring(0, 10), reason: reason);
    expect(r['amount'], closeTo(e.amount.abs(), 0.001), reason: reason);
    if (firstReviewed && i == 0) continue;
    expect(r['type'], e.amount > 0 ? 'INCOME' : 'EXPENSE', reason: reason);
    if (exactText) expect(squeeze(r['description']), squeeze(e.text), reason: reason);
    expect(r['needs_review'], isFalse, reason: reason);
  }
  expect(rows, hasLength(expected.length));
  expect(layout.balanceBreaks, 0);
}

/// HDFC: letterhead on every page, headings only on the first, narrations
/// cut at 40 letters below the date, no lines between rows.
Canvas hdfc(List<Pay> list, {int perPage = 14}) {
  final c = Canvas(serif: true);
  var y = 0.0, n = 0;
  void letterhead() {
    c.page();
    n++;
    c.left(263, 16, 'Page No .: $n');
    const address = ['MS.     ASHA KUMARI', 'NO 1/1 11TH STREET', 'SAMPLE NAGAR', 'Chennai 600001', 'JOINT HOLDERS :'];
    for (final (i, t) in address.indexed) {
      c.left(24, 82.0 + i * 11, t);
    }
    const account = [
      ('Account Branch', 'SAMPLE'),
      ('Address', 'HDFC BANK LTD.'),
      ('OD Limit', '0.00'),
      ('Account No', '10000000000001   PRIME'),
      ('A/C Open Date', '30/07/2022'),
      ('Branch Code', '1111        Product Code : 113'),
    ];
    for (final (i, (k, v)) in account.indexed) {
      c.left(308, 46.0 + i * 8, k);
      c.left(360, 46.0 + i * 8, ':  $v');
    }
    c.left(24, 176, 'Nomination :  Sample P');
    c.left(24, 198, 'From  :  01/01/2024');
    c.left(135, 198, 'To  :  31/12/2024');
    c.left(308, 198, 'Statement of account', 10);
    y = 212;
    if (n > 1) return;
    const heads = [
      (26.0, 'Date'), (130.0, 'Narration'), (260.0, 'Chq./Ref.No.'), (326.0, 'Value Dt'),
      (372.0, 'Withdrawal Amt.'), (442.0, 'Deposit Amt.'), (516.0, 'Closing Balance'),
    ];
    for (final (x, t) in heads) {
      c.left(x, y, t);
    }
    y += 16;
  }

  void footer() {
    c.left(24, 800, 'HDFC BANK LIMITED', 7);
    c.left(24, 809, '*Closing balance includes funds earmarked for hold and uncleared funds', 6);
    c.left(24, 817, 'Contents of this statement will be considered correct if no error is reported within 30 days', 6);
  }

  for (final (i, e) in list.indexed) {
    if (i % perPage == 0) {
      if (i > 0) footer();
      letterhead();
    }
    c.left(24, y, dmyShort(e.date));
    c.right(320, y, '0000${400000000000 + i * 1111}');
    c.left(328, y, dmyShort(e.date));
    c.right(e.amount < 0 ? 429 : 500, y, money(e.amount, lakh: false));
    c.right(574, y, money(e.balance, lakh: false));
    final lines = hardWrap(e.text, 40);
    for (final (k, t) in lines.indexed) {
      c.left(k == 1 && i % 5 == 0 ? 56 : 60, y + k * 16, t);
    }
    y += 16 * lines.length;
  }
  y += 14;
  c.left(24, y, 'STATEMENT SUMMARY  :-');
  const summary = [(24.0, 'Opening Balance'), (120.0, 'Dr Count'), (180.0, 'Cr Count'), (380.0, 'Debits'), (460.0, 'Credits'), (530.0, 'Closing Bal')];
  for (final (x, t) in summary) {
    c.left(x, y + 12, t);
  }
  c.left(24, y + 24, '136,407.45');
  c.left(120, y + 24, '28');
  c.left(180, y + 24, '4');
  c.right(429, y + 24, '211,111.00');
  c.right(500, y + 24, '111,111.00');
  c.right(574, y + 24, money(list.last.balance, lakh: false));
  footer();
  return c;
}

/// Canara: text around the date, a "Chq:" line, an opening balance, deposits
/// before withdrawals, no lines at all.
Canvas canara(List<Pay> list, List<List<String>> wrapped, {int perPage = 6}) {
  final c = Canvas();
  var y = 0.0;
  for (final (i, e) in list.indexed) {
    if (i % perPage == 0) {
      c.page();
      y = 60;
      if (i == 0) {
        c.left(62, 30, 'Statement for A/c XXXXXXXX1111 between 01-Jan-2025 and 31-Dec-2025', 9.5);
        c.left(42, 60, 'Customer Id', 9.5);
        c.left(136, 60, 'XXXXXX11', 9.5);
        c.left(312, 60, 'Branch Code', 9.5);
        c.left(405, 60, '111', 9.5);
        for (final (x, t) in [(81.0, 'Date'), (211.0, 'Particulars'), (350.0, 'Deposits'), (446.0, 'Withdrawals'), (532.0, 'Balance')]) {
          c.center(x, 100, t, 9.5);
        }
        c.line(38, 88, 576, 88);
        c.line(38, 110, 576, 110);
        c.right(400, 122, 'Opening Balance', 9.5);
        c.right(574, 122, '1,36,407.45', 9.5);
        y = 137;
      }
    }
    final top = y;
    for (final t in wrapped[i]) {
      c.left(128, y, t, 9.5);
      y += 11;
    }
    y += 11;
    c.left(128, y, 'Chq: ${i % 3 == 0 ? 0 : 500000000000 + i}', 9.5);
    final mid = (top + y) / 2;
    c.center(82, mid, dmy(e.date, '-'), 9.5);
    c.right(e.amount > 0 ? 399 : 488, mid, money(e.amount), 9.5);
    c.right(573, mid, money(e.balance), 9.5);
    y += 22;
    if (i % perPage == perPage - 1) c.center(300, 820, 'page ${i ~/ perPage + 1}', 8);
  }
  return c;
}

/// Every cell boxed, "0.00" in the empty amount column, left-aligned amounts.
Canvas boxed(List<Pay> list, {bool headings = true, int perPage = 20}) {
  final c = Canvas(serif: true);
  const x = [17.0, 66.0, 223.0, 311.0, 382.0, 445.0, 515.0, 581.0];
  var top = 0.0;
  void row(List<String> cells) {
    final wrapped = hardWrap(cells[1], 40);
    final h = 12.0 + (wrapped.length > 1 ? wrapped.length * 7.0 + 6 : 0);
    for (final v in x) {
      c.line(v, top, v, top + h);
    }
    c.line(x.first, top, x.last, top);
    c.line(x.first, top + h, x.last, top + h);
    final mid = top + h / 2 + 2;
    for (final (i, t) in cells.indexed) {
      if (i != 1) c.left(x[i] + 2.5, mid, t, 6);
    }
    // Centred with an empty line under it, as that bank prints it.
    for (final (k, t) in wrapped.indexed) {
      c.left(x[1] + 2.5, mid - (wrapped.length - 1) * 3.5 - (wrapped.length == 2 ? 3 : 0) + k * 7, t, 6);
    }
    top += h;
  }

  for (final (i, e) in list.indexed) {
    if (i % perPage == 0) {
      c.page();
      top = 17;
      if (i == 0 && headings) row(['Date', 'Narration', 'Chq/Ref Number', 'Value Date', 'Withdrawal', 'Deposit', 'Closing Balance']);
    }
    final reference = i % 4 == 0 ? '' : (i % 5 == 0 ? 'MB19205424887T28' : '30928395${two(i)}21');
    row([dmy(e.date), e.text, reference, dmy(e.date), e.amount < 0 ? money(e.amount) : '0.00', e.amount > 0 ? money(e.amount) : '0.00', money(e.balance)]);
  }
  return c;
}

typedef Column = (double x, bool right, String heading);

/// A plain table: one line per row.
Canvas plain(List<Pay> list, List<Column> columns, List<String> Function(int, Pay) cells,
    {int perPage = 30, p.PdfPageRotation rotate = p.PdfPageRotation.none, bool headings = true, List<double>? headingLeft}) {
  final c = Canvas(rotate: rotate);
  void put(Column col, double y, String t) => col.$2 ? c.right(col.$1, y, t) : c.left(col.$1, y, t);
  for (final (i, e) in list.indexed) {
    if (i % perPage == 0) {
      c.page();
      c.left(30, 30, 'Example Bank account statement 01/01/2024 to 31/12/2024');
      if (headings) {
        for (final (k, col) in columns.indexed) {
          headingLeft == null ? put(col, 60, col.$3) : c.left(headingLeft[k], 60, col.$3);
        }
      }
    }
    for (final (k, t) in cells(i, e).indexed) {
      put(columns[k], 80.0 + (i % perPage) * 20, t);
    }
  }
  return c;
}

void main() {
  final pdfium = File('${Directory.current.path}/build/native_assets/windows/pdfium.dll');
  final skip = pdfium.existsSync() ? null : 'PDFium is not built for this computer yet';

  setUpAll(() async {
    if (skip != null) return;
    Pdfrx.pdfiumModulePath = pdfium.path;
    await pdfrxInitialize(tmpPath: Directory.systemTemp.path);
  });

  group('bank layouts', skip: skip, () {
    for (final seed in [1, 2, 3, 4, 5]) {
      test('HDFC: headings on page 1 only, text below the date (set $seed)', () async {
        final list = payments(40, seed: seed);
        check(await hdfc(list).read(), list);
      });
      test('boxed table with 0.00 in empty cells (set $seed)', () async {
        final list = payments(70, seed: seed);
        check(await boxed(list).read(), list);
      });
      test('boxed table without any headings (set $seed)', () async {
        final list = payments(70, seed: seed);
        check(await boxed(list, headings: false).read(), list);
      });
      test('Canara: text around the date, Chq line, opening balance (set $seed)', () async {
        final list = payments(24, seed: seed);
        final layout = await canara(list, [for (final e in list) hardWrap(e.text, 22)]).read();
        check(layout, list, exactText: false);
        for (final (i, r) in layout.records.indexed) {
          expect(squeeze(r['description']), squeeze('${list[i].text}Chq: ${i % 3 == 0 ? 0 : 500000000000 + i}'), reason: '$i $r');
        }
      });
    }

    test('hard-cut words are joined again', () async {
      final list = payments(40);
      final layout = await hdfc(list).read();
      final salary = layout.records.firstWhere((r) => (r['description'] as String).startsWith('NEFT'));
      expect(salary['description'], 'NEFT CR-ICIC0000001-EXAMPLE AND COMPANY LIMITED-ASHA KUMARI K-CMS4000000004 SALARY');
    });

    test('Canara: the date between two lines of text', () async {
      final list = [
        Pay(DateTime.utc(2025, 1, 4), '', 3886.5, 140293.95),
        Pay(DateTime.utc(2025, 1, 6), '', -3886, 136407.95),
      ];
      final layout = await canara(list, [
        ['NEFT CR-YESF000000000001-', 'YESB0000001-SAMPLE', 'BROKING LTD'],
        ['UPI/DR/500000000001/SAMPLE', 'A', 'B/HDFC/**KING@HDFCBANK/', '11111111//SBI11111/06/01/', '2025 09:12:11'],
      ]).read();
      check(layout, list, exactText: false);
      expect(layout.records[0]['description'], 'NEFT CR-YESF000000000001-YESB0000001-SAMPLE BROKING LTD Chq: 0');
      expect(layout.records[1]['description'], 'UPI/DR/500000000001/SAMPLEA B/HDFC/**KING@HDFCBANK/11111111//SBI11111/06/01/2025 09:12:11 Chq: 500000000001');
    });
  });

  group('tables', skip: skip, () {
    // Texts short enough for their column.
    List<Pay> fit(List<Pay> l, int n) => [for (final e in l) Pay(e.date, e.text.substring(0, min(n, e.text.length)).replaceAll(RegExp(r'[- ]+$'), ''), e.amount, e.balance)];
    final list = fit(payments(75), 56);
    const names = ['Date', 'Particulars', 'Debit', 'Credit', 'Balance'];
    List<Column> five([List<String> heads = names]) =>
        [(30, false, heads[0]), (90, false, heads[1]), (425, true, heads[2]), (500, true, heads[3]), (580, true, heads[4])];
    List<String> full(int i, Pay e) => [dmy(e.date), e.text, e.amount < 0 ? money(e.amount) : '', e.amount > 0 ? money(e.amount) : '', money(e.balance)];

    test('headings to the left, amounts to the right of their columns', () async {
      check(await plain(list, five(), full, headingLeft: [30, 90, 370, 440, 515]).read(), list);
    });

    for (final (name, date) in [
      ('01-11-2024', (DateTime d) => dmy(d, '-')),
      ('01.11.2024', (DateTime d) => dmy(d, '.')),
      ('01-Nov-2024', (DateTime d) => '${two(d.day)}-${months[d.month - 1]}-${d.year}'),
      ('01 Nov 24', (DateTime d) => '${two(d.day)} ${months[d.month - 1]} ${d.year % 100}'),
      ('Nov 01, 2024', (DateTime d) => '${months[d.month - 1]} ${two(d.day)}, ${d.year}'),
      ('01Nov2024', (DateTime d) => '${two(d.day)}${months[d.month - 1]}${d.year}'),
      ('2024-11-01', (DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}'),
    ]) {
      test('dates like $name, no headings', () async {
        check(await plain(list, five(), (i, e) => [date(e.date), ...full(i, e).skip(1)], headings: false).read(), list);
      });
    }

    for (final heads in [
      ['Txn Date', 'Description', 'Debit (Rs)', 'Credit (Rs)', 'Balance (Rs)'],
      ['Post Date', 'Transaction', 'Debits', 'Credits', 'Balance'],
      ['Transaction Date', 'Transaction Details', 'Withdrawals', 'Deposits', 'Running Balance'],
      ['Date', 'Remarks', 'DR', 'CR', 'Bal'],
    ]) {
      test('headings ${heads.join(' | ')}', () async {
        check(await plain(list, five(heads), full).read(), list);
      });
    }

    test('credit before debit, no headings', () async {
      final layout = await plain(
          list, five(), (i, e) => [dmy(e.date), e.text, e.amount > 0 ? money(e.amount) : '', e.amount < 0 ? money(e.amount) : '', money(e.balance)],
          headings: false).read();
      check(layout, list);
    });

    test('newest first', () async {
      final reversed = list.reversed.toList();
      check(await plain(reversed, five(), full).read(), reversed);
    });

    test('one amount column: the balance says which way', () async {
      const columns = [(30.0, false, 'Date'), (90.0, false, 'Narration'), (480.0, true, 'Amount'), (580.0, true, 'Balance')];
      check(await plain(list, columns, (i, e) => [dmy(e.date), e.text, money(e.amount), money(e.balance)]).read(), list, firstReviewed: true);
    });

    test('one amount column with Dr / Cr', () async {
      const columns = [(30.0, false, 'Date'), (90.0, false, 'Transaction Details'), (480.0, true, 'Amount'), (580.0, true, 'Balance')];
      check(await plain(list, columns, (i, e) => [dmy(e.date), e.text, '${money(e.amount)} ${e.amount > 0 ? 'Cr' : 'Dr'}', '${money(e.balance)} Cr']).read(), list);
    });

    test('a Dr / Cr column', () async {
      const columns = [(30.0, false, 'Date'), (90.0, false, 'Narration'), (400.0, false, 'Dr/Cr'), (490.0, true, 'Amount'), (580.0, true, 'Balance')];
      check(await plain(list, columns, (i, e) => [dmy(e.date), e.text, e.amount > 0 ? 'CR' : 'DR', money(e.amount), money(e.balance)]).read(), list);
    });

    test('card statement: no balance, only money back is marked', () async {
      const columns = [(30.0, false, 'Date'), (90.0, false, 'Transaction Description'), (560.0, true, 'Amount (Rs)')];
      check(await plain(list, columns, (i, e) => [dmy(e.date), e.text, '${money(e.amount)}${e.amount > 0 ? ' Cr' : ''}']).read(), list);
    });

    test('amounts without paise', () async {
      final whole = fit(payments(40, paise: false), 56);
      String n(double v) => money(v).split('.').first;
      check(await plain(whole, five(), (i, e) => [dmy(e.date), e.text, e.amount < 0 ? n(e.amount) : '', e.amount > 0 ? n(e.amount) : '', n(e.balance)]).read(), whole);
    });

    test('date printed once a day', () async {
      DateTime? last;
      final layout = await plain(list, five(), (i, e) {
        final show = e.date != last;
        last = e.date;
        return [show ? dmy(e.date) : '', ...full(i, e).skip(1)];
      }).read();
      check(layout, list);
    });

    test('serial number, value date and reference columns', () async {
      const columns = [
        (20.0, false, 'Sl No'), (50.0, false, 'Txn Date'), (100.0, false, 'Value Date'), (150.0, false, 'Description'),
        (395.0, true, 'Cheque No.'), (455.0, true, 'Debit'), (515.0, true, 'Credit'), (585.0, true, 'Balance'),
      ];
      final short = fit(list, 40);
      final layout = await plain(short, columns, (i, e) => ['${i + 1}', dmy(e.date), dmy(e.date), e.text, i % 3 == 0 ? '${111111 + i}' : '', ...full(i, e).skip(2)]).read();
      check(layout, short);
    });

    test('SBI: the year under the day and month, text below', () async {
      final c = Canvas();
      for (final (i, e) in list.indexed) {
        final y = 80.0 + (i % 18) * 36;
        if (i % 18 == 0) {
          c.page();
          for (final (x, t) in [(30.0, 'Txn Date'), (75.0, 'Value'), (120.0, 'Description'), (290.0, 'Ref No./Cheque'), (395.0, 'Debit'), (455.0, 'Credit'), (530.0, 'Balance')]) {
            c.left(x, 50, t);
          }
          c.left(75, 60, 'Date');
          c.left(290, 60, 'No.');
        }
        for (final x in [30.0, 75.0]) {
          c.left(x, y, '${e.date.day} ${months[e.date.month - 1]}');
          c.left(x, y + 9, '${e.date.year}');
        }
        for (final (k, t) in hardWrap(e.text, 28).indexed) {
          c.left(120, y + k * 9, t);
        }
        c.left(290, y, 'TRANSFER TO');
        c.left(290, y + 9, '4897690162095');
        c.right(e.amount < 0 ? 430 : 495, y, money(e.amount));
        c.right(580, y, money(e.balance));
      }
      check(await c.read(), list);
    });

    test('pages turned sideways', () async {
      // The text is turned with the page, so it only reads as a table when
      // the turn is undone: upside-down pages keep all rows apart.
      final layout = await plain(list, five(), full, rotate: p.PdfPageRotation.none).read();
      check(layout, list);
      final rects = [const PdfRect(10, 30, 20, 25)];
      expect(uprightRects(rects, PdfPageRotation.clockwise90, 800, 600).single, const PdfRect(25, 590, 30, 580));
      expect(uprightRects(rects, PdfPageRotation.clockwise180, 600, 800).single, const PdfRect(580, 775, 590, 770));
      expect(uprightRects(rects, PdfPageRotation.clockwise270, 800, 600).single, const PdfRect(770, 20, 775, 10));
    });

    test('payment app: name and reference lines under the date', () async {
      final c = Canvas();
      final app = [for (final e in list.take(40)) Pay(e.date, e.amount > 0 ? 'Received from ASHA' : 'Paid to 11 MART', e.amount, 0)];
      for (final (i, e) in app.indexed) {
        if (i % 12 == 0) {
          c.page();
          for (final (x, t) in [(30.0, 'Date'), (150.0, 'Transaction Details'), (400.0, 'Type'), (500.0, 'Amount')]) {
            c.left(x, 50, t);
          }
        }
        final y = 80.0 + (i % 12) * 55;
        c.left(30, y, '${months[e.date.month - 1]} ${two(e.date.day)}, ${e.date.year}');
        c.left(30, y + 12, '10:11 am');
        c.left(150, y, e.text);
        c.left(150, y + 12, 'Transaction ID T24010111111111');
        c.left(150, y + 24, 'UTR No. 400000000001');
        c.left(400, y, e.amount > 0 ? 'CREDIT' : 'DEBIT');
        c.left(500, y, 'Rs.${money(e.amount)}');
      }
      final layout = await c.read();
      check(layout, app, exactText: false);
      for (final (i, r) in layout.records.indexed) {
        expect(r['description'], '${app[i].text} Transaction ID T24010111111111 UTR No. 400000000001');
      }
    });

    test('a missing row is noticed', () async {
      final gap = [...list]..removeAt(20);
      final layout = await plain(gap, five(), full).read();
      expect(layout.records, hasLength(gap.length));
      expect(layout.balanceBreaks, 1);
      expect(layout.records[20]['needs_review'], isTrue);
    });
  });

  test('no statement in the file', () {
    expect(readStatementPages([]).records, isEmpty);
    expect(readStatementPages([(words: const [PageWord('Hello', left: 1, top: 1, width: 40, height: 14)], ocr: false)]).records, isEmpty);
  });
}
