import 'json_utils.dart';

/// JOB_RECOMMENDATION (Table 4.7).
class JobRecommendation {
  const JobRecommendation({
    required this.recommendationId,
    required this.jobRole,
    required this.reason,
    required this.matchScore,
    required this.matchingSkills,
    required this.improvementAreas,
    required this.nextSteps,
    required this.createdAt,
  });

  final String recommendationId;
  final String jobRole;
  final String reason;
  final double matchScore;
  final List<String> matchingSkills;
  final List<String> improvementAreas;
  final List<String> nextSteps;
  final DateTime? createdAt;

  factory JobRecommendation.fromJson(Map<String, dynamic> json) =>
      JobRecommendation(
        recommendationId: asString(json['recommendationID']),
        jobRole: asString(json['jobRole']),
        reason: asString(json['reason']),
        matchScore: asDouble(json['matchScore']),
        matchingSkills: asStringList(json['matchingSkills']),
        improvementAreas: asStringList(json['improvementAreas']),
        nextSteps: asStringList(json['nextSteps']),
        createdAt: asDate(json['createdAt']),
      );
}

/// Match labels shown on recommendation cards (Section 4.8.5). The first (highest
/// scoring) role in a result set is the Best Match.
String matchLabel(double score, {required bool isTopResult}) {
  if (isTopResult) return 'Best Match';
  if (score >= 70) return 'Strong Match';
  return 'Good Match';
}
