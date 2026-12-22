import 'package:shared_preferences/shared_preferences.dart';
import '../../models/daily_progress.dart';

export '../../models/daily_progress.dart';

class DailyProgressStore {
  final _preferences = SharedPreferencesAsync();

  Future<DailyProgress> load(String uid) async {
    final parts = await _preferences.getString('dailyProgress.$uid');
    if (parts == null) return const DailyProgress(null, 0);
    final values = parts.split('|');
    return DailyProgress(values.first, int.tryParse(values.last) ?? 0);
  }

  Future<void> record(String uid, DateTime day) async {
    final current = await load(uid);
    final date = DailyProgress.dateKey(day);
    final lastDay = current.lastDay;
    if (lastDay != null && lastDay.compareTo(date) >= 0) return;
    final days = current.atRisk(day) ? current.days + 1 : 1;
    await _preferences.setString('dailyProgress.$uid', '$date|$days');
  }
}
