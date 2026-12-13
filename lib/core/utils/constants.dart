/// ============================================================================
/// APP CONSTANTS
/// ============================================================================
///
/// Global constants for the Postgram application.
///
import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';

/// ============================================================================

class AppConstants {
  // App metadata
  static const String appName = 'Postgram';
  static const String appDescription = 'Connect. Share. Belong.';
  static const String appVersion = '1.0.0';

  // Firestore collection names
  static const String usersCollection = 'users';
  static const String postsCollection = 'posts';
  static const String commentsCollection = 'comments';
  static const String messagesCollection = 'messages';
  static const String notificationsCollection = 'notifications';
  static const String storiesCollection = 'stories';
  static const String chatsCollection = 'chats';

  // Authentication
  static const int passwordMinLength = 8;
  static const int usernameMinLength = 3;
  static const int usernameMaxLength = 30;
  static const int bioMaxLength = 150;

  // Content limits
  static const int postCaptionMaxLength = 2200;
  static const int commentMaxLength = 1000;
  static const int hashtagMaxCount = 30;
  static const int hashtagMaxLength = 50;

  // Pagination
  static const int defaultPageSize = 20;
  static const int commentsPageSize = 50;
  static const int messagesPageSize = 30;
  static const int searchPageSize = 20;

  // Image and media
  static const int maxImageSize = 10 * 1024 * 1024; // 10MB
  static const int maxVideoSize = 50 * 1024 * 1024; // 50MB
  static const int maxStoryDuration = 15; // seconds
  static const int maxVideoDuration = 60; // seconds

  // Dimensions
  static const double profileImageSize = 100;
  static const double postImageAspectRatio = 1.0;
  static const double storyImageAspectRatio = 9 / 16;

  // Animation durations
  static const Duration animationDuration = Duration(milliseconds: 300);
  static const Duration animationDurationLong = Duration(milliseconds: 500);
  static const Duration splashDuration = Duration(milliseconds: 2000);

  // Debounce durations
  static const Duration searchDebounce = Duration(milliseconds: 300);
  static const Duration typingDebounce = Duration(milliseconds: 100);

  // Timeouts
  static const Duration requestTimeout = Duration(seconds: 30);
  static const Duration connectionTimeout = Duration(seconds: 10);

  // Feature flags
  static const bool enableStories = true;
  static const bool enableReels = true;
  static const bool enableLive = false;
  static const bool enableShopping = false;
  static const bool enableAnalytics = false;

  // API endpoints
  static const String baseApiUrl = 'https://api.postgram.app/v1';
  static const String graphQlEndpoint = 'https://api.postgram.app/graphql';

  // Web URLs
  static const String privacyPolicyUrl = 'https://postgram.app/privacy';
  static const String termsOfServiceUrl = 'https://postgram.app/terms';
  static const String helpCenterUrl = 'https://help.postgram.app';
  static const String communityUrl = 'https://community.postgram.app';

  // Social links
  static const String twitterUrl = 'https://twitter.com/postgram';
  static const String instagramUrl = 'https://instagram.com/postgram';
  static const String facebookUrl = 'https://facebook.com/postgram';

  // App store links
  static const String iosAppStoreUrl = 'https://apps.apple.com/app/postgram';
  static const String androidPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=app.postgram';

  // Deep link prefixes
  static const String deepLinkPrefix = 'https://postgram.app';
  static const String universalLinkPrefix = 'https://postgram.app';

  // Regular expressions
  static final RegExp usernameRegex = RegExp(r'^[a-zA-Z0-9_.]+$');
  static final RegExp hashtagRegex = RegExp(r'#[a-zA-Z0-9_]+');
  static final RegExp mentionRegex = RegExp(r'@[a-zA-Z0-9_.]+');
  static final RegExp urlRegex = RegExp(
    r'^(https?|ftp)://[^\s/$.?#].[^\s]*$',
    caseSensitive: false,
  );
  static final RegExp emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  // Error messages
  static const String invalidUsername =
      'Username must contain only letters, numbers, periods, and underscores';
  static const String usernameTooShort =
      'Username must be at least 3 characters';
  static const String usernameTooLong =
      'Username must be less than 30 characters';
  static const String invalidEmail = 'Please enter a valid email address';
  static const String passwordTooShort =
      'Password must be at least 8 characters';
  static const String invalidUrl = 'Please enter a valid URL';

  // Success messages
  static const String postCreated = 'Post created successfully';
  static const String postUpdated = 'Post updated successfully';
  static const String postDeleted = 'Post deleted successfully';
  static const String commentPosted = 'Comment posted';
  static const String commentDeleted = 'Comment deleted';
  static const String profileUpdated = 'Profile updated successfully';

  // Cache keys
  static const String userCacheKey = 'user_cache';
  static const String settingsCacheKey = 'settings_cache';
  static const String feedCacheKey = 'feed_cache';
  static const String searchHistoryKey = 'search_history';

  // Shared preferences keys
  static const String prefsThemeKey = 'theme';
  static const String prefsLanguageKey = 'language';
  static const String prefsNotificationsKey = 'notifications_enabled';
  static const String prefsFirstLaunchKey = 'first_launch';
  static const String prefsOnboardingKey = 'onboarding_complete';
}

abstract final class AppColors {
  static const Color primary = PostgramColors.primaryViolet;
  static const Color primaryViolet = PostgramColors.primaryViolet;
  static const Color accentPurple = PostgramColors.accentPurple;
  static const Color background = PostgramColors.lightBackground;
  static const Color surface = PostgramColors.whiteSurface;
  static const Color lightBackground = PostgramColors.lightBackground;
  static const Color lightSurface = PostgramColors.lightSurface;
  static const Color whiteSurface = PostgramColors.whiteSurface;
  static const Color deepDark = PostgramColors.deepDark;
  static const Color darkBackground = PostgramColors.deepDark;
  static const Color darkSurface = PostgramColors.darkSurface;
  static const Color darkElevated = PostgramColors.darkElevated;
  static const Color border = PostgramColors.borderLight;
  static const Color borderLight = PostgramColors.borderLight;
  static const Color borderDark = PostgramColors.borderDark;
  static const Color primaryText = PostgramColors.textPrimaryLight;
  static const Color secondaryText = PostgramColors.textSecondaryLight;
  static const Color textPrimaryLight = PostgramColors.textPrimaryLight;
  static const Color textPrimaryDark = PostgramColors.textPrimaryDark;
  static const Color textSecondaryLight = PostgramColors.textSecondaryLight;
  static const Color textSecondaryDark = PostgramColors.textSecondaryDark;
  static const Color textMutedLight = PostgramColors.textMutedLight;
  static const Color textMutedDark = PostgramColors.textMutedDark;
  static const Color success = PostgramColors.success;
  static const Color warning = PostgramColors.warning;
  static const Color error = PostgramColors.error;
  static const Color shadow = PostgramColors.shadowLight;
}

abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class AppCorners {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
}

abstract final class AppTypography {
  static const TextStyle body1 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 15.5,
    height: 1.4,
  );
  static const TextStyle subtitle1 = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle caption = TextStyle(
    fontFamily: 'DMSans',
    fontSize: 12,
    color: PostgramColors.textMutedLight,
  );
}
