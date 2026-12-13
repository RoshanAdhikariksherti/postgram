class User {
  final String id;
  final String name;
  final String username;
  final String avatar;
  bool isSelected;

  User({
    required this.id,
    required this.name,
    required this.username,
    required this.avatar,
    this.isSelected = false,
  });
}

// Sample friends data for Close Friends screen
