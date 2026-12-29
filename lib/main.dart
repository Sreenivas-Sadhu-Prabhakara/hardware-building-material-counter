import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/app_state.dart';
import 'data/shop_repository.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not give the app its own storage, the counter still
  // runs and still adds up — it just cannot keep anything, and says so.
  ShopRepository repository;
  try {
    repository = ShopRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = ShopRepository.unavailable();
  }

  runApp(CounterApp(state: AppState(repository)));
}

class CounterApp extends StatefulWidget {
  const CounterApp({required this.state, super.key});

  final AppState state;

  @override
  State<CounterApp> createState() => _CounterAppState();
}

class _CounterAppState extends State<CounterApp> {
  @override
  void dispose() {
    widget.state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: MaterialApp(
        title: 'Counter Biller',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
