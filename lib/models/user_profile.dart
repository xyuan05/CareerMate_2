import 'json_utils.dart';

/// USER_PROFILE (Table 4.3).
class UserProfile {
  const UserProfile({
    this.fullName = '',
    this.education = '',
    this.skills = const [],
    this.experience = '',
    this.careerInterests = const [],
    this.preferredJobRoles = const [],
    this.photoUrl,
  });

  final String fullName;
  final String education;
  final List<String> skills;
  final String experience;
  final List<String> careerInterests;
  final List<String> preferredJobRoles;

  /// Short-lived link to the profile photo, or null when there is none. Set by the
  /// backend only; it is not sent back when the profile is saved.
  final String? photoUrl;

  /// Mirrors the backend check used before generating recommendations.
  bool get isSufficientForRecommendations =>
      skills.isNotEmpty && (education.isNotEmpty || experience.isNotEmpty);

  /// Share of the six profile sections that have been filled in.
  double get completeness {
    final filled = [
      fullName.isNotEmpty,
      education.isNotEmpty,
      skills.isNotEmpty,
      experience.isNotEmpty,
      careerInterests.isNotEmpty,
      preferredJobRoles.isNotEmpty,
    ].where((e) => e).length;
    return filled / 6;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    fullName: asString(json['fullName']),
    education: asString(json['education']),
    skills: asStringList(json['skills']),
    experience: asString(json['experience']),
    careerInterests: asStringList(json['careerInterests']),
    preferredJobRoles: asStringList(json['preferredJobRoles']),
    photoUrl: (json['photoUrl'] as String?)?.trim().isEmpty ?? true
        ? null
        : json['photoUrl'] as String,
  );

  Map<String, dynamic> toJson() => {
    'fullName': fullName,
    'education': education,
    'skills': skills,
    'experience': experience,
    'careerInterests': careerInterests,
    'preferredJobRoles': preferredJobRoles,
  };

  UserProfile copyWith({
    String? fullName,
    String? education,
    List<String>? skills,
    String? experience,
    List<String>? careerInterests,
    List<String>? preferredJobRoles,
  }) {
    return UserProfile(
      fullName: fullName ?? this.fullName,
      education: education ?? this.education,
      skills: skills ?? this.skills,
      experience: experience ?? this.experience,
      careerInterests: careerInterests ?? this.careerInterests,
      preferredJobRoles: preferredJobRoles ?? this.preferredJobRoles,
      photoUrl: photoUrl,
    );
  }
}
