import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'month_math.dart';

/// Small choices that belong to this phone: the monthly spending limit and
/// the challenge picked in the month story.
class UiPrefs extends ChangeNotifier {
  static const _limitKey = 'finverse_spend_limit';
  static const _challengeKey = 'finverse_challenge';
  static const _seenKey = 'finverse_seen_stories';
  static const _streakKey = 'finverse_streak';
  final _storage = const FlutterSecureStorage();

  /// What the user wants to spend in a month, bills included. Null: use the
  /// suggestion from their income.
  double? spendLimit;
  Challenge? challenge;

  /// Stories already opened (their ids change when there is something new).
  Set<String> seen = {};

  /// Days in a row the app was opened.
  int streak = 1;

  Future<void> init() async {
    try {
      spendLimit = double.tryParse(await _storage.read(key: _limitKey) ?? '');
      final saved = await _storage.read(key: _challengeKey);
      final stories = await _storage.read(key: _seenKey);
      if (stories != null) seen = {...(jsonDecode(stories) as List).cast<String>()};
      await _countDay();
      if (saved != null) challenge = Challenge.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (_) {
      // Unreadable choices are simply not used.
    }
    notifyListeners();
  }

  Future<void> setSpendLimit(double? value) async {
    spendLimit = value;
    notifyListeners();
    value == null ? await _storage.delete(key: _limitKey) : await _storage.write(key: _limitKey, value: value.toString());
  }

  Future<void> setChallenge(Challenge? value) async {
    challenge = value;
    notifyListeners();
    value == null ? await _storage.delete(key: _challengeKey) : await _storage.write(key: _challengeKey, value: jsonEncode(value.toJson()));
  }

  /// Saved as "2026-11-29|5".
  Future<void> _countDay() async {
    final parts = (await _storage.read(key: _streakKey) ?? '').split('|');
    final today = DateTime.now();
    streak = nextStreak(last: DateTime.tryParse(parts.first), streak: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0, today: today);
    await _storage.write(key: _streakKey, value: '${apiDate(today)}|$streak');
  }

  Future<void> markSeen(String id) async {
    if (!seen.add(id)) return;
    // Only the latest matter: old ids never come back.
    if (seen.length > 40) seen = {...seen.skip(seen.length - 40)};
    notifyListeners();
    try {
      await _storage.write(key: _seenKey, value: jsonEncode(seen.toList()));
    } catch (_) {
      // The ring shows as new again next time; nothing is lost.
    }
  }
}
