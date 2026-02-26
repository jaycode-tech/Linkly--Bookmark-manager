import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'utils/app_theme.dart';
import 'providers/theme_provider.dart';
import 'providers/bookmark_provider.dart';
import 'screens/home_screen.dart';
import 'database/db_init_stub.dart'
    if (dart.library.io) 'database/db_init_native.dart'
    if (dart.library.html) 'database/db_init_web.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initPlatformDatabase();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => BookmarkProvider()),
      ],
      child: const LinklyApp(),
    ),
  );
}

class LinklyApp extends StatelessWidget {
  const LinklyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      title: 'Linkly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeProvider.themeMode,
      home: const HomeScreen(),
    );
  }
}
