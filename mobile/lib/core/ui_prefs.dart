import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'format.dart';
import 'month_math.dart';
import 'wrapped.dart';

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

  /// One-time things the user has finished or closed (Get started steps,
  /// tips). Kept apart from [seen], which only keeps the latest stories.
  Set<String> done = {};
  static const _doneKey = 'finverse_done_tips';

  /// Days in a row the app was opened.
  int streak = 1;

  /// Hours the user works in a week, for "hours of work" prices.
  double workHours = 48;
  static const _workKey = 'finverse_work_hours';

  /// Show the month's limit as a game health bar on Home (Budget HP).
  bool hpLook = true;
  static const _hpKey = 'finverse_hp_look';

  /// When the limit comes from income: true keeps the savings target aside
  /// (income − savings %); false uses the whole income, for people whose
  /// savings already go out as bills (gold chit, RD, SIP).
  bool keepSavingsAside = true;
  static const _asideKey = 'finverse_keep_savings_aside';

  Future<void> setKeepSavingsAside(bool value) async {
    keepSavingsAside = value;
    notifyListeners();
    await _storage.write(key: _asideKey, value: value.toString());
  }

  Future<void> setHpLook(bool value) async {
    hpLook = value;
    notifyListeners();
    await _storage.write(key: _hpKey, value: value.toString());
  }

  Future<void> setWorkHours(double value) async {
    workHours = value;
    notifyListeners();
    await _storage.write(key: _workKey, value: value.toString());
  }

  Future<void> init() async {
    try {
      spendLimit = double.tryParse(await _storage.read(key: _limitKey) ?? '');
      final hours = double.tryParse(await _storage.read(key: _workKey) ?? '');
      if (hours != null && hours > 0) workHours = hours;
      hpLook = await _storage.read(key: _hpKey) != 'false';
      keepSavingsAside = await _storage.read(key: _asideKey) != 'false';
      final saved = await _storage.read(key: _challengeKey);
      final stories = await _storage.read(key: _seenKey);
      if (stories != null) seen = {...(jsonDecode(stories) as List).cast<String>()};
      final tips = await _storage.read(key: _doneKey);
      if (tips != null) done = {...(jsonDecode(tips) as List).cast<String>()};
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

  Future<void> markDone(String id) async {
    if (!done.add(id)) return;
    notifyListeners();
    try {
      await _storage.write(key: _doneKey, value: jsonEncode(done.toList()));
    } catch (_) {
      // Shown again next time; nothing is lost.
    }
  }

  /// Shows Get started and the one-time hints again.
  Future<void> resetTips() async {
    done = {};
    notifyListeners();
    try {
      await _storage.delete(key: _doneKey);
    } catch (_) {
      // Nothing to clear.
    }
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

/// Pay for one hour of work, from the profile's income and the hours
/// setting. Null when income is not known. Call from build methods.
double? hourlyPayOf(BuildContext context) => hourlyPay(
      monthlyIncome: toDouble(context.watch<AppState>().user?['monthly_income']),
      hoursPerWeek: context.watch<UiPrefs?>()?.workHours ?? 48,
    );

/// The month's spending limit: the user's own amount, else their income
/// (less the savings target, unless they chose to use all of it).
double? limitFrom(UiPrefs? prefs, Map<String, dynamic>? user) =>
    prefs?.spendLimit ??
    suggestedLimit(
      monthlyIncome: toDouble(user?['monthly_income']),
      targetSavingsRate: prefs?.keepSavingsAside == false ? 0 : toDouble(user?['target_savings_rate']),
    );
