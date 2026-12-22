// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopease/screens/login_screen.dart';
import 'package:shopease/screens/sign_up_screen.dart';

// Invalid forms must stop before calling Firebase; no real account is needed.
void main() {
  testWidgets('empty login shows validation errors', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.tap(find.text('LOG IN'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
  });
  testWidgets('signup rejects empty name and invalid credentials', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));
    final button = find.text('SIGN UP');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
  });
  testWidgets('login can open signup and return', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    final link = find.text('New here? Sign up');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
