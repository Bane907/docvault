class AppUser {
  const AppUser({required this.uid, required this.displayName, required this.email, required this.createdAt});
  final String uid, displayName, email;
  final DateTime createdAt;
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}
