import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:linkly/providers/bookmark_provider.dart';
import 'package:linkly/providers/theme_provider.dart';
import 'package:linkly/main.dart';

void main() {
  testWidgets('LinklyApp renders home screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => BookmarkProvider()),
        ],
        child: const LinklyApp(),
      ),
    );

    // Verify the app title is shown
    expect(find.text('Linkly'), findsOneWidget);
  });
}
