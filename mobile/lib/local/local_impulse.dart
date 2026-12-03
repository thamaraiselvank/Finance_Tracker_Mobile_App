/// Impulse Jail on the phone: wanted things wait before the user decides.
library;

import '../services/errors.dart';
import '../services/services.dart';
import 'local_db.dart';
import 'py_round.dart' show toMinor, fromMinor;
import 'validate.dart';

class LocalImpulseService implements ImpulseService {
  LocalImpulseService(this._db, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final LocalDb _db;
  final DateTime Function() _now;

  String _stamp(DateTime d) => d.toUtc().toIso8601String();

  Json _out(Map<String, Object?> r) {
    final release = DateTime.parse(r['release_at'] as String).toLocal();
    return {
      'id': r['id'],
      'name': r['name'],
      'amount': fromMinor(r['amount_minor'] as int),
      'note': r['note'],
      'hours': r['hours'],
      'jailed_at': DateTime.parse(r['jailed_at'] as String).toLocal(),
      'release_at': release,
      'status': r['status'],
      'decided_at': r['decided_at'] == null ? null : DateTime.parse(r['decided_at'] as String).toLocal(),
      'free': !release.isAfter(_now()),
    };
  }

  @override
  Future<List<Json>> list() async => [
        ..._db.query("SELECT * FROM impulse_items WHERE status = 'JAILED' ORDER BY release_at ASC").map(_out),
        ..._db.query("SELECT * FROM impulse_items WHERE status != 'JAILED' ORDER BY decided_at DESC, rowid DESC").map(_out),
      ];

  @override
  Future<Json> summary() async {
    final now = _now();
    final monthStart = _stamp(DateTime(now.year, now.month));
    final r = _db.queryOne('''
      SELECT COALESCE(SUM(status = 'JAILED'), 0) AS jailed,
             COALESCE(SUM(status = 'JAILED' AND release_at <= ?), 0) AS free,
             COALESCE(SUM(status = 'LET_GO'), 0) AS let_go,
             COALESCE(SUM(status = 'BOUGHT'), 0) AS bought,
             COALESCE(SUM(CASE WHEN status = 'LET_GO' THEN amount_minor END), 0) AS kept,
             COALESCE(SUM(CASE WHEN status = 'LET_GO' AND decided_at >= ? THEN amount_minor END), 0) AS kept_month
      FROM impulse_items''', [_stamp(now), monthStart])!;
    final best = _db.queryOne("SELECT name, amount_minor FROM impulse_items WHERE status = 'LET_GO' ORDER BY amount_minor DESC LIMIT 1");
    return {
      'jailed': r['jailed'],
      'free': r['free'],
      'let_go': r['let_go'],
      'bought': r['bought'],
      'kept': fromMinor(r['kept'] as int),
      'kept_this_month': fromMinor(r['kept_month'] as int),
      'best': best == null ? null : {'name': best['name'], 'amount': fromMinor(best['amount_minor'] as int)},
    };
  }

  @override
  Future<Json> jail(Json item) async {
    final name = readString(item, 'name', required: true)!.trim();
    if (name.isEmpty) throw const ServiceException('Please say what you want to buy.');
    final amount = readNumber(item, 'amount', required: true, gt: 0)!;
    final hours = readInt(item, 'hours', required: true, ge: 1, le: 720)!;
    final note = readString(item, 'note')?.trim();
    final now = _now();
    final id = newId();
    _db.execute('INSERT INTO impulse_items (id, name, amount_minor, note, hours, jailed_at, release_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [id, name, toMinor(amount), note == null || note.isEmpty ? null : note, hours, _stamp(now), _stamp(now.add(Duration(hours: hours)))]);
    return _out(_db.queryOne('SELECT * FROM impulse_items WHERE id = ?', [id])!);
  }

  @override
  Future<void> decide(String id, {required bool bought}) async {
    final row = _db.queryOne('SELECT status FROM impulse_items WHERE id = ?', [id]);
    if (row == null) throw const NotFoundException('Item not found');
    if (row['status'] != 'JAILED') throw const ServiceException('This one is already decided.');
    _db.execute('UPDATE impulse_items SET status = ?, decided_at = ? WHERE id = ?', [bought ? 'BOUGHT' : 'LET_GO', _stamp(_now()), id]);
  }

  @override
  Future<void> undo(String id) async {
    if (_db.queryOne('SELECT 1 FROM impulse_items WHERE id = ?', [id]) == null) throw const NotFoundException('Item not found');
    _db.execute("UPDATE impulse_items SET status = 'JAILED', decided_at = NULL WHERE id = ?", [id]);
  }

  @override
  Future<void> delete(String id) async => _db.execute('DELETE FROM impulse_items WHERE id = ?', [id]);
}
