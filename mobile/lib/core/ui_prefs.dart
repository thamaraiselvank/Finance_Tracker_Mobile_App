import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import 'month_math.dart';

/// Small choices that belong to this phone: the monthly spending limit and
/// the challenge picked in the month story.
class UiPrefs extends ChangeNotifier {
  static const _limitKey = 'finverse_spend_limit';
  static const _challengeKey = 'finverse_challenge';
  final _storage = const FlutterSecureStorage();

  /// What the user wants to spend in a month, bills included. Null: use the
  /// suggestion from their income.
  double? spendLimit;
  Challenge? challenge;

  Future<void> init() async {
    try {
      spendLimit = double.tryParse(await _storage.read(key: _limitKey) ?? '');
      final saved = await _storage.read(key: _challengeKey);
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
}
