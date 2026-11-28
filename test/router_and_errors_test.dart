import 'package:careermate/app.dart';
import 'package:careermate/core/errors/app_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

void main() {
  group('authRedirect', () {
    String? redirect(
      String location, {
      bool resolved = true,
      bool loggedIn = false,
      bool recovery = false,
    }) => authRedirect(
      authResolved: resolved,
      loggedIn: loggedIn,
      location: location,
      passwordRecovery: recovery,
    );

    test('stays on splash until the auth state is known', () {
      expect(redirect('/splash', resolved: false), isNull);
      expect(redirect('/home', resolved: false), '/splash');
    });

    test('leaves the splash screen once the auth state is known', () {
      expect(redirect('/splash'), '/login');
      expect(redirect('/splash', loggedIn: true), '/home');
    });

    test('protects authenticated screens (NFR05)', () {
      expect(redirect('/resume'), '/login');
      expect(redirect('/history/interview/abc'), '/login');
      expect(redirect('/resume', loggedIn: true), isNull);
    });

    test('a password-reset link opens the Set New Password screen (FR03)', () {
      expect(
        redirect('/home', loggedIn: true, recovery: true),
        '/reset-password',
      );
      expect(
        redirect('/reset-password', loggedIn: true, recovery: true),
        isNull,
      );
      expect(redirect('/reset-password', loggedIn: true), '/home');
      expect(redirect('/reset-password'), '/login');
    });

    test('keeps signed-in users away from account-access screens', () {
      expect(redirect('/login', loggedIn: true), '/home');
      expect(redirect('/forgot-password'), isNull);
    });
  });

  group('AppException mapping (NFR11)', () {
    test('backend service errors are retryable and keep the reason', () {
      final e = AppException.from(
        const sb.FunctionException(
          status: 503,
          details: {
            'error': {
              'code': 'unavailable',
              'message':
                  'The AI Service took too long to respond. Please try again.',
              'reason': 'ai-timeout',
              'retryable': true,
            },
          },
        ),
      );
      expect(e.retryable, isTrue);
      expect(e.reason, 'ai-timeout');
      expect(e.message, contains('took too long'));
    });

    test('validation errors are shown as-is and not retryable', () {
      final e = AppException.from(
        const sb.FunctionException(
          status: 400,
          details: {
            'error': {
              'code': 'invalid-argument',
              'message': 'Only PDF resumes are supported.',
              'reason': 'invalid-file-type',
              'retryable': false,
            },
          },
        ),
      );
      expect(e.retryable, isFalse);
      expect(e.reason, 'invalid-file-type');
    });

    test('an expired login maps to a sign-in message', () {
      final e = AppException.from(const sb.FunctionException(status: 401));
      expect(e.reason, 'unauthenticated');
    });

    test('authentication errors get friendly messages', () {
      final e = AppException.from(
        sb.AuthApiException(
          'Invalid login credentials',
          code: 'invalid_credentials',
        ),
      );
      expect(e.message, 'Incorrect email or password.');
    });

    test('unknown errors fall back to a generic retryable message', () {
      final e = AppException.from(StateError('boom'));
      expect(e.retryable, isTrue);
    });
  });
}
