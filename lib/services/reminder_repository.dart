import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/reminder.dart';

class ReminderRepository extends ChangeNotifier {
  ReminderRepository._();
  static final ReminderRepository instance = ReminderRepository._();

  final List<Reminder> _items = [];
  int _nextId = 1;

  List<Reminder> get reminders {
    final copy = [..._items]
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return List.unmodifiable(copy);
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _nextId = prefs.getInt('next_id') ?? 1;
    final raw = prefs.getString('reminders_json');
    _items.clear();
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      for (final e in list) {
        _items.add(Reminder.fromJson(e as Map<String, dynamic>));
      }
    }
    notifyListeners();
  }

  Future<Reminder> add({
    required String title,
    required String description,
    required DateTime scheduledAt,
  }) async {
    final r = Reminder(
      id: _nextId++,
      title: title.trim(),
      description: description.trim(),
      scheduledAt: scheduledAt,
    );
    _items.add(r);
    await _persist();
    notifyListeners();
    return r;
  }

  Future<void> delete(int id) async {
    _items.removeWhere((e) => e.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('next_id', _nextId);
    await prefs.setString(
      'reminders_json',
      jsonEncode(_items.map((e) => e.toJson()).toList()),
    );
  }
}
