import 'dart:math' as math;
import 'transaction.dart';

class Period {
  final DateTime start, end;
  const Period(this.start, this.end);
  factory Period.month(DateTime now, [int offset = 0]) =>
    Period(DateTime(now.year, now.month + offset), DateTime(now.year, now.month + offset + 1));
  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);
  String get label => '${dateKey(start)} to ${dateKey(end.subtract(const Duration(days: 1)))}';
}

class Spending {
  final List<Transaction> rows;
  const Spending(this.rows);
  List<Transaction> between(Period p) => rows.where((t) => p.contains(t.date)).toList();
  int _sum(Iterable<Transaction> t) => t.fold(0, (a, b) => a + b.paise);
  int expense(Period p) => _sum(between(p).where((t) => t.isExpense));
  int income(Period p) => _sum(between(p).where((t) => t.isIncome));
  int refunds(Period p) => _sum(between(p).where((t) => t.isRefund));
  int otherCredits(Period p) => _sum(between(p).where((t) => t.direction == Direction.credit && !t.isIncome && !t.isRefund && t.category != 'Transfer'));
  int net(Period p) => income(p) + refunds(p) - expense(p);
  Map<String, int> grouped(Period p, {bool merchants = false}) {
    final map = <String, int>{};
    for (final t in between(p).where((t) => t.isExpense)) {
      final k = merchants ? t.merchant : t.category;
      map.update(k, (v) => v + t.paise, ifAbsent: () => t.paise);
    }
    final sorted = map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }
  List<Transaction> anomalies(Period p) {
    // Compare against the prior 90 days; do not score without adequate history.
    final history = rows.where((t) => t.isExpense && t.date.isBefore(p.start) &&
      !t.date.isBefore(p.start.subtract(const Duration(days: 90)))).map((t) => t.paise).toList()..sort();
    if (history.length < 10) return [];
    final median = history[history.length ~/ 2];
    return between(p).where((t) => t.isExpense && t.paise > math.max(median * 4, 500000)).toList();
  }
  Map<String, int> recurring() {
    final grouped = <String, List<Transaction>>{};
    for (final t in rows.where((r) => r.isExpense)) {
      grouped.putIfAbsent(t.merchant.toLowerCase(), () => []).add(t);
    }
    final result = <String, int>{};
    for (final list in grouped.values) {
      list.sort((a,b) => a.date.compareTo(b.date));
      if (list.length < 3) continue;
      final a = list[list.length - 3], b = list[list.length - 2], c = list.last;
      final gap1 = b.date.difference(a.date).inDays, gap2 = c.date.difference(b.date).inDays;
      if (gap1 >= 25 && gap1 <= 35 && gap2 >= 25 && gap2 <= 35 &&
          (a.paise - c.paise).abs() <= c.paise * .1 && (b.paise - c.paise).abs() <= c.paise * .1) {
        result[c.merchant] = c.paise;
      }
    }
    return result;
  }
  int? forecast(DateTime now) {
    final previous = Period.month(now, -1);
    if (!rows.any((r) => previous.contains(r.date))) return null;
    final actual = expense(Period.month(now));
    final days = DateTime(now.year, now.month + 1, 0).day;
    final runRate = actual / now.day * days;
    return math.max(actual, ((runRate + expense(previous)) / 2).round());
  }
}
