/// USER (Table 4.2). The authenticated account; credentials are handled by
/// Firebase Authentication and never stored by CareerMate (NFR07).
class AppUser {
  const AppUser({required this.userId, required this.email});

  final String userId;
  final String email;
}
