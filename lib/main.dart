import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'data/store.dart';
import 'services/reminders.dart';
import 'ui/screens.dart';

final storeProvider = Provider<LogStore>((ref) => throw UnimplementedError());
final remindersProvider = Provider<Reminders>((ref) => Reminders());
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final db = await LogDatabase.open();
    final store = LogStore(db);
    await store.load();
    final reminders = Reminders();
    try {
      await reminders.initialize();
      await reminders.refresh(store);
    } catch (e) {
      debugPrint('Reminders unavailable: $e');
    }
    runApp(
      ProviderScope(
        overrides: [
          storeProvider.overrideWithValue(store),
          remindersProvider.overrideWithValue(reminders),
        ],
        child: const RepLogApp(),
      ),
    );
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'RepLog could not open local data. Please restart the app.\n$e',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RepLogApp extends ConsumerStatefulWidget {
  const RepLogApp({super.key});
  @override
  ConsumerState<RepLogApp> createState() => _RepLogAppState();
}

class _RepLogAppState extends ConsumerState<RepLogApp>
    with WidgetsBindingObserver {
  late final GoRouter router;
  bool locked = true, enabled = false, authenticating = false, loaded = false;
  final secure = const FlutterSecureStorage();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (c, s) => const ProfilesScreen()),
        GoRoute(
          path: '/profile/:id',
          builder: (c, s) => ProfileScreen(
            id: s.pathParameters['id']!,
            initialTab: int.tryParse(s.uri.queryParameters['tab'] ?? '0') ?? 0,
          ),
        ),
        GoRoute(
          path: '/workout/:profile/:date',
          builder: (c, s) => WorkoutScreen(
            profileId: s.pathParameters['profile']!,
            date: s.pathParameters['date']!,
          ),
        ),
      ],
    );
    ref.read(remindersProvider).onTap = (path) => router.go(path);
    _load();
  }

  Future<void> _load() async {
    enabled = await secure.read(key: 'appLock') == 'true';
    if (!mounted) return;
    setState(() {
      loaded = true;
      locked = enabled;
    });
    if (enabled) await unlock();
    final path = ref.read(remindersProvider).initialPayload;
    if (path != null) router.go(path);
  }

  Future<void> unlock() async {
    if (authenticating) return;
    authenticating = true;
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'Unlock your RepLog workout records',
      );
      if (mounted && ok) setState(() => locked = false);
    } catch (e) {
      debugPrint('Authentication failed: $e');
    } finally {
      authenticating = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      if (enabled && !authenticating) setState(() => locked = true);
    }
    if (state == AppLifecycleState.resumed) {
      _checkPreference();
    }
  }

  Future<void> _checkPreference() async {
    final value = await secure.read(key: 'appLock') == 'true';
    if (!mounted) return;
    setState(() {
      if (value && !enabled) locked = true;
      enabled = value;
      if (!value) locked = false;
    });
    if (value && locked) await unlock();
    try {
      await ref.read(remindersProvider).refresh(ref.read(storeProvider));
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'RepLog',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Manrope',
      scaffoldBackgroundColor: const Color(0xFF111513),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFB9F36B),
        onPrimary: Color(0xFF111513),
        secondary: Color(0xFFB9F36B),
        onSecondary: Color(0xFF111513),
        secondaryContainer: Color(0xFF385522),
        onSecondaryContainer: Color(0xFFB9F36B),
        primaryContainer: Color(0xFF385522),
        onPrimaryContainer: Color(0xFFB9F36B),
        surface: Color(0xFF252B28),
        onSurface: Color(0xFFF5F6F2),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF111513),
        centerTitle: false,
      ),
    ),
    routerConfig: router,
    builder: (context, child) {
      return Stack(
        children: [
          if (loaded && !locked) child!,
          if (!loaded || locked)
            Material(
              color: const Color(0xFF111513),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.fitness_center,
                      size: 60,
                      color: Color(0xFFB9F36B),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'RepLog',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text('TRAIN. LOG. REPEAT.'),
                    const SizedBox(height: 24),
                    if (loaded)
                      FilledButton(
                        onPressed: unlock,
                        child: const Text('Unlock'),
                      )
                    else
                      const CircularProgressIndicator(),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
