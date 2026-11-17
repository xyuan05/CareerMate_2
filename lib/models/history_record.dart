import 'json_utils.dart';

/// Result categories in the Result History Interface (Section 4.8.7).
enum HistoryType {
  resumeAnalysis('resumeAnalysis', 'Resume Analysis'),
  compatibility('compatibility', 'Compatibility Assessment'),
  recommendation('recommendation', 'Job-Role Recommendation'),
  interview('interview', 'Mock Interview');

  const HistoryType(this.key, this.label);

  final String key;
  final String label;

  static HistoryType? fromKey(String? key) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

/// Summary card for one saved result.
class HistoryRecord {
  const HistoryRecord({
    required this.type,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.score,
    required this.status,
    required this.createdAt,
  });

  final HistoryType type;
  final String id;
  final String title;
  final String subtitle;
  final double? score;
  final String? status;
  final DateTime? createdAt;

  static HistoryRecord? fromJson(Map<String, dynamic> json) {
    final type = HistoryType.fromKey(json['type'] as String?);
    if (type == null) return null;
    return HistoryRecord(
      type: type,
      id: asString(json['id']),
      title: asString(json['title']),
      subtitle: asString(json['subtitle']),
      score: asNullableDouble(json['score']),
      status: json['status'] as String?,
      createdAt: asDate(json['createdAt']),
    );
  }
}
