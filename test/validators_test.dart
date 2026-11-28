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
      expect(
        Validators.resumeFile(fileName: 'cv.PDF', sizeBytes: 200 * 1024),
        isNull,
      );
    });

    test('rejects other formats, empty and oversized files', () {
      expect(
        Validators.resumeFile(fileName: 'cv.docx', sizeBytes: 1000),
        isNotNull,
      );
      expect(
        Validators.resumeFile(fileName: 'cv.pdf', sizeBytes: 0),
        isNotNull,
      );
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

  group('profile photo', () {
    final jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3];
    final png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1];
    final webp = [...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits, 1];

    test('detects JPG, PNG and WebP from the bytes, not the file name', () {
      expect(Validators.photoMimeType(jpeg), 'image/jpeg');
      expect(Validators.photoMimeType(png), 'image/png');
      expect(Validators.photoMimeType(webp), 'image/webp');
      expect(Validators.photoMimeType('%PDF-1.7'.codeUnits), isNull);
      expect(Validators.photoMimeType(const []), isNull);
    });

    test(
      'accepts small images and rejects empty, other and oversized files',
      () {
        expect(Validators.profilePhoto(jpeg), isNull);
        expect(Validators.profilePhoto(const []), isNotNull);
        expect(Validators.profilePhoto('GIF89a'.codeUnits), isNotNull);
        final big = List<int>.filled(2 * 1024 * 1024 + 1, 0)..setAll(0, jpeg);
        expect(Validators.profilePhoto(big), isNotNull);
      },
    );
  });
}
