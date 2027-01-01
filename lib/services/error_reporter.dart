import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Reports uncaught errors to the `error_logs` collection so production
/// failures are visible instead of dying silently in a user's browser.
///
/// Deliberately dependency-free: adding Sentry or Crashlytics means another
/// SDK, another secret, and another thing that can break the build. A
/// Firestore collection is already in the stack, already admin-readable, and
/// already covered by the rules.
///
/// Design constraints:
///  * **Never throws.** Reporting a failure must not cause a second failure.
///  * **Never blocks.** Writes are fire-and-forget; the app keeps running.
///  * **Rate-limited.** A render loop throwing 60x/second must not write
///    60 documents/second. Identical messages are collapsed and capped.
///  * **Bounded.** Only the first [maxPerSession] distinct errors are sent,
///    so a pathological session cannot run up a Firestore bill.
class ErrorReporter {
  ErrorReporter({FirebaseFirestore? firestore}) : _db = firestore;

  static const String collection = 'error_logs';

  /// Hard cap on documents written per app session.
  static const int maxPerSession = 20;

  /// Resolved lazily so constructing a reporter never touches Firebase. If
  /// Firebase failed to initialise, the reporter must still be constructible —
  /// it is installed *before* the app boots, precisely to catch that failure.
  final FirebaseFirestore? _db;

  FirebaseFirestore? get _firestore {
    if (_db != null) return _db;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      // No Firebase app: nothing to report to. Stay silent.
      return null;
    }
  }

  final Set<String> _seen = <String>{};
  int _written = 0;
  bool _disabled = false;

  /// Number of distinct errors accepted for writing this session. Exposed so
  /// tests can assert the dedupe and cap behaviour without a live Firestore.
  @visibleForTesting
  int get writtenCount => _written;

  /// True once [maxPerSession] has been reached and reporting has stopped.
  @visibleForTesting
  bool get isDisabled => _disabled;

  /// Installs global handlers for uncaught async errors and Flutter framework
  /// errors. Call once, right after `WidgetsFlutterBinding.ensureInitialized`.
  void install() {
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      // Keep the default behaviour (red screen in debug, console in release)
      // so local development is unaffected.
      previousOnError?.call(details);
      report(
        details.exception,
        stack: details.stack,
        context: details.context?.toDescription() ?? 'flutter',
      );
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      report(error, stack: stack, context: 'async');
      // Returning true marks the error handled so it does not also crash the
      // isolate. The user still sees a working app.
      return true;
    };
  }

  /// Records an error. Safe to call from anywhere; never throws.
  void report(Object error, {StackTrace? stack, String context = ''}) {
    if (_disabled) return;

    final message = error.toString();
    // Collapse identical errors: the same failure firing in a build loop
    // should cost one document, not hundreds.
    final key = '$context|$message';
    if (!_seen.add(key)) return;

    if (_written >= maxPerSession) {
      _disabled = true;
      return;
    }
    _written++;

    // Fire-and-forget. Any failure here (offline, rules, quota) is swallowed:
    // the reporter must never become a source of errors itself.
    unawaited(_write(message, stack, context));
  }

  Future<void> _write(String message, StackTrace? stack, String context) async {
    final db = _firestore;
    if (db == null) return;
    try {
      await db.collection(collection).add(<String, dynamic>{
        'message': message.length > 2000 ? '${message.substring(0, 2000)}…' : message,
        'stack': _trimStack(stack),
        'context': context,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'appVersion': _appVersion,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Intentionally ignored — see class docs.
    }
  }

  /// Keeps the first few frames, which are the ones that identify the fault.
  static String _trimStack(StackTrace? stack) {
    if (stack == null) return '';
    final lines = stack.toString().split('\n');
    return lines.take(12).join('\n');
  }

  static const String _appVersion = '1.0.0+1';
}
