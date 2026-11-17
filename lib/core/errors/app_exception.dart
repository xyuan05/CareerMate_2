import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// A user-facing error (NFR03, NFR11). [reason] is the backend's machine-readable
/// cause (supabase/functions/_shared/errors.ts) and [retryable] tells the screen
/// whether to offer a Retry action.
class AppException implements Exception {
  const AppException(
    this.message, {
    this.reason,
    this.retryable = false,
    this.details = const {},
  });

  final String message;
  final String? reason;
  final bool retryable;
  final Map<String, dynamic> details;

  /// Converts any thrown error into a message suitable for display.
  factory AppException.from(Object error) {
    if (error is AppException) return error;
    if (error is sb.FunctionException) return _fromFunction(error);
    if (error is sb.AuthException) return _fromAuth(error);
    if (error is TimeoutException) {
      return const AppException(
        'The request took too long. Please check your connection and try again.',
        reason: 'timeout',
        retryable: true,
      );
    }
    if (error is SocketException || error is HttpException) {
      return const AppException(
        'Unable to reach CareerMate. Please check your internet connection and try again.',
        reason: 'network',
        retryable: true,
      );
    }
    return const AppException(
      'Something went wrong. Please try again.',
      retryable: true,
    );
  }

  /// The backend answers errors with `{ "error": { code, message, reason, retryable } }`.
  static AppException _fromFunction(sb.FunctionException e) {
    final body = e.details;
    final error = body is Map && body['error'] is Map
        ? (body['error'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};
    final message = error['message'] as String?;
    final reason = error['reason'] as String?;
    if (e.status == 401) {
      return const AppException(
        'Your session has expired. Please sign in again.',
        reason: 'unauthenticated',
      );
    }
    if (message == null) {
      return AppException(
        'The service is temporarily unavailable. Please try again.',
        reason: 'http-${e.status}',
        retryable: true,
      );
    }
    return AppException(
      message,
      reason: reason,
      retryable: error['retryable'] == true || e.status >= 500,
      details: error,
    );
  }

  static AppException _fromAuth(sb.AuthException e) {
    final code = e.code ?? '';
    final message = switch (code) {
      'invalid_credentials' => 'Incorrect email or password.',
      'email_not_confirmed' =>
        'Please confirm your email first. Check your inbox for the confirmation link.',
      'user_already_exists' ||
      'email_exists' => 'An account with this email already exists.',
      'weak_password' =>
        'Please choose a stronger password (at least 8 characters with letters and numbers).',
      'email_address_invalid' ||
      'validation_failed' => 'Please enter a valid email address.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Too many attempts. Please wait a moment and try again.',
      'same_password' =>
        'Your new password must be different from the old one.',
      _ when e is sb.AuthRetryableFetchException =>
        'No internet connection. Please check your connection and try again.',
      _ =>
        e.message.isNotEmpty
            ? e.message
            : 'Authentication failed. Please try again.',
    };
    return AppException(
      message,
      reason: code.isEmpty ? null : code,
      retryable: e is sb.AuthRetryableFetchException,
    );
  }

  @override
  String toString() => message;
}
