import 'package:flutter/material.dart';

class SearchResultUser {
  final String id;
  final String username;
  final String displayName;
  final String avatar;
  final String bio;
  final bool isVerified;
  final String followedBy;

  SearchResultUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.avatar,
    required this.bio,
    this.isVerified = false,
    this.followedBy = '',
  });
}

// Sample search results for "alex"
final List<SearchResultUser> alexSearchResults = [
  SearchResultUser(
    id: 'alex_rivera',
    username: '@alexrivera',
    displayName: 'Alex Rivera',
    avatar: 'assets/images/alex_rivera.jpg',
    bio:
        'Designer. Traveler. Coffee lover.\nBuilding things for a better tomorrow.',
    isVerified: true,
    followedBy: 'marina and 2 others',
  ),
  SearchResultUser(
    id: 'alex_chen',
    username: '@alexchen',
    displayName: 'Alex Chen',
    avatar: 'assets/images/alex_chen.jpg',
    bio: 'Product manager by day, plant parent by night.',
    isVerified: false,
    followedBy: 'jordan and 3 others',
  ),
  SearchResultUser(
    id: 'alex_morris',
    username: '@alexmorris',
    displayName: 'Alex Morris',
    avatar: 'assets/images/alex_morris.jpg',
    bio: 'Full stack developer. Open source enthusiast. Dog dad.',
    isVerified: true,
    followedBy: 'taylor and 1 other',
  ),
  SearchResultUser(
    id: 'alex_patel',
    username: '@alexpatel',
    displayName: 'Alex Patel',
    avatar: 'assets/images/alex_patel.jpg',
    bio: 'Marketing nerd. Foodie.\nAlways up for a good recommendation.',
    isVerified: false,
    followedBy: 'casey and 4 others',
  ),
  SearchResultUser(
    id: 'alex_kim',
    username: '@alexkim',
    displayName: 'Alex Kim',
    avatar: 'assets/images/alex_kim.jpg',
    bio: 'Photographer. Storyteller.\nCapturing real moments.',
    isVerified: true,
    followedBy: 'morgan and 2 others',
  ),
];

// Filter options
class SearchFilter {
  final String id;
  final IconData icon;
  final String label;

  SearchFilter({
    required this.id,
    required this.icon,
    required this.label,
  });
}

final List<SearchFilter> searchFilters = [
  SearchFilter(id: 'verified', icon: Icons.verified_user, label: 'Verified'),
  SearchFilter(id: 'location', icon: Icons.location_on, label: 'Location'),
  SearchFilter(id: 'followers', icon: Icons.group, label: 'Followers'),
  SearchFilter(
      id: 'mutual', icon: Icons.group_add, label: 'Mutual connections'),
];

// Tab options
final List<String> searchTabs = ['People', 'Posts', 'Hashtags', 'Media'];
