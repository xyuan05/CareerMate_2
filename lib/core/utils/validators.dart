import '../constants/app_constants.dart';

/// Client-side validation shown next to the relevant field (Section 4.8, NFR03).
/// The backend repeats every check, so these only improve the user experience.
class Validators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required';
    if (!_email.hasMatch(v)) return 'Please enter a valid email address';
    return null;
  }

  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    return null;
  }

  static String? newPassword(String? value) {
    final v = value ?? '';
    if (v.length < AppConstants.minPasswordLength) {
      return 'Use at least ${AppConstants.minPasswordLength} characters';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Include both letters and numbers';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value != password) return 'Passwords do not match';
    return null;
  }

  static String? fullName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Full name is required';
    if (v.length > 100) return 'Full name is too long';
    return null;
  }

  static String? jobDescription(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter or paste a job description';
    if (v.length < AppConstants.minJobDescriptionChars) {
      return 'Add more detail (at least ${AppConstants.minJobDescriptionChars} characters)';
    }
    if (v.length > AppConstants.maxJobDescriptionChars) {
      return 'Job description is too long';
    }
    return null;
  }

  static String? jobRole(String? value) {
    final v = value?.trim() ?? '';
    if (v.length < 2) return 'Please select or enter a job role';
    if (v.length > AppConstants.maxJobRoleChars) return 'Job role is too long';
    if (!RegExp(
      r"^[\p{L}\p{N}][\p{L}\p{N} .,&/+#()'-]*$",
      unicode: true,
    ).hasMatch(v)) {
      return 'Job role contains unsupported characters';
    }
    return null;
  }

  /// FR07: returns an error message when the selected resume file is not accepted.
  static String? resumeFile({
    required String fileName,
    required int sizeBytes,
  }) {
    if (!fileName.toLowerCase().endsWith('.pdf')) {
      return 'Only PDF files are supported. Please select a .pdf resume.';
    }
    if (sizeBytes <= 0) return 'The selected file is empty.';
    if (sizeBytes > AppConstants.maxResumeBytes) {
      return 'The file is larger than ${AppConstants.maxResumeBytes ~/ (1024 * 1024)} MB. Please select a smaller PDF.';
    }
    return null;
  }
}
