import 'package:material_ui/material_ui.dart';

import '../core/pro.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/transaction_tile.dart' show parseHexColor;

/// Added by the user (the built-in ones have fixed ids).
bool isCustomCategory(Json c) => c['is_system'] != true;
bool isCustomSubcategory(Json s) => !s['id'].toString().startsWith('00000000-');

/// Shown when making a category; any other emoji can be typed.
const _emojis = ['🍔', '☕', '🛒', '🍕', '🚗', '⛽', '🚌', '🏠', '💡', '📱', '🎬', '✈️', '🎁', '💊', '📚', '👕', '💇', '🐶', '👶', '🏋️', '🎮', '💰', '💼', '📈', '🪙', '🧾', '🙏', '❤️'];

/// Categories to offer when choosing: hidden ones are left out, except
/// [keep] (the one already chosen), so an old payment still shows its own.
List<Json> pickable(Iterable<Json> categories, {Object? keep}) =>
    categories.where((c) => c['is_hidden'] != true || (keep != null && c['id'].toString() == keep.toString())).toList();

/// "🍔 Food" (or just the name when it has no emoji).
String categoryLabel(Json c) => [if (c['emoji'] case final String e) e, c['name'].toString()].join(' ');

const _colours = ['#0B7A68', '#2F66C4', '#E0674E', '#E8A317', '#8A63C9', '#0E7490', '#C2478A', '#5E7A3A', '#7A5A3A', '#64748B'];

/// Asks for a new category and saves it. Returns its id, or null. Free users
/// are told when they reach their limit.
Future<String?> newCategory(BuildContext context, {required String type, required List<Json> categories}) async {
  final mine = categories.where(isCustomCategory).length;
  if (!await checkFreeLimit(context, current: mine, limit: FreeLimits.customCategories, what: 'custom categories')) return null;
  if (!context.mounted) return null;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _CategorySheet(type: type),
  );
}

/// The same for a subcategory of [category].
Future<String?> newSubcategory(BuildContext context, Json category) async {
  final mine = ((category['subcategories'] as List?) ?? const []).where((s) => isCustomSubcategory(Map<String, dynamic>.from(s as Map))).length;
  if (!await checkFreeLimit(context, current: mine, limit: FreeLimits.customSubcategories, what: 'custom subcategories in one category')) return null;
  if (!context.mounted) return null;
  return _askName(
    context,
    title: 'New subcategory in ${category['name']}',
    label: 'Subcategory name',
    save: (name) => context.services.categories.createSubcategory(category['id'] as String, name),
  );
}

/// A small sheet with one name. [save] runs when it is confirmed; its result
/// is returned, and a problem is shown under the field.
Future<String?> _askName(BuildContext context, {required String title, required String label, String initial = '', required Future<String> Function(String) save}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _NameSheet(title: title, label: label, initial: initial, save: save),
    );

class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.title, required this.label, required this.initial, required this.save});
  final String title, label, initial;
  final Future<String> Function(String) save;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _name = TextEditingController(text: widget.initial);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final id = await widget.save(_name.text);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _SheetBody(title: widget.title, children: [
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: widget.label, errorText: _error, errorMaxLines: 3),
          onSubmitted: (_) => _busy ? null : _save(),
        ),
        SaveButton(busy: _busy, onPressed: _save),
      ]);
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: figure(24, color: Look.of(context).ink)),
          const SizedBox(height: 16),
          ...children,
        ]),
      );
}

/// New category, or a change to one ([existing]).
class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.type, this.existing});
  final String type;
  final Json? existing;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final _name = TextEditingController(text: widget.existing?['name'] as String? ?? '');
  late String _type = widget.type;
  late String _colour = widget.existing?['color'] as String? ?? _colours.first;
  late String? _emoji = widget.existing?['emoji'] as String?;
  late final _typed = TextEditingController(text: _emojis.contains(_emoji) ? '' : _emoji ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final service = context.services.categories;
      final String id;
      if (widget.existing == null) {
        id = await service.create(name: _name.text, type: _type, color: _colour, emoji: _emoji);
      } else {
        id = widget.existing!['id'] as String;
        await service.update(id, name: _name.text, color: _colour, emoji: _emoji);
      }
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _SheetBody(title: widget.existing == null ? 'New category' : 'Edit category', children: [
        if (widget.existing == null) ...[
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 'EXPENSE', label: Text('Spending')), ButtonSegment(value: 'INCOME', label: Text('Income'))],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _name,
          autofocus: widget.existing == null,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: 'Category name', errorText: _error, errorMaxLines: 3),
        ),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, hex) in _colours.indexed)
            Pressable(
              label: 'Colour ${i + 1}${hex == _colour ? ', chosen' : ''}',
              onTap: () => setState(() => _colour = hex),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: parseHexColor(hex, AppColors.brand),
                  shape: BoxShape.circle,
                  border: hex == _colour ? Border.all(color: Look.of(context).ink, width: 3) : null,
                ),
                child: hex == _colour ? const Icon(Icons.check, color: Colors.white) : null,
              ),
            ),
        ]),
        const SizedBox(height: 18),
        Text('Emoji (optional)', style: TextStyle(fontWeight: FontWeight.w700, color: Look.of(context).ink)),
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (final e in _emojis)
            Pressable(
              label: '$e${e == _emoji ? ', chosen' : ''}',
              onTap: () => setState(() {
                _emoji = e == _emoji ? null : e;
                _typed.clear();
              }),
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: e == _emoji ? parseHexColor(_colour, AppColors.brand).withValues(alpha: 0.2) : null,
                  borderRadius: BorderRadius.circular(12),
                  border: e == _emoji ? Border.all(color: parseHexColor(_colour, AppColors.brand), width: 2) : null,
                ),
                child: Text(e, style: const TextStyle(fontSize: 22)),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: _typed,
          decoration: const InputDecoration(labelText: 'Or type any emoji', hintText: 'Use your keyboard’s emoji button'),
          onChanged: (v) => setState(() => _emoji = v.trim().isEmpty ? null : v.trim()),
        ),
        const SizedBox(height: 8),
        SaveButton(busy: _busy, onPressed: _save, label: widget.existing == null ? 'Add category' : 'Save'),
      ]);
}

/// All categories: add your own, and subcategories under any of them.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _view = GlobalKey<AsyncViewState<List<Json>>>();
  String _type = 'EXPENSE';
  String? _open;
  List<Json> _all = const [];

  Future<void> _reload() async => _view.currentState?.reload();

  Future<void> _add() async {
    final id = await newCategory(context, type: _type, categories: _all);
    if (id == null || !mounted) return;
    setState(() => _open = id);
    await _reload();
    final added = _all.where((c) => c['id'] == id).firstOrNull;
    if (added != null && mounted) setState(() => _type = added['type'] as String);
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) context.showSnack(e.toString(), error: true);
    }
    if (mounted) await _reload();
  }

  Future<void> _delete(Json c) async {
    final service = context.services.categories;
    final used = await service.usage(c['id'] as String);
    if (!mounted) return;
    final other = c['type'] == 'INCOME' ? 'Other Income' : 'Other Expenses';
    final ok = await confirmDialog(
      context,
      title: 'Delete "${c['name']}"?',
      message: used == 0
          ? 'Nothing uses it. Its subcategories are deleted too.'
          : '$used payment${used == 1 ? ' moves' : 's move'} to $other. Its subcategories and budget are deleted.',
    );
    if (ok && mounted) await _run(() => service.delete(c['id'] as String));
  }

  Future<void> _subMenu(Json c, Json sub) async {
    final service = context.services.categories;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(sub['name'].toString(), style: figure(22, color: Look.of(ctx).ink))),
          ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Rename'), onTap: () => Navigator.pop(ctx, 'rename')),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Delete'),
            subtitle: const Text('Payments keep their category'),
            onTap: () => Navigator.pop(ctx, 'delete'),
          ),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'delete') return _run(() => service.deleteSubcategory(sub['id'] as String));
    final done = await _askName(
      context,
      title: 'Rename',
      label: 'Subcategory name',
      initial: sub['name'].toString(),
      save: (name) async {
        await service.renameSubcategory(sub['id'] as String, name);
        return sub['id'] as String;
      },
    );
    if (done != null && mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final pro = context.isPro;
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton.extended(heroTag: null, onPressed: _add, icon: const Icon(Icons.add), label: const Text('Category')),
      body: AsyncView<List<Json>>(
        key: _view,
        load: () async => _all = await context.services.categories.list(),
        builder: (context, all, _) {
          final shown = all.where((c) => c['type'] == _type).toList();
          final mine = shown.where(isCustomCategory).toList(), builtIn = shown.where((c) => !isCustomCategory(c)).toList();
          final total = all.where(isCustomCategory).length;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: 'EXPENSE', label: Text('Spending')), ButtonSegment(value: 'INCOME', label: Text('Income'))],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 10),
            Text(
              pro
                  ? 'Add as many categories and subcategories as you like.'
                  : '$total of ${FreeLimits.customCategories} custom categories used. Up to ${FreeLimits.customSubcategories} subcategories of your own in each. Pro has no limits.',
              style: TextStyle(color: look.mute, fontSize: 13),
            ),
            const SectionHeader('Yours'),
            if (mine.isEmpty) Block(child: Text('None yet. Tap Category to add one.', style: TextStyle(color: look.mute))),
            for (final c in mine) _tile(c, look),
            SectionHeader(
              'Built in',
              trailing: builtIn.isEmpty
                  ? null
                  : TextButton(
                      onPressed: () => _run(() => context.services.categories.setBuiltInHidden(_type, !builtIn.every((c) => c['is_hidden'] == true))),
                      child: Text(builtIn.every((c) => c['is_hidden'] == true) ? 'Show all' : 'Hide all'),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Don’t need some of these? Tap the eye to hide them. Hidden categories are left out when you pick one; payments that already use them keep them.',
                style: TextStyle(color: look.mute, fontSize: 13),
              ),
            ),
            for (final c in builtIn) _tile(c, look),
          ]);
        },
      ),
    );
  }

  Widget _tile(Json c, Look look) {
    final open = _open == c['id'];
    final custom = isCustomCategory(c);
    final hidden = c['is_hidden'] == true;
    final subs = ((c['subcategories'] as List?) ?? const []).map((s) => Map<String, dynamic>.from(s as Map)).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Block(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Pressable(
                label: '${c['name']}, ${subs.length} subcategories',
                onTap: () => setState(() => _open = open ? null : c['id'] as String),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(children: [
                    if (c['emoji'] case final String e)
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: parseHexColor(c['color'] as String?, AppColors.brand).withValues(alpha: 0.18), shape: BoxShape.circle),
                        child: Text(e, style: const TextStyle(fontSize: 18)),
                      )
                    else
                      Container(width: 16, height: 16, decoration: BoxDecoration(color: parseHexColor(c['color'] as String?, AppColors.brand), shape: BoxShape.circle)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(c['name'].toString(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: hidden ? look.mute : null,
                            decoration: hidden ? TextDecoration.lineThrough : null,
                          )),
                    ),
                    if (hidden) Padding(padding: const EdgeInsets.only(right: 8), child: Text('Hidden', style: TextStyle(color: look.mute, fontSize: 13))),
                    Text('${subs.length}', style: TextStyle(color: look.mute)),
                    Icon(open ? Icons.expand_less : Icons.expand_more, color: look.mute),
                  ]),
                ),
              ),
            ),
            if (!custom)
              IconButton(
                tooltip: hidden ? 'Show ${c['name']}' : 'Hide ${c['name']}',
                onPressed: () => _run(() => context.services.categories.setHidden(c['id'] as String, !hidden)),
                icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: look.mute),
              ),
            if (custom)
              PopupMenuButton<String>(
                tooltip: 'Change ${c['name']}',
                onSelected: (v) async {
                  if (v == 'delete') return _delete(c);
                  final done = await showModalBottomSheet<String>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (_) => _CategorySheet(type: c['type'] as String, existing: c),
                  );
                  if (done != null && mounted) await _reload();
                },
                itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'delete', child: Text('Delete'))],
              ),
          ]),
          if (open)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, right: 8),
              child: Wrap(spacing: 8, runSpacing: 2, children: [
                for (final s in subs)
                  isCustomSubcategory(s)
                      ? ActionChip(label: Text(s['name'].toString()), avatar: Icon(Icons.edit_outlined, size: 16, color: look.ink), onPressed: () => _subMenu(c, s))
                      : Chip(label: Text(s['name'].toString())),
                ActionChip(
                  backgroundColor: Look.sun,
                  avatar: const Icon(Icons.add, size: 18, color: Look.onSun),
                  label: const Text('Subcategory', style: TextStyle(color: Look.onSun)),
                  onPressed: () async {
                    if (await newSubcategory(context, c) != null && mounted) await _reload();
                  },
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
