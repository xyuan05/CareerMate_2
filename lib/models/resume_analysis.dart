import 'json_utils.dart';

/// RESUME_ANALYSIS (Table 4.5).
class ResumeAnalysis {
  const ResumeAnalysis({
    required this.analysisId,
    required this.resumeId,
    required this.fileName,
    required this.resumeScore,
    required this.strengths,
    required this.weaknesses,
    required this.suggestions,
    required this.createdAt,
  });

  final String analysisId;
  final String resumeId;
  final String? fileName;
  final double resumeScore;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> suggestions;
  final DateTime? createdAt;

  factory ResumeAnalysis.fromJson(Map<String, dynamic> json) => ResumeAnalysis(
    analysisId: asString(json['analysisID']),
    resumeId: asString(json['resumeID']),
    fileName: json['fileName'] as String?,
    resumeScore: asDouble(json['resumeScore']),
    strengths: asStringList(json['strengths']),
    weaknesses: asStringList(json['weaknesses']),
    suggestions: asStringList(json['suggestions']),
    createdAt: asDate(json['createdAt']),
  );
}
