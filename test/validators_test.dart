import 'package:careermate/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('account validation (FR01 - FR03)', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email(' student@tarc.edu.my '), isNull);
    });

    test('new password requires length, letters and numbers', () {
      expect(Validators.newPassword('short1'), isNotNull);
      expect(Validators.newPassword('allletters'), isNotNull);
      expect(Validators.newPassword('12345678'), isNotNull);
      expect(Validators.newPassword('career2026'), isNull);
    });

    test('confirm password must match', () {
      expect(Validators.confirmPassword('abc', 'abd'), isNotNull);
      expect(Validators.confirmPassword('abc', 'abc'), isNull);
    });
  });

  group('resume file validation (FR07)', () {
    test('accepts a PDF within the size limit', () {
      expect(Validators.resumeFile(fileName: 'cv.PDF', sizeBytes: 200 * 1024), isNull);
    });

    test('rejects other formats, empty and oversized files', () {
      expect(Validators.resumeFile(fileName: 'cv.docx', sizeBytes: 1000), isNotNull);
      expect(Validators.resumeFile(fileName: 'cv.pdf', sizeBytes: 0), isNotNull);
      expect(
        Validators.resumeFile(fileName: 'cv.pdf', sizeBytes: 6 * 1024 * 1024),
        isNotNull,
      );
    });
  });

  group('job description and role (FR12, FR17)', () {
    test('job description needs enough detail', () {
      expect(Validators.jobDescription(''), isNotNull);
      expect(Validators.jobDescription('Java developer'), isNotNull);
      expect(
        Validators.jobDescription(
          'Junior software engineer. Requirements: Java, SQL, Git and teamwork skills.',
        ),
        isNull,
      );
    });

    test('custom job roles', () {
      expect(Validators.jobRole('Junior Mobile Developer'), isNull);
      expect(Validators.jobRole('C++ / .NET Developer'), isNull);
      expect(Validators.jobRole('x'), isNotNull);
      expect(Validators.jobRole('<script>'), isNotNull);
    });
  });
}
