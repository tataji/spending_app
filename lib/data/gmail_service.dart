import 'dart:async';
import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'parsers.dart';
import '../domain/transaction.dart';

String gmailErrorMessage(Object error) {
  if (error is GoogleSignInException) {
    if (error.code == GoogleSignInExceptionCode.clientConfigurationError) {
      return 'Check GOOGLE_SERVER_CLIENT_ID (Web OAuth ID), Android package and signing SHA-1.';
    }
    if (error.code == GoogleSignInExceptionCode.canceled) {
      return 'Google sign-in or consent was canceled. If no prompt appeared, check Android OAuth setup.';
    }
    return 'Google sign-in failed (${error.code.name}).';
  }
  if (error is FormatException && error.message.startsWith('Enter one exact')) {
    return error.message;
  }
  if (error is TimeoutException || error is http.ClientException) {
    return 'Could not reach Gmail. Check your connection and retry.';
  }
  if (error is GmailRequestException) {
    return switch (error.status) {
      401 => 'Gmail authorization expired. Reconnect your Google account.',
      403 =>
        'Gmail denied access. Check Gmail API enablement, test users and read-only consent.',
      429 => 'Gmail request limit reached. Try again later.',
      _ => 'Gmail request failed (${error.status}).',
    };
  }
  return 'Gmail sync failed unexpectedly. Please retry.';
}

class GmailRequestException implements Exception {
  final int status;
  const GmailRequestException(this.status);
}

class GmailService {
  static const scopes = ['https://www.googleapis.com/auth/gmail.readonly'];
  bool _initialized = false;
  Future<void> _init() async {
    if (_initialized) return;
    const clientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
    const serverId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    await GoogleSignIn.instance.initialize(
      clientId: clientId.isEmpty ? null : clientId,
      serverClientId: serverId.isEmpty ? null : serverId,
    );
    _initialized = true;
  }

  Future<void> disconnect() async {
    await _init();
    await GoogleSignIn.instance.disconnect();
  }

  String _decode(String s) {
    try {
      return utf8.decode(
        base64Url.decode(base64Url.normalize(s)),
        allowMalformed: true,
      );
    } catch (_) {
      return '';
    }
  }

  String _plain(Map payload) {
    if (payload['mimeType'] == 'text/plain') {
      final body = payload['body'];
      return body is Map && body['data'] is String
          ? _decode(body['data'] as String)
          : '';
    }
    final parts = payload['parts'];
    if (parts is List) {
      return parts
          .whereType<Map>()
          .map(_plain)
          .where((s) => s.isNotEmpty)
          .join('\n');
    }
    return '';
  }

  Future<ImportBatch> sync(String allowedSender, String account) async {
    final sender = allowedSender.trim().toLowerCase();
    if (!RegExp(
      r'^[a-z0-9._%+\-]+@[a-z0-9.\-]+\.[a-z]{2,}$',
    ).hasMatch(sender)) {
      throw const FormatException('Enter one exact bank alert email address.');
    }
    await _init();
    final user = await GoogleSignIn.instance.authenticate();
    final auth =
        await user.authorizationClient.authorizationForScopes(scopes) ??
        await user.authorizationClient.authorizeScopes(scopes);
    final client = http.Client();
    final rows = <Transaction>[], warnings = <String>[];
    Future<Map<String, dynamic>> get(
      String path, [
      Map<String, String>? query,
    ]) async {
      final res = await client
          .get(
            Uri.https(
              'gmail.googleapis.com',
              '/gmail/v1/users/me/$path',
              query,
            ),
            headers: {'Authorization': 'Bearer ${auth.accessToken}'},
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) throw GmailRequestException(res.statusCode);
      return jsonDecode(res.body) as Map<String, dynamic>;
    }

    try {
      String? next;
      var processed = 0, skipped = 0;
      do {
        final result = await get('messages', {
          'q':
              'from:$sender newer_than:90d {subject:debited subject:credited subject:transaction subject:spent subject:payment subject:refund subject:refunded subject:paid subject:received subject:withdrawn}',
          'maxResults': '50',
          if (next != null) 'pageToken': next,
        });
        next = result['nextPageToken'] as String?;
        for (final entry in (result['messages'] as List? ?? [])) {
          if (processed >= 200) break;
          processed++;
          final id = entry['id'] as String;
          final message = await get('messages/$id', {'format': 'full'});
          final payload = message['payload'] as Map;
          final headers = <String, String>{
            for (final h in (payload['headers'] as List? ?? []))
              h['name'].toString().toLowerCase(): h['value'].toString(),
          };
          final from = headers['from'] ?? '';
          final actual = (RegExp(r'<([^>]+)>').firstMatch(from)?[1] ?? from)
              .trim()
              .toLowerCase();
          if (actual != sender) {
            skipped++;
            continue;
          }
          final millis = int.tryParse(message['internalDate'].toString());
          if (millis == null) {
            skipped++;
            continue;
          }
          final body = _plain(payload);
          if (body.isEmpty) {
            skipped++;
            continue;
          } // HTML-only and attachments deliberately skipped.
          final row = parseFinancialEmail(
            body: body,
            subject: headers['subject'] ?? 'Bank alert',
            id: '${user.id}:$id',
            received: DateTime.fromMillisecondsSinceEpoch(millis),
            account: account,
          );
          if (row != null) {
            rows.add(row);
          } else {
            skipped++;
          }
        }
      } while (next != null && processed < 200);
      if (processed == 0)
        warnings.add(
          'No matching alert subjects from this sender in the past 90 days.',
        );
      if (skipped > 0)
        warnings.add(
          '$skipped messages skipped (ambiguous or unsupported alert).',
        );
      if (processed >= 200)
        warnings.add(
          'Search capped at 200 messages. Older alerts may not be included.',
        );
      warnings.add(
        'Email dates use received date. Review amount, merchant and date; sender matching does not authenticate bank content.',
      );
      return ImportBatch(rows, warnings);
    } finally {
      client.close();
    }
  }
}
