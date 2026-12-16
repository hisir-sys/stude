import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/shell.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final state = await AppState.create();
  runApp(AppScope(state: state, child: const StudeApp()));
}

class StudeApp extends StatelessWidget {
  const StudeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Stude',
        debugShowCheckedModeBanner: false,
        theme: studeTheme(),
        home: const HomeShell(),
      );
}
