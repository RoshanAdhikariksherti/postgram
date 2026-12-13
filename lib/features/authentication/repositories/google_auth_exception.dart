class GoogleAuthException implements Exception {
  final String code;
  final String message;

  const GoogleAuthException(this.code, this.message);

  @override
  String toString() => message;
}
