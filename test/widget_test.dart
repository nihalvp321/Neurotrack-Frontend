import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:neurotrack_app/main.dart';
import 'package:neurotrack_app/screens/splash_screen.dart';

void main() {
  setUpAll(() {
    // Prevent Google Fonts from trying to fetch fonts over the network
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('App loads and shows splash screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const NeurotrackApp());

    // Verify that the SplashScreen is shown first.
    expect(find.byType(SplashScreen), findsOneWidget);

    // ✅ KEY FIX: Advance the fake clock past the 3s delay in SplashScreen.
    // This clears the pending Future.delayed timer so the test can end cleanly.
    await tester.pump(const Duration(seconds: 4));

    // Let any navigation animations complete.
    await tester.pump(const Duration(milliseconds: 500));
  });
}
