// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/screens/sign_in_choices.dart';

void main() {
  testWidgets('the Google button starts only one sign-in at a time', (
    tester,
  ) async {
    var googleAttempts = 0;
    var emailAttempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => SignInChoices(
            onEmail: googleAttempts == 0 ? () => emailAttempts++ : null,
            showGoogle: true,
            signingInWithGoogle: googleAttempts > 0,
            onGoogle: googleAttempts == 0
                ? () => setState(() => googleAttempts++)
                : null,
          ),
        ),
      ),
    );

    await tester.tap(find.text('تسجيل الدخول باستخدام قوقل'));
    await tester.pump();
    await tester.tap(find.text('جارٍ تسجيل الدخول بقوقل…'));
    await tester.tap(find.text('تسجيل الدخول بالبريد الإلكتروني'));

    expect(googleAttempts, 1);
    expect(emailAttempts, 0);
  });
}
