import 'dart:async';

import 'package:flutter/services.dart';

import '../db.dart';
import '../models.dart';
import '../state.dart';

/// Syncs today's calorie & macro progress to the Android Home Screen Widget
/// and dispatches widget quick-action taps (Quick Snap / Quick Describe).
class WidgetService {
  WidgetService._();
  static final WidgetService instance = WidgetService._();

  static const _channel = MethodChannel('com.calosnap/app_info');

  final StreamController<String> _actionCtrl =
      StreamController<String>.broadcast();
  bool _listening = false;

  Stream<String> get actions => _actionCtrl.stream;

  void initListener() {
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction') {
        final act = call.arguments?.toString();
        if (act != null && act.isNotEmpty) {
          _actionCtrl.add(act);
        }
      }
    });
  }

  Future<String?> consumeInitialAction() async {
    initListener();
    try {
      return await _channel.invokeMethod<String>('consumeWidgetAction');
    } catch (_) {
      return null;
    }
  }

  Future<bool> pinToHomeScreen() async {
    try {
      return (await _channel.invokeMethod<bool>('pinWidget')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncToday(AppState state) async {
    try {
      final today = dayKey(DateTime.now());
      final list = await AppDatabase.instance.foodsForDay(today);
      final totals = Totals();
      for (final e in list) {
        totals.add(e);
      }
      await _channel.invokeMethod('updateWidget', {
        'date': today,
        'lang': state.languageCode,
        'eaten': totals.calories.round(),
        'goal': state.dailyGoal,
        'protein': totals.protein.round(),
        'carbs': totals.carbs.round(),
        'fat': totals.fat.round(),
      });
    } catch (_) {
      // Ignored in unit tests or non-Android platforms.
    }
  }
}
