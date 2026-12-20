// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:zing_music_v2/main.dart';
import 'package:zing_music_v2/music_controller.dart';
import 'package:zing_music_v2/screens/login_screen.dart';
import 'package:zing_music_v2/screens/splash_screen.dart';

void main() {
  testWidgets('App launches to SplashScreen then LoginScreen', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => MusicController(),
        child: const ZingMusicApp(),
      ),
    );

    // Splash shows the brand text while it waits to navigate to Login.
    expect(find.text('Zing Music'), findsOneWidget);
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(Text), findsWidgets);

    // Advance past the 2-second timer so navigation to Login completes.
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
