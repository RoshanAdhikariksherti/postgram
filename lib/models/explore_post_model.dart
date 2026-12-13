import 'package:flutter/material.dart';

class ExplorePost {
  final String id;
  final String imageUrl;
  final String thumbnailUrl;
  final String title;
  final String author;
  final String authorAvatar;
  final String category;
  final bool isTrending;
  final bool isVideo;
  final int additionalCount;
  final DateTime timestamp;

  ExplorePost({
    required this.id,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.title,
    required this.author,
    required this.authorAvatar,
    required this.category,
    this.isTrending = false,
    this.isVideo = false,
    this.additionalCount = 0,
    required this.timestamp,
  });
}

class Category {
  final String id;
  final String name;
  final IconData icon;

  Category({
    required this.id,
    required this.name,
    required this.icon,
  });
}

// Sample explore posts
// Real explore posts come from Firestore (via postRepositoryProvider).
// No hardcoded/fake explore data.
final List<ExplorePost> explorePosts = [];

// Categories
final List<Category> categories = [
  Category(id: 'travel', name: 'Travel', icon: Icons.landscape),
  Category(id: 'lifestyle', name: 'Lifestyle', icon: Icons.favorite),
  Category(id: 'food', name: 'Food', icon: Icons.fastfood),
  Category(id: 'technology', name: 'Technology', icon: Icons.computer),
  Category(id: 'art', name: 'Art', icon: Icons.palette),
];
