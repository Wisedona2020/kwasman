import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'services/error_reporter.dart';
import 'theme/app_theme.dart';
import 'web_reload_stub.dart'
    if (dart.library.html) 'web_reload_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // On phones (native and installed PWA) lock to portrait so the layout
  // behaves like a native mobile app. Web browsers ignore this.
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  // Draw behind the status bar and tint it to match the brand.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );

  // Never let a Firebase failure block the first frame. If initializeApp
  // throws (offline, blocked network, bad config) the old code never reached
  // runApp(), so Flutter never painted and the HTML splash stayed up forever.
  Object? bootError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e, st) {
    bootError = e;
    debugPrint('Firebase.initializeApp failed: $e\n$st');
  }

  // Install unconditionally: the reporter resolves Firestore lazily and stays
  // silent when there is no app, so it is safe before init succeeds — and a
  // boot failure is exactly the error we most want recorded.
  ErrorReporter().install();

  runApp(KwasmanApp(bootError: bootError));
}

class KwasmanApp extends StatelessWidget {
  const KwasmanApp({super.key, this.bootError});

  /// Non-null when Firebase failed to initialize. The app still runs so the
  /// user sees a real screen instead of an endless splash.
  final Object? bootError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kwasman Links Ventures',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: bootError == null
          ? const HomeScreen()
          : BootErrorScreen(error: bootError!),
    );
  }
}

/// Shown instead of the home screen when Firebase could not start, so the
/// failure is visible and retryable rather than an infinite splash.
class BootErrorScreen extends StatelessWidget {
  const BootErrorScreen({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 56, color: Colors.orange),
              const SizedBox(height: 16),
              const Text(
                'Could not connect',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Kwasman could not reach its servers. Check your connection '
                'and try again.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => reloadPage(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reloads the page on web; a no-op elsewhere (native restarts the app).
void reloadPage() {
  if (kIsWeb) {
    reloadWebPage();
  }
}
