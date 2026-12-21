import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'data/app_repository.dart';
import 'pages/main_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  runApp(const WordCheckinApp());
}

class WordCheckinApp extends StatelessWidget {
  const WordCheckinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppRepository()..init(),
      child: Consumer<AppRepository>(
        builder: (context, repo, _) {
          return MaterialApp(
            title: '词迹打卡',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: repo.themeMode,
            home: const MainShell(),
          );
        },
      ),
    );
  }
}
