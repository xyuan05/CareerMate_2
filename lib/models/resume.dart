import 'json_utils.dart';

/// RESUME (Table 4.4). The extracted text and Storage location stay on the backend;
/// the app only needs the summary information below.
class Resume {
  const Resume({
    required this.resumeId,
    required this.fileName,
    required this.uploadedAt,
    required this.wordCount,
  });

  final String resumeId;
  final String fileName;
  final DateTime? uploadedAt;
  final int wordCount;

  factory Resume.fromJson(Map<String, dynamic> json) => Resume(
    resumeId: asString(json['resumeID']),
    fileName: asString(json['fileName'], 'Resume.pdf'),
    uploadedAt: asDate(json['uploadedAt']),
    wordCount: (json['wordCount'] as num?)?.toInt() ?? 0,
  );
}
