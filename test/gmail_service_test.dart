import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:spending_app/data/gmail_service.dart';

void main() {
  test('invalid sender fails before sign-in', () async {
    await expectLater(
      GmailService().sync('bad', 'Bank'),
      throwsFormatException,
    );
  });

  test(
    'OAuth setup failures identify the Web client ID without leaking details',
    () {
      const error = GoogleSignInException(
        code: GoogleSignInExceptionCode.clientConfigurationError,
        description: 'private',
      );
      expect(gmailErrorMessage(error), contains('GOOGLE_SERVER_CLIENT_ID'));
      expect(gmailErrorMessage(error), isNot(contains('private')));
      expect(
        gmailErrorMessage(const GmailRequestException(403)),
        contains('Gmail API'),
      );
    },
  );
}
