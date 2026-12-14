import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/providers.dart';
import 'screens/auth_screens.dart';
import 'screens/shell.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final mode = await loadTheme();
  runApp(ProviderScope(
    overrides: [themeModeProvider.overrideWith((ref) => mode)],
    child: const DocVaultApp(),
  ));
}

class DocVaultApp extends ConsumerWidget {
  const DocVaultApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'DocVault',
      debugShowCheckedModeBanner: false,
      themeMode: ref.watch(themeModeProvider),
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(authStateProvider).when(
          loading: () => const SplashScreen(),
          error: (e, _) => Scaffold(body: Center(child: Text('Could not start: $e'))),
          data: (user) => user == null ? const LoginScreen() : const Shell(),
        );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 700),
          builder: (_, v, child) => Opacity(opacity: v, child: Transform.scale(scale: .8 + .2 * v, child: child)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.folder_special_rounded, size: 84, color: cs.primary),
            const SizedBox(height: 12),
            Text('DocVault', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          ]),
        ),
      ),
    );
  }
}
