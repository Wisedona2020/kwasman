import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_firebase_app/services/error_reporter.dart';

/// The reporter's whole job is to be harmless: it must never throw, never
/// write the same error twice, and never write more than [maxPerSession]
/// documents. These tests pin those three guarantees without needing a live
/// Firestore — the write path is fire-and-forget and swallows its own errors,
/// so a reporter with no Firebase behind it is exactly the failure mode we
/// want to prove is safe.
void main() {
  group('ErrorReporter', () {
    test('report does not throw when Firestore is unavailable', () {
      final reporter = ErrorReporter();
      expect(
        () => reporter.report(StateError('boom'), context: 'test'),
        returnsNormally,
      );
    });

    test('report does not throw for a null stack trace', () {
      final reporter = ErrorReporter();
      expect(
        () => reporter.report(Exception('no stack'), context: 'test'),
        returnsNormally,
      );
    });

    test('collapses identical errors so a build loop cannot spam writes', () {
      final reporter = ErrorReporter();
      // Same message + context 100 times: only the first should be recorded.
      for (var i = 0; i < 100; i++) {
        reporter.report(StateError('same'), context: 'loop');
      }
      expect(reporter.writtenCount, 1);
    });

    test('distinct errors are each recorded', () {
      final reporter = ErrorReporter();
      reporter.report(StateError('one'), context: 'test');
      reporter.report(StateError('two'), context: 'test');
      reporter.report(StateError('three'), context: 'test');
      expect(reporter.writtenCount, 3);
    });

    test('same message in a different context is a distinct error', () {
      final reporter = ErrorReporter();
      reporter.report(StateError('same'), context: 'a');
      reporter.report(StateError('same'), context: 'b');
      expect(reporter.writtenCount, 2);
    });

    test('stops writing once maxPerSession is reached', () {
      final reporter = ErrorReporter();
      for (var i = 0; i < ErrorReporter.maxPerSession + 50; i++) {
        reporter.report(StateError('err $i'), context: 'cap');
      }
      expect(reporter.writtenCount, ErrorReporter.maxPerSession);
      expect(reporter.isDisabled, isTrue);
    });

    test('maxPerSession is a sane positive bound', () {
      expect(ErrorReporter.maxPerSession, greaterThan(0));
      expect(ErrorReporter.maxPerSession, lessThanOrEqualTo(100));
    });

    test('collection name is the one the rules cover', () {
      // firestore.rules grants create on /error_logs/{logId}. If this constant
      // drifts, every report is silently denied by the catch-all rule.
      expect(ErrorReporter.collection, 'error_logs');
    });
  });
}
