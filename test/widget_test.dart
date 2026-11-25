import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:klk_delivery/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('App theme builds smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: Text('KLK Delivery')),
      ),
    );
    expect(find.text('KLK Delivery'), findsOneWidget);
  });
}
