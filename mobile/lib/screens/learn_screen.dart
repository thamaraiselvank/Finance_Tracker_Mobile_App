import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../widgets/top_actions.dart';
import 'guide_screen.dart';

const _terms = [
  ('Asset', 'Something you own that has financial value, such as a bank balance, investment or property.'),
  ('Liability', 'Money you owe, such as a loan or credit-card balance.'),
  ('Net worth', 'The value of your assets minus the value of your liabilities.'),
  ('Allocation', 'How your assets are divided among types such as cash, funds or property.'),
  ('Cash flow', 'Money coming in compared with money going out during a period.'),
  ('Savings rate', 'The share of your income you keep after spending. (Income − expenses) ÷ income.'),
  ('Emergency fund', 'Easy-to-access savings for surprises – commonly 3 to 6 months of expenses.'),
  ('Budget', 'A spending limit you set for a category and month. It is a planning guide, not a bank restriction.'),
  ('Premium', 'The amount paid to keep an insurance policy active.'),
  ('Sum insured', 'The maximum cover stated for an insurance policy, subject to its terms.'),
  ('EMI', 'A fixed monthly loan payment that includes principal and interest.'),
  ('SIP', 'Investing a set amount at regular intervals. Returns are not guaranteed.'),
  ('CAGR', 'A smoothed yearly growth rate between a starting and ending value.'),
  ('XIRR', 'A yearly return estimate that accounts for investments made on different dates.'),
  ('SWP', 'Withdrawing a chosen amount from an investment regularly.'),
  ('FIRE', 'Financial Independence, Retire Early – planning based on expenses, savings and assumptions.'),
  ('Old vs new tax regime', 'India offers two ways to calculate income tax. The old one allows more deductions (80C, 80D…); the new one has lower rates but fewer deductions.'),
];

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final terms = _terms.where((t) => '${t.$1} ${t.$2}'.toLowerCase().contains(_query.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Learn')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Money basics, in plain language', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text("You don't need investing experience. Start with what you know and come back here whenever you need.",
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline)),
        const SizedBox(height: 16),
        if (AppConfig.isLocal)
          Card(
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('How Fin2Life works', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Every feature, with short steps'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openPage(context, const GuideScreen()),
            ),
          ),
        const SizedBox(height: 20),
        Text('Glossary', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        TextField(decoration: const InputDecoration(hintText: 'Search terms', prefixIcon: Icon(Icons.search), isDense: true), onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 8),
        for (final (term, def) in terms)
          ListTile(contentPadding: EdgeInsets.zero, title: Text(term, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(def)),
      ]),
    );
  }
}
