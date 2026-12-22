import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/views/screens/login_screen.dart';

class _Auth extends Mock implements FirebaseAuth {}

class _Credential extends Mock implements UserCredential {}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login: a wrong password is explained, then sign-in works', (
    tester,
  ) async {
    final auth = _Auth();
    Future<UserCredential> signIn(String password) =>
        auth.signInWithEmailAndPassword(email: 'a@b.com', password: password);
    when(
      () => signIn('wrong'),
    ).thenAnswer((_) async => throw FirebaseAuthException(code: 'wrong-password'));
    when(() => signIn('right')).thenAnswer((_) async => _Credential());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: LoginForm(auth: auth)),
        ),
      ),
    );
    Future<void> submit(String password) async {
      await tester.enterText(find.byType(TextFormField).last, password);
      await tester.ensureVisible(find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
    await submit('wrong');
    expect(find.text('Email or password is incorrect.'), findsOneWidget);

    await submit('right');
    expect(find.text('Email or password is incorrect.'), findsNothing);
    verify(() => signIn('right')).called(1);
  });
}
