import 'json_utils.dart';

/// COMPATIBILITY_RESULT (Table 4.6).
class CompatibilityResult {
  const CompatibilityResult({
    required this.compatibilityId,
    required this.resumeId,
    required this.fileName,
    required this.jobDescription,
    required this.compatibilityScore,
    required this.matchedSkills,
    required this.matchedRequirements,
    required this.skillGaps,
    required this.suggestions,
    required this.createdAt,
  });

  final String compatibilityId;
  final String resumeId;
  final String? fileName;
  final String jobDescription;
  final double compatibilityScore;
  final List<String> matchedSkills;
  final List<String> matchedRequirements;
  final List<String> skillGaps;
  final List<String> suggestions;
  final DateTime? createdAt;

  factory CompatibilityResult.fromJson(Map<String, dynamic> json) =>
      CompatibilityResult(
        compatibilityId: asString(json['compatibilityID']),
        resumeId: asString(json['resumeID']),
        fileName: json['fileName'] as String?,
        jobDescription: asString(json['jobDescription']),
        compatibilityScore: asDouble(json['compatibilityScore']),
        matchedSkills: asStringList(json['matchedSkills']),
        matchedRequirements: asStringList(json['matchedRequirements']),
        skillGaps: asStringList(json['skillGaps']),
        suggestions: asStringList(json['suggestions']),
        createdAt: asDate(json['createdAt']),
      );
}
