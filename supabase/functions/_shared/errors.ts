/**
 * Errors returned to the mobile app as JSON `{ error: { code, message, reason, retryable } }`.
 * `reason` is a machine-readable cause the app maps to a message and next action
 * (lib/core/errors/app_exception.dart).
 */
export class AppError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
    readonly reason: string,
    readonly retryable = false,
    readonly extra: Record<string, unknown> = {},
  ) {
    super(message);
  }

  toBody() {
    return {
      error: {
        code: this.code,
        message: this.message,
        reason: this.reason,
        retryable: this.retryable,
        ...this.extra,
      },
    };
  }
}

export const invalidInput = (message: string, reason = "invalid-input") =>
  new AppError(400, "invalid-argument", message, reason);

export const unauthenticated = () =>
  new AppError(401, "unauthenticated", "Please sign in to continue.", "unauthenticated");

export const forbidden = () =>
  new AppError(403, "permission-denied", "You do not have access to this record.", "forbidden");

export const notFound = (message: string) => new AppError(404, "not-found", message, "not-found");

export const precondition = (message: string, reason: string, extra: Record<string, unknown> = {}) =>
  new AppError(409, "failed-precondition", message, reason, false, extra);

export const serviceUnavailable = (message: string, reason: string) =>
  new AppError(503, "unavailable", message, reason, true);

/** Raised when the external AI Service returns an incomplete or malformed response. */
export class AiResponseError extends Error {}

/** Converts any thrown value into an AppError, hiding internal details from the user. */
export function toAppError(err: unknown, operation: string): AppError {
  if (err instanceof AppError) return err;
  if (err instanceof AiResponseError) {
    console.warn(`${operation}: invalid AI response: ${err.message}`);
    return serviceUnavailable(
      "The AI Service returned an incomplete result. Please try again.",
      "ai-invalid-response",
    );
  }
  console.error(`${operation} failed`, err);
  return new AppError(
    500,
    "internal",
    "Something went wrong while saving or loading your data. Please try again.",
    "server-error",
    true,
  );
}
