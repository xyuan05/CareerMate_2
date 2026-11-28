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

  /// The image type of [bytes] from their first bytes (JPEG, PNG or WebP), or null.
  /// File names are not trusted: photos from phones often have no extension.
  static String? photoMimeType(List<int> bytes) {
    bool at(int offset, List<int> sig) {
      if (bytes.length < offset + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (bytes[offset + i] != sig[i]) return false;
      }
      return true;
    }

    if (at(0, [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (at(0, [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
    if (at(0, [0x52, 0x49, 0x46, 0x46]) && at(8, [0x57, 0x45, 0x42, 0x50])) {
      return 'image/webp';
    }
    return null;
  }

  /// Returns an error message when the (already shrunk) profile photo is not accepted.
  static String? profilePhoto(List<int> bytes) {
    if (bytes.isEmpty) return 'The selected photo is empty.';
    if (photoMimeType(bytes) == null) {
      return 'Please choose a JPG, PNG or WebP photo.';
    }
    if (bytes.length > AppConstants.maxPhotoBytes) {
      return 'The photo is larger than ${AppConstants.maxPhotoBytes ~/ (1024 * 1024)} MB. '
          'Please choose a smaller one.';
    }
    return null;
  }
}
