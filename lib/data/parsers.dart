import 'dart:convert';
import 'package:csv/csv.dart';
import '../domain/transaction.dart';

class ImportBatch {
  final List<Transaction> rows;
  final List<String> warnings;
  const ImportBatch(this.rows, this.warnings);
}

// CSV supports explicit debit/credit columns or amount plus direction.
ImportBatch parseCsv(String text, String account) {
  final raw = text.replaceFirst('\uFEFF', '').replaceAll('\r\n', '\n');
  final data = const CsvToListConverter(shouldParseNumbers: false, eol: '\n').convert(raw);
  if (data.length < 2) throw const FormatException('CSV needs a header and transaction rows.');
  String key(dynamic s) => s.toString().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  final header = data.first.map(key).toList();
  int col(List<String> names) => header.indexWhere(names.contains);
  final date = col(['date', 'transactiondate', 'txndate', 'valuedate']);
  final merchant = col(['description', 'narration', 'particulars', 'merchant', 'details', 'transactiondescription']);
  final debit = col(['debit', 'withdrawal', 'withdrawalamt', 'debitamount', 'withdrawalamount', 'dr']);
  final credit = col(['credit', 'deposit', 'depositamt', 'creditamount', 'depositamount', 'cr']);
  final amount = col(['amount', 'transactionamount']);
  final dir = col(['direction', 'type', 'drcr', 'transactiontype']);
  final ref = col(['reference', 'transactionid', 'refno', 'utr', 'referencenumber']);
  if (date < 0 || merchant < 0 || ((debit < 0 || credit < 0) && (amount < 0 || dir < 0))) {
    throw const FormatException('Use Date,Description,Debit,Credit,Reference or Date,Description,Amount,Direction.');
  }
  final rows = <Transaction>[], warnings = <String>[];
  final occurrences = <String, int>{};
  for (var i = 1; i < data.length; i++) {
    final r = data[i];
    String get(int x) => x < 0 || x >= r.length ? '' : r[x].toString().trim();
    if (r.every((v) => v.toString().trim().isEmpty)) continue;
    try {
      final day = parseBankDate(get(date));
      final String description = get(merchant);
      int value;
      Direction direction;
      if (debit >= 0 && credit >= 0) {
        final d = get(debit).isEmpty || get(debit) == '-' ? 0 : parsePaise(get(debit));
        final c = get(credit).isEmpty || get(credit) == '-' ? 0 : parsePaise(get(credit));
        if (d < 0 || c < 0 || (d > 0) == (c > 0)) throw const FormatException('Ambiguous debit/credit');
        value = d > 0 ? d : c; direction = d > 0 ? Direction.debit : Direction.credit;
      } else {
        value = parsePaise(get(amount));
        final type = get(dir).toLowerCase();
        if (['dr','debit','withdrawal'].contains(type)) { direction = Direction.debit; }
        else if (['cr','credit','deposit'].contains(type)) { direction = Direction.credit; }
        else { throw const FormatException('Unknown direction'); }
      }
      final signature = '${dateKey(day)}|${description.toLowerCase()}|$value|${direction.name}|${get(ref)}';
      final sequence = occurrences.update(signature, (n) => n + 1, ifAbsent: () => 1);
      rows.add(Transaction.create(merchant: description, date: day, paise: value,
        direction: direction, source: 'statement', account: account,
        identity: '$signature|$sequence'));
    } catch (_) {
      warnings.add('CSV row ${i + 1}: unsupported date, amount, or direction; not imported.');
    }
  }
  return ImportBatch(rows, warnings);
}

// Strict PDF/text format: date, description, a single INR amount, explicit DR/CR.
// Never guess table columns or use a running balance as a transaction amount.
ImportBatch parseStatementText(String text, String account) {
  final rows = <Transaction>[], warnings = <String>[];
  final seen = <String,int>{};
  final pattern = RegExp(r'^\s*(\d{4}-\d{2}-\d{2}|\d{1,2}[/\-]\d{1,2}[/\-]\d{4})\s+(.+?)\s+(?:INR\s*|Rs\.?\s*|₹\s*)?([\d,]+(?:\.\d{1,2})?)\s+(DR|CR|DEBIT|CREDIT)\s*$', caseSensitive:false);
  final fallback = RegExp(r'^\s*(\d{4}-\d{2}-\d{2}|\d{1,2}[/\-]\d{1,2}[/\-]\d{4})\b');
  final lines = const LineSplitter().convert(text);
  for (var i=0;i<lines.length;i++) {
    final line = lines[i];
    final m = pattern.firstMatch(line);
    if (m == null) { if (fallback.hasMatch(line)) warnings.add('Line ${i+1}: ambiguous or unsupported layout.'); continue; }
    try {
      final direction = ['DR','DEBIT'].contains(m[4]) ? Direction.debit : Direction.credit;
      final signature = line.trim().replaceAll(RegExp(r'\s+'), ' ');
      final n = seen.update(signature,(v)=>v+1,ifAbsent:()=>1);
      rows.add(Transaction.create(merchant:m[2]!, date:parseBankDate(m[1]!),
        paise:parsePaise(m[3]!), direction:direction, source:'statement',
        account:account,identity:'$signature|$n'));
    } catch (_) { warnings.add('Line ${i+1}: invalid record.'); }
  }
  if (rows.isEmpty) warnings.add('No explicit debit/credit lines recognized. Export CSV from your bank or enter transactions manually.');
  return ImportBatch(rows,warnings);
}

Transaction? parseFinancialEmail({required String body, required String subject,
  required String id, required DateTime received, required String account}) {
  // Conservative notification-only pattern. Never ingest OTPs, failed or declined alerts.
  final text = '$subject $body'.replaceAll(RegExp(r'\s+'), ' ');
  if (RegExp(r'\b(otp|one.time password|declined|failed|unsuccessful|requested|due|pending|available limit|statement available)\b',caseSensitive:false).hasMatch(text)) return null;
  final amounts = RegExp(r'(?:INR|Rs\.?|₹)\s*([\d,]+(?:\.\d{1,2})?)',caseSensitive:false);
  final matches = amounts.allMatches(text).toList();
  // Multiple monetary values are ambiguous (e.g. balance + amount) so require review via manual entry.
  if (matches.length != 1) return null;
  final debit = RegExp(r'\b(debited|spent|paid|withdrawn)\b',caseSensitive:false).hasMatch(text);
  final credit = RegExp(r'\b(credited|received|refunded)\b',caseSensitive:false).hasMatch(text);
  if (debit == credit) return null;
  final d = debit ? Direction.debit : Direction.credit;
  final merchant = RegExp(r'\b(?:at|to|from)\s+([a-z][a-z0-9 &_.-]{1,55}?)(?=\s+(?:on|via|ref|upi|using|on\b)|[\r\n;]|$)',caseSensitive:false).firstMatch(text);
  // Receipt timestamp is provisional; user confirms date and merchant in preview.
  try {
    return Transaction.create(merchant:merchant?[1] ?? subject, date:DateTime(received.year,received.month,received.day),
      paise:parsePaise(matches.single[1]!),direction:d,source:'gmail',account:account,identity:id);
  } catch (_) { return null; }
}
