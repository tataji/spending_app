import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

enum Direction { debit, credit }
const categories = [
  'Food & dining', 'Groceries', 'Shopping', 'Transport', 'Housing',
  'Utilities', 'Health', 'Entertainment', 'Subscriptions', 'Education',
  'Travel', 'Loans', 'Investments', 'Income', 'Refund', 'Transfer', 'Other',
];

String digest(String s) => sha256.convert(utf8.encode(s)).toString();
String dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String money(int p) => NumberFormat.currency(locale: 'en_IN', symbol: '₹',
  decimalDigits: p % 100 == 0 ? 0 : 2).format(p / 100);

String mask(String s) {
  final clean = s.replaceAll(RegExp(r'[\r\n\t]+'), ' ')
      .replaceAll(RegExp(r'\b[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}\b'), '[email]')
      .replaceAll(RegExp(r'\b\d{5,}\b'), '••••').trim();
  return clean.length > 180 ? clean.substring(0, 180) : clean;
}

int parsePaise(String s) {
  final normalized = s.trim();
  return _amount(normalized);
}
int _amount(String s) {
  final raw = s.replaceFirst(RegExp(r'^(?:INR|Rs\.?|₹)\s*', caseSensitive:false), '').trim();
  if (!RegExp(r'^[+-]?(?:\d+|\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})*,\d{3})(?:\.\d{1,2})?$').hasMatch(raw)) {
    throw const FormatException('Invalid INR amount');
  }
  final v = raw.replaceAll(',', '');
  final match = RegExp(r'^([+-]?)(\d{1,12})(?:\.(\d{1,2}))?$').firstMatch(v);
  if (match == null) throw const FormatException('Unrecognized INR amount');
  final p = int.parse(match[2]!) * 100 + int.parse((match[3] ?? '').padRight(2, '0'));
  return match[1] == '-' ? -p : p;
}
DateTime parseBankDate(String raw) {
  final s = raw.trim();
  for (final pattern in ['yyyy-MM-dd', 'dd/MM/yyyy', 'd/M/yyyy', 'dd-MM-yyyy', 'd-M-yyyy', 'dd MMM yyyy', 'dd-MMM-yyyy']) {
    try { return DateFormat(pattern, 'en_US').parseStrict(s); } catch (_) {}
  }
  throw const FormatException('Unsupported date');
}
String classify(String merchant, Direction direction) {
  final s = merchant.toLowerCase();
  if (direction == Direction.credit) {
    if (RegExp(r'refund|reversal').hasMatch(s)) return 'Refund';
    if (RegExp(r'salary|payroll|interest').hasMatch(s)) return 'Income';
    return 'Other';
  }
  final rules = <String, String>{
    'swiggy|zomato|restaurant|cafe|pizza|dining': 'Food & dining',
    'bigbasket|blinkit|zepto|grocery|groceries|dmart': 'Groceries',
    'amazon|flipkart|myntra|shopping': 'Shopping',
    'uber|ola cab|rapido|metro|fuel|petrol': 'Transport',
    'rent|housing': 'Housing', 'electricity|water bill|broadband|jio|airtel': 'Utilities',
    'pharmacy|hospital|clinic|medical': 'Health',
    'netflix|spotify|prime video|subscription|hotstar': 'Subscriptions',
    'cinema|movie|bookmyshow': 'Entertainment',
    'school|course|tuition': 'Education', 'flight|hotel|irctc': 'Travel',
    'emi|loan': 'Loans', 'mutual fund|sip|investment': 'Investments',
  };
  for (final e in rules.entries) {
    if (RegExp(e.key).hasMatch(s)) return e.value;
  }
  return 'Other';
}

class Transaction {
  final String id, merchant, category, source, account, sourceKey;
  final DateTime date;
  final int paise;
  final Direction direction;
  const Transaction({required this.id, required this.merchant, required this.category,
    required this.source, required this.account, required this.sourceKey,
    required this.date, required this.paise, required this.direction});
  factory Transaction.create({required String merchant, required DateTime date,
    required int paise, required Direction direction, required String source,
    required String account, required String identity, String? category}) {
    if (paise <= 0 || paise > 99999999999999) throw const FormatException('Invalid amount');
    final name = mask(merchant);
    if (name.isEmpty) throw const FormatException('Missing description');
    final key = digest('$source|$account|$identity');
    return Transaction(id: key, merchant: name, category: category ?? classify(name, direction),
      source: source, account: mask(account), sourceKey: key, date: date, paise: paise, direction: direction);
  }
  bool get isExpense => direction == Direction.debit && category != 'Transfer' && category != 'Investments';
  bool get isIncome => direction == Direction.credit && category == 'Income';
  bool get isRefund => direction == Direction.credit && category == 'Refund';
  bool possibleDuplicate(Transaction other) =>
      id != other.id && direction == other.direction && paise == other.paise &&
      date.difference(other.date).inHours.abs() <= 48 &&
      (account == other.account || source != other.source);
  Transaction withCategory(String c) => Transaction(id: id, merchant: merchant,
    category: c, source: source, account: account, sourceKey: sourceKey,
    date: date, paise: paise, direction: direction);
  Map<String, Object?> toMap() => {'id': id, 'merchant': merchant, 'category': category,
    'source': source, 'account': account, 'source_key': sourceKey, 'date': dateKey(date),
    'paise': paise, 'direction': direction.name};
  factory Transaction.fromMap(Map<String, Object?> m) => Transaction(
    id: m['id'] as String, merchant: m['merchant'] as String, category: m['category'] as String,
    source: m['source'] as String, account: m['account'] as String, sourceKey: m['source_key'] as String,
    date: DateTime.parse(m['date'] as String), paise: m['paise'] as int,
    direction: Direction.values.byName(m['direction'] as String));
}
