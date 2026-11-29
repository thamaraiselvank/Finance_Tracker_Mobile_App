/// The sample file for importing transactions: the same columns as the web
/// app's template, as Excel or CSV. Made on the phone.
library;

import '../export/export_data.dart';
import '../export/export_files.dart';

/// Example rows start with this, so they can be left out when the filled-in
/// file is imported.
const templateExamplePrefix = 'Example:';

bool isTemplateExample(Object? description) => (description ?? '').toString().trimLeft().startsWith(templateExamplePrefix);

class _Sheet extends ExportTable {
  const _Sheet(this._title, {required super.columns, required super.rows}) : super(section: ExportSection.transactions);
  final String _title;
  @override
  String get title => _title;
}

const _columns = [
  ExportColumn('Date', CellKind.date, width: 14),
  ExportColumn('Description', CellKind.text, width: 36),
  ExportColumn('Amount', CellKind.money, width: 14),
  ExportColumn('Type', CellKind.text, width: 12),
  ExportColumn('Category', CellKind.text, width: 26),
];

const _examples = <List<Object?>>[
  ['2026-08-01', '$templateExamplePrefix Monthly salary', 80000, 'Income', 'Salary'],
  ['2026-08-02', '$templateExamplePrefix House rent', 20000, 'Expense', 'Housing & Rent'],
  ['2026-08-05', '$templateExamplePrefix Supermarket groceries', 4500.5, 'Expense', 'Food & Groceries'],
  ['2026-08-10', '$templateExamplePrefix Electricity bill', 1800, 'Expense', ''],
];

/// The template file. [categories] (name, type) are listed in the Excel
/// file's help sheet, so they can be copied.
ExportFile statementTemplate(ExportFormat format, {required String currency, List<Map<String, dynamic>> categories = const []}) {
  const sheet = _Sheet('Transactions', columns: _columns, rows: _examples);
  if (format == ExportFormat.csv) {
    return ExportFile('finverse-statement-template.csv', buildCsv(sheet), format.mimeType);
  }
  String names(String type) => [for (final c in categories) if (c['type'] == type) c['name']].join(', ');
  final help = _Sheet('How to fill', columns: const [
    ExportColumn('Column', CellKind.text, width: 20),
    ExportColumn('What to write', CellKind.text, width: 90),
  ], rows: [
    ['Date', 'Day first, for example 05/08/2026.'],
    ['Description', 'What it was for, or who you paid.'],
    ['Amount', 'Only the number, without a minus sign.'],
    ['Type', 'Income or Expense.'],
    ['Category', 'Can be left empty: Finverse suggests one.'],
    if (names('INCOME').isNotEmpty) ['Income categories', names('INCOME')],
    if (names('EXPENSE').isNotEmpty) ['Expense categories', names('EXPENSE')],
    ['Example rows', 'Write over them. Rows starting with "$templateExamplePrefix" start unticked when you import.'],
  ]);
  return ExportFile('finverse-statement-template.xlsx', buildXlsx([sheet, help], currency: currency), ExportFormat.xlsx.mimeType);
}
