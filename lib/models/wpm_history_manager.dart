import 'package:shared_preferences/shared_preferences.dart';

class WPMHistoryManager {
  static const String _wpmHistoryKey = 'wpm_history';
  static const int _maxHistorySize = 10;

  static Future<List<int>> getWPMHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyStrings = prefs.getStringList(_wpmHistoryKey) ?? [];
    return historyStrings.map((s) => int.parse(s)).toList();
  }

  static Future<void> addWPMResult(int wpm) async {
    final prefs = await SharedPreferences.getInstance();
    List<int> history = await getWPMHistory();
    history.add(wpm);
    if (history.length > _maxHistorySize) {
      history = history.sublist(history.length - _maxHistorySize);
    }
    final historyStrings = history.map((wpm) => wpm.toString()).toList();
    await prefs.setStringList(_wpmHistoryKey, historyStrings);
  }

  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_wpmHistoryKey);
  }
}