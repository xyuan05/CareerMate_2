class AppConstants {
  static const String appName = 'CareerMate';

  /// Limits shared with the backend validation (supabase/functions/_shared/config.ts).
  static const int maxResumeBytes = 5 * 1024 * 1024;
  static const int maxPhotoBytes = 2 * 1024 * 1024;
  static const int minJobDescriptionChars = 50;
  static const int maxJobDescriptionChars = 10000;
  static const int maxJobRoleChars = 60;
  static const int interviewQuestionCount = 5;
  static const Duration maxRecordingDuration = Duration(minutes: 3);
  static const int minPasswordLength = 8;

  static const String aiDisclaimer =
      'AI-generated scores, recommendations and feedback are intended to support '
      'your career preparation. They may not always be fully accurate and do not '
      'guarantee employment or interview outcomes. Use them together with your own judgement.';

  static const List<String> defaultJobRoles = [
    'Software Engineer',
    'Data Analyst',
    'UI/UX Designer',
    'Business Analyst',
    'Digital Marketer',
    'Product Manager',
    'Cybersecurity Analyst',
    'Cloud Engineer',
  ];

  static const List<String> commonSkills = [
    'Communication',
    'Leadership',
    'Problem Solving',
    'Teamwork',
    'Python',
    'Java',
    'JavaScript',
    'Flutter',
    'SQL',
    'Excel',
    'Figma',
    'Project Management',
    'Data Analysis',
    'Machine Learning',
    'Customer Service',
  ];
}
