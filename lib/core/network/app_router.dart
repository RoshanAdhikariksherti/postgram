import 'dart:io';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

// Import Screen Placeholders / Components
import 'package:postgram/features/onboarding/screens/splash_screen.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_2.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_3.dart';
import 'package:postgram/features/onboarding/screens/permissions_screen.dart';
import 'package:postgram/features/onboarding/screens/welcome_screen.dart';
import 'package:postgram/features/onboarding/screens/crosscheck_showcase_screen.dart';
import 'package:postgram/features/followers/screens/mutual_followers_screen.dart';
import 'package:postgram/features/profiles/screens/profile_replies_screen.dart';
import 'package:postgram/features/profiles/screens/user_profile_view_screen.dart';
import 'package:postgram/features/drafts/models/draft_model.dart';
import 'package:postgram/features/media/screens/avatar_lightbox_screen.dart';
import 'package:postgram/features/posts/screens/multiple_images_picker_screen.dart';
import 'package:postgram/features/posts/screens/gif_picker_screen.dart';
import 'package:postgram/features/posts/screens/select_video_screen.dart';
import 'package:postgram/features/posts/screens/create_post_rich_screen.dart';
import 'package:postgram/features/posts/screens/tag_people_screen.dart';
import 'package:postgram/features/stories/screens/stories_feed_screen.dart';
import 'package:postgram/features/posts/screens/publishing_post_screen.dart';
import 'package:postgram/features/posts/screens/quote_post_screen.dart';
import 'package:postgram/features/comments/screens/reply_post_screen.dart';
import 'package:postgram/features/comments/screens/comments_dark_screen.dart';
import 'package:postgram/features/posts/screens/post_detail_view_screen.dart';
import 'package:postgram/features/posts/screens/post_menu_sheet_screen.dart';
import 'package:postgram/features/onboarding/screens/select_interests_screen.dart';
import 'package:postgram/features/onboarding/models/interest_model.dart';
import 'package:postgram/features/authentication/screens/login_screen.dart';
import 'package:postgram/features/authentication/screens/setup_complete_screen.dart';
import 'package:postgram/features/authentication/screens/session_expired_screen.dart';
import 'package:postgram/features/audio_library/screens/audio_library_screen.dart';
import 'package:postgram/features/authentication/screens/account_setup_screen.dart';
import 'package:postgram/features/authentication/screens/register_screen.dart';
import 'package:postgram/features/authentication/screens/forgot_password_screen.dart';
import 'package:postgram/features/authentication/screens/reset_password_screen.dart';
import 'package:postgram/features/authentication/screens/phone_auth_screen.dart';
import 'package:postgram/features/authentication/screens/choose_username_screen.dart';
import 'package:postgram/features/onboarding/screens/sports_select_screen.dart';
import 'package:postgram/features/onboarding/screens/roles_select_screen.dart';
import 'package:postgram/features/authentication/screens/verification_code_screen.dart';
import 'package:postgram/features/authentication/screens/sms_verify_screen.dart';
import 'package:postgram/features/authentication/screens/set_new_password_screen.dart';
import 'package:postgram/features/authentication/screens/setup_profile_screen.dart';
import 'package:postgram/features/authentication/screens/verify_account_screen.dart';
import 'package:postgram/features/discovery/screens/find_people_screen.dart';
import 'package:postgram/features/discovery/screens/contact_matches_screen.dart';
import 'package:postgram/features/drafts/screens/drafts_screen.dart';
import 'package:postgram/features/authentication/screens/verify_email_screen.dart';
import 'package:postgram/features/settings/screens/account_settings_screen.dart';
import 'package:postgram/features/settings/screens/feed_preferences_screen.dart';
import 'package:postgram/features/settings/screens/settings_screen.dart';
import 'package:postgram/features/settings/screens/security_settings_screens.dart';
import 'package:postgram/features/settings/screens/privacy_settings_screens.dart';
import 'package:postgram/features/settings/screens/appearance_settings_screens.dart';
import 'package:postgram/features/settings/screens/language_settings_screens.dart';
import 'package:postgram/features/settings/screens/data_storage_screens.dart'
    as ds;
import 'package:postgram/features/settings/screens/account_screens.dart';
import 'package:postgram/features/settings/screens/help_support_screens.dart';
import 'package:postgram/features/channels/screens/channel_home_screen.dart';
import 'package:postgram/features/channels/screens/channel_post_composer_screen.dart';
import 'package:postgram/features/channels/screens/channel_invite_screen.dart';
import 'package:postgram/features/channels/screens/channel_settings_screens.dart';
import 'package:postgram/features/channels/screens/channel_members_screens.dart';
import 'package:postgram/features/channels/screens/channel_moderation_screens.dart';
import 'package:postgram/features/channels/screens/channel_search_screen.dart';
import 'package:postgram/features/bookmarks/screens/bookmarks_screen.dart';
import 'package:postgram/features/bookmarks/screens/saved_grid_screen.dart';
import 'package:postgram/features/bookmarks/screens/saved_reels_screen.dart';
import 'package:postgram/features/market/screens/market_screen.dart';
import 'package:postgram/features/shop/screens/create_shop_screen.dart';
import 'package:postgram/features/shop/screens/shop_buyer_orders_screen.dart';
import 'package:postgram/features/shop/screens/shop_cart_screen.dart';
import 'package:postgram/features/shop/screens/shop_dashboard_screen.dart';
import 'package:postgram/features/shop/screens/shop_home_screen.dart';
import 'package:postgram/features/shop/screens/shop_product_detail_screen.dart';
import 'package:postgram/features/shop/screens/shop_profile_screen.dart';
import 'package:postgram/features/feed/screens/latest_feed_screen.dart';
import 'package:postgram/features/feed/screens/feed_analytics_screen.dart';
import 'package:postgram/features/feed/screens/filter/filter_feed_screen.dart';
import 'package:postgram/features/posts/screens/create_post_screen.dart';
import 'package:postgram/features/posts/screens/post_detail_screen.dart';
import 'package:postgram/features/posts/widgets/post_deep_link_route.dart';
import 'package:postgram/features/posts/screens/schedule_post_screen.dart';
import 'package:postgram/features/posts/screens/post_insights_screen.dart';
import 'package:postgram/features/posts/screens/publish_success_screen.dart';
import 'package:postgram/features/posts/screens/audience_selection_screen.dart';

import 'package:postgram/features/posts/screens/audience_selection_screen.dart'
    show AudienceSelectionScreen, AudienceType;
import 'package:postgram/features/posts/screens/scheduled_posts_screen.dart';
import 'package:postgram/features/posts/screens/reposts_screen.dart';
import 'package:postgram/core/debug/screens_gallery.dart';
import 'package:postgram/features/editor/screens/photo_editor_screen.dart';
import 'package:postgram/features/profiles/models/profile_media_model.dart';
import 'package:postgram/features/profiles/screens/profile_media_screen.dart';
import 'package:postgram/features/editor/screens/video_editor_screen.dart';
import 'package:postgram/features/polls/screens/poll_editor_screen.dart';
import 'package:postgram/features/polls/screens/create_poll_screen.dart';
import 'package:postgram/features/polls/screens/polls_screen.dart';
import 'package:postgram/features/profile/screens/add_link_screen.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/shared/models/community_model.dart';
import 'package:postgram/features/posts/screens/add_location_screen.dart';
import 'package:postgram/features/messaging/screens/chat_list_screen.dart';
import 'package:postgram/features/messaging/screens/chat_detail_screen.dart';
import 'package:postgram/features/comments/screens/comments_screen.dart';
import 'package:postgram/features/search/screens/search_screen.dart';
import 'package:postgram/features/messaging/screens/new_chat_screen.dart';
import 'package:postgram/features/groups/screens/create_group_screen.dart';
import 'package:postgram/features/groups/screens/group_detail_screen.dart';
import 'package:postgram/features/groups/screens/group_members_screens.dart'
    as group_members;
import 'package:postgram/features/groups/screens/group_media_screens.dart'
    as group_media;
import 'package:postgram/features/groups/screens/group_invite_members_screen.dart'
    as group_invite;
import 'package:postgram/features/groups/screens/group_join_requests_screen.dart'
    as group_requests;
import 'package:postgram/features/groups/screens/group_settings_screens.dart'
    as group_settings;
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/features/channels/screens/create_channel_screen.dart';
import 'package:postgram/features/communities/screens/create_community_screen.dart';
import 'package:postgram/features/stories/screens/create_story_screen.dart';
import 'package:postgram/features/groups/screens/groups_screen.dart';
import 'package:postgram/features/channels/screens/channels_screen.dart';
import 'package:postgram/features/communities/screens/communities_screen.dart';
import 'package:postgram/features/stories/screens/stories_screen.dart';
import 'package:postgram/features/stories/screens/stories_discovery_screen.dart';
import 'package:postgram/features/stories/screens/story_audience_screen.dart';
import 'package:postgram/features/stories/screens/story_archive_screen.dart';
import 'package:postgram/features/stories/screens/story_insights_screen.dart';
import 'package:postgram/features/stories/screens/story_viewers_screen.dart';
import 'package:postgram/features/stories/screens/question_sticker_screen.dart';
import 'package:postgram/features/trending/screens/topic_detail_screen.dart';
import 'package:postgram/features/story_highlights/screens/story_highlights_main_screen.dart'
    show StoryHighlightsMainScreen;
import 'package:postgram/features/notes/screens/notes_screen.dart';
import 'package:postgram/features/story_highlights/screens/new_highlight_screen.dart';
import 'package:postgram/features/notifications/screens/notifications_screen.dart';
import 'package:postgram/features/profiles/screens/edit_cover_screen.dart';
import 'package:postgram/features/profiles/screens/edit_profile_photo_screen.dart';
import 'package:postgram/features/profiles/screens/edit_profile_screen.dart';
import 'package:postgram/features/profiles/screens/pinned/pinned_posts_screen.dart';
import 'package:postgram/features/profiles/screens/profile_screen.dart';
import 'package:postgram/features/profiles/screens/blocked_accounts_screen.dart';
import 'package:postgram/features/profile/screens/settings/profile_settings_screen.dart';
import 'package:postgram/features/profiles/screens/username_profile_route.dart';
import 'package:postgram/features/live/screens/live_stream_viewer_screen.dart';
import 'package:postgram/features/live/screens/live_streams_screen.dart';
import 'package:postgram/features/reels/screens/reel_viewer_screen.dart';
import 'package:postgram/features/reels/screens/reels_feed_screen.dart';
import 'package:postgram/features/reels/screens/reels_analytics_screen.dart';
import 'package:postgram/features/hashtags/screens/hashtag_detail_screen.dart';
import 'package:postgram/features/video_calling/screens/one_to_one_call_screen.dart';
import 'package:postgram/features/video_calling/screens/new_call_screen.dart';
import 'package:postgram/core/widgets/responsive_shell.dart';

// UIUX feature screens
import 'package:postgram/features/calls/screens/calls_hub_screen.dart';
import 'package:postgram/features/calls/screens/call_history_screen.dart';
import 'package:postgram/features/calls/screens/call_permissions_screen.dart';
import 'package:postgram/features/calls/screens/call_settings_screen.dart';
import 'package:postgram/features/calls/screens/blocked_callers_screen.dart';
import 'package:postgram/features/calls/screens/call_participants_screen.dart';
import 'package:postgram/features/calls/screens/active_call_screen.dart';
import 'package:postgram/features/calls/screens/group_call_screen.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/communities/screens/community_detail_screen.dart';
import 'package:postgram/features/communities/screens/community_rules_screen.dart';
import 'package:postgram/features/communities/screens/community_settings_screens.dart';
import 'package:postgram/features/communities/screens/community_extra_screens.dart';
import 'package:postgram/features/collections/screens/collections_screens.dart';
import 'package:postgram/features/notifications/screens/notification_variants_screens.dart';
import 'package:postgram/shared/models/notification_model.dart';
import 'package:postgram/features/creator/screens/creator_screens.dart';
import 'package:postgram/features/live/screens/live_extra_screens.dart';
import 'package:postgram/features/live/screens/live_summary_screen.dart';
import 'package:postgram/features/live/screens/live_invite_guests_screen.dart';
import 'package:postgram/features/media/screens/media_admin_screens.dart';
import 'package:postgram/features/reels/screens/reel_publish_screen.dart';
import 'package:postgram/features/reels/screens/reels_screen.dart'
    show ReelsScreen, FullScreenReelsViewer;
import 'package:postgram/features/reels/screens/reel_camera_screen.dart';
import 'package:postgram/features/reels/screens/reel_sound_screen.dart';
import 'package:postgram/features/reels/models/reel_sound_model.dart';
import 'package:postgram/features/stories/screens/story_text_editor_screen.dart';
import 'package:postgram/features/stories/screens/story_sticker_picker_screen.dart';
import 'package:postgram/features/stories/screens/new_story_screen.dart';

// New Feature Imports
import 'package:postgram/features/trending/screens/trending_topics_screen.dart';
import 'package:postgram/features/trending/screens/trending_hashtags_screen.dart';
import 'package:postgram/features/discovery/screens/suggested_for_you_screen.dart';
import 'package:postgram/features/discovery/screens/popular_accounts_screen.dart';
import 'package:postgram/features/search/screens/recent_searches_screen.dart';
import 'package:postgram/features/search/screens/search_results_media_screen.dart';
import 'package:postgram/features/search/screens/search_results_posts_screen.dart';
import 'package:postgram/features/search/screens/search_hashtags_dark_screen.dart';
import 'package:postgram/features/followers/screens/followers_screen.dart';
import 'package:postgram/features/followers/screens/following_screen.dart';
import 'package:postgram/features/followers/screens/follow_requests_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_setup_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_verify_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_login_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_backup_codes_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_manage_screen.dart';
import 'package:postgram/features/two_factor_auth/models/two_factor_auth_model.dart';
import 'package:postgram/features/sessions_management/screens/sessions_list_screen.dart';
import 'package:postgram/features/sessions_management/screens/session_detail_screen.dart';
import 'package:postgram/features/sessions_management/models/session_model.dart';
import 'package:postgram/features/sessions_management/screens/sessions_statistics_screen.dart';
import 'package:postgram/features/sessions_management/screens/sessions_settings_screen.dart';
import 'package:postgram/screens/close_friends_screen.dart';
import 'package:postgram/screens/complete_profile_screen.dart';
import 'package:postgram/screens/hashtag_suggestions_screen.dart';
import 'package:postgram/screens/video_creation_screen.dart';
import 'package:postgram/features/story_highlights/screens/story_highlights_screen.dart'
    show StoryHighlightsScreen, StoryHighlightsEditScreen;
import 'package:postgram/features/story_highlights/screens/story_highlight_viewer_screen.dart'
    show StoryHighlightViewerScreen, StoryHighlightCategoryScreen;
import 'package:postgram/features/profiles/screens/blocked_profile_screen.dart';
import 'package:postgram/features/settings/screens/legal_safety_screens.dart';
import 'package:postgram/features/system/screens/system_screens.dart';
import 'package:postgram/core/theme/design_tokens.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'shell',
);

T? _typedExtra<T>(Object? extra) => extra is T ? extra : null;

T? _extraValue<T>(Object? extra, String key) {
  if (extra is! Map) return null;
  final value = extra[key];
  return value is T ? value : null;
}

List<T> _extraList<T>(Object? extra, String key) {
  if (extra is! Map) return [];
  final value = extra[key];
  return value is List ? value.whereType<T>().toList() : [];
}

List<T>? _optionalExtraList<T>(Object? extra, String key) {
  if (extra is! Map) return null;
  final value = extra[key];
  return value is List ? value.whereType<T>().toList() : null;
}

List<String> _stringList(Object? value) {
  return value is List ? value.whereType<String>().toList() : [];
}

T _enumFromName<T extends Enum>(String? value, List<T> values, T fallback) {
  if (value != null) {
    for (final candidate in values) {
      if (candidate.name == value || candidate.toString() == value) {
        return candidate;
      }
    }
  }
  return fallback;
}

T? _extraEnum<T extends Enum>(Object? extra, String key, List<T> values) {
  final value = _extraValue<T>(extra, key);
  if (value != null) return value;
  final rawValue = extra is Map ? extra[key] : null;
  if (rawValue == null) return null;
  final name = rawValue.toString();
  for (final candidate in values) {
    if (candidate.name == name || candidate.toString() == name) {
      return candidate;
    }
  }
  return null;
}

class AppRouter {
  static const _publicPaths = [
    '/',
    '/welcome',
    '/onboarding',
    '/login',
    '/register',
    '/phone-auth',
    '/forgot-password',
    '/reset-password',
    '/verify-email',
    '/verification-code',
    '/sms-verify',
    '/set-new-password',
    '/session-expired',
    '/system',
    '/settings/terms',
    '/settings/privacy-policy',
    '/settings/community-guidelines',
    '/crosscheck-ui',
    '/crosscheck',
    '/mutual-followers',
    '/profile-replies',
    '/user-profile',
    '/avatar-lightbox',
    '/multiple-images',
    '/gif-picker',
    '/select-video',
    '/create-poll',
    '/create-post-rich',
    '/tag-people',
    '/stories-feed',
    '/schedule-post-preview',
    '/publishing-post',
    '/quote-post',
    '/reply-post',
    '/comments-dark',
    '/post-detail-view',
    '/post-menu-sheet',
    '/scheduled-posts',
    '/reposts',
    '/bookmarks',
    '/filter-feed',
    '/add-link',
  ];

  /// Screen-view analytics: feeds Crashlytics breadcrumbs once Analytics
  /// and Crashlytics are linked in the Firebase console.
  static final FirebaseAnalyticsObserver analyticsObserver =
      FirebaseAnalyticsObserver(
        analytics: FirebaseAnalytics.instance,
        nameExtractor: _analyticsScreenName,
      );

  /// Lets video-playing screens (reels feed, etc.) pause playback when another
  /// route is pushed on top of them and resume when it pops back.
  static final RouteObserver<PageRoute<void>> routeObserver =
      RouteObserver<PageRoute<void>>();

  /// GoRouter only fills [RouteSettings.name] for explicitly named routes, so
  /// most pages would report an empty screen name (the Analytics SDK then
  /// logs `Invalid screen name length`). Fall back to the current location so
  /// every screen view carries a meaningful, non-empty name.
  static String? _analyticsScreenName(RouteSettings settings) {
    final name = settings.name;
    if (name != null && name.isNotEmpty) return name;
    try {
      final path = router.routerDelegate.currentConfiguration.uri.path;
      if (path.isNotEmpty) return path;
    } catch (_) {
      // Router not ready yet (e.g. the very first push); use a stable label.
    }
    return 'screen';
  }

  static final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    observers: [analyticsObserver, routeObserver],
    initialLocation: '/',
    errorBuilder: (context, state) =>
        PageNotFoundScreen(location: state.uri.toString()),
    redirect: (context, state) {
      final loggedIn = FirebaseAuth.instance.currentUser != null;
      final location = state.uri.path;
      final isPublic = _publicPaths.any(
        (p) => location == p || location.startsWith('$p/'),
      );
      if (!loggedIn && !isPublic) return '/login';
      return null;
    },
    routes: [
      if (kDebugMode) ...debugScreenRoutes,
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      if (kDebugMode) ...[
        GoRoute(
          path: '/crosscheck-ui',
          builder: (context, state) => const CrosscheckShowcaseScreen(),
        ),
        GoRoute(
          path: '/crosscheck',
          builder: (context, state) => const CrosscheckShowcaseScreen(),
        ),
      ],
      GoRoute(
        path: '/mutual-followers',
        builder: (context, state) => const MutualFollowersScreen(),
      ),
      GoRoute(
        path: '/profile/:uid/mutual-followers',
        builder: (context, state) =>
            MutualFollowersScreen(targetUid: state.pathParameters['uid'] ?? ''),
      ),
      GoRoute(
        path: '/profile-replies',
        builder: (context, state) => const ProfileRepliesScreen(),
      ),
      GoRoute(
        path: '/user-profile',
        builder: (context, state) {
          final extra = state.extra;
          final uid = extra is Map<String, dynamic>
              ? (extra['uid']?.toString() ?? '')
              : (extra is String
                    ? extra
                    : (state.uri.queryParameters['uid'] ?? ''));
          return UserProfileViewScreen(uid: uid);
        },
      ),
      GoRoute(
        path: '/avatar-lightbox',
        builder: (context, state) => AvatarLightboxScreen(
          userName: _extraValue<String>(state.extra, 'userName') ?? '',
          userHandle: _extraValue<String>(state.extra, 'userHandle') ?? '',
          caption: _extraValue<String>(state.extra, 'caption') ?? '',
          location: _extraValue<String>(state.extra, 'location') ?? '',
          imageUrl: _extraValue<String>(state.extra, 'imageUrl'),
        ),
      ),
      GoRoute(
        path: '/multiple-images',
        builder: (context, state) => const MultipleImagesPickerScreen(),
      ),
      GoRoute(
        path: '/gif-picker',
        builder: (context, state) => const GifPickerScreen(),
      ),
      GoRoute(
        path: '/select-video',
        builder: (context, state) => const SelectVideoScreen(),
      ),
      GoRoute(
        path: '/create-poll',
        builder: (context, state) => PollEditorScreen(
          imageUrl: _extraValue<String>(state.extra, 'imageUrl'),
        ),
      ),
      GoRoute(
        path: '/create-post-rich',
        builder: (context, state) => const CreatePostRichScreen(),
      ),
      GoRoute(
        path: '/tag-people',
        builder: (context, state) => TagPeopleScreen(
          previewImageUrl: _extraValue<String>(state.extra, 'previewImageUrl'),
          previewImageFile: _extraValue<XFile>(state.extra, 'previewImageFile'),
        ),
      ),
      GoRoute(
        path: '/stories-feed',
        builder: (context, state) => const StoriesFeedScreen(),
      ),
      GoRoute(
        path: '/schedule-post-preview',
        builder: (context, state) => const SchedulePostScreen(),
      ),
      GoRoute(
        path: '/publishing-post',
        builder: (context, state) => PublishingPostScreen(
          post:
              _typedExtra<PostModel>(state.extra) ??
              _extraValue<PostModel>(state.extra, 'post'),
          publishJob: state.extra is PublishJob
              ? state.extra as PublishJob
              : _extraValue<PublishJob>(state.extra, 'publishJob'),
        ),
      ),
      GoRoute(
        path: '/quote-post',
        builder: (context, state) =>
            QuotePostScreen(postId: state.uri.queryParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/reply-post',
        builder: (context, state) => ReplyPostScreen(
          postId: state.uri.queryParameters['id'],
          parentCommentId: state.uri.queryParameters['parentCommentId'],
          replyToUsername: state.uri.queryParameters['replyTo'],
        ),
      ),
      GoRoute(
        path: '/comments-dark',
        builder: (context, state) => CommentsDarkScreen(
          postId: state.uri.queryParameters['id'],
        ),
      ),
      GoRoute(
        path: '/post-detail-view',
        builder: (context, state) =>
            PostDetailViewScreen(postId: state.uri.queryParameters['id']),
      ),
      GoRoute(
        path: '/post-menu-sheet',
        builder: (context, state) =>
            PostMenuSheetScreen(post: _typedExtra<PostModel>(state.extra)),
      ),
      GoRoute(
        path: '/reposts',
        builder: (context, state) => RepostsScreen(
          postId: state.uri.queryParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/account-setup',
        builder: (context, state) => const AccountSetupScreen(),
      ),
      GoRoute(
        path: '/select-interests',
        builder: (context, state) => SelectInterestsScreen(
          initialTopics: _optionalExtraList<InterestTopic>(
            state.extra,
            'initialTopics',
          ),
          maxSelections: _extraValue<int>(state.extra, 'maxSelections') ?? 5,
          onContinue: _extraValue<VoidCallback>(state.extra, 'onContinue'),
          onSelectionChanged: _extraValue<ValueChanged<List<InterestTopic>>>(
            state.extra,
            'onSelectionChanged',
          ),
        ),
      ),
      GoRoute(
        path: '/setup-complete',
        builder: (context, state) => SetupCompleteScreen(
          userPhotoUrl: _extraValue<String>(state.extra, 'userPhotoUrl'),
          userDisplayName: _extraValue<String>(state.extra, 'userDisplayName'),
          userUsername: _extraValue<String>(state.extra, 'userUsername'),
        ),
      ),
      GoRoute(
        path: '/audio-library',
        builder: (context, state) => const AudioLibraryScreen(),
      ),
      GoRoute(
        path: '/hashtag/:name',
        builder: (context, state) =>
            HashtagDetailScreen(hashtag: state.pathParameters['name'] ?? ''),
      ),
      GoRoute(
        path: '/post/:postId',
        builder: (context, state) {
          final post =
              _typedExtra<PostModel>(state.extra) ??
              _extraValue<PostModel>(state.extra, 'post');
          if (post != null) {
            return PostDetailScreen(post: post);
          }
          return PostDeepLinkRoute(
            postId: state.pathParameters['postId'] ?? '',
          );
        },
      ),
      GoRoute(
        path: '/add-location',
        builder: (context, state) => const AddLocationScreen(),
      ),
      GoRoute(
        path: '/add-link',
        builder: (context, state) => AddLinkScreen(
          initialUrl: _extraValue<String>(state.extra, 'initialUrl'),
          onLinkAdded: _extraValue<VoidCallback>(state.extra, 'onLinkAdded'),
        ),
      ),
      GoRoute(
        path: '/profile/:uid/pinned',
        builder: (context, state) {
          final uid = state.pathParameters['uid'] ?? '';
          return PinnedPostsScreen(
            userId: uid,
            username: _extraValue<String>(state.extra, 'username') ?? uid,
            displayName:
                _extraValue<String>(state.extra, 'displayName') ?? 'User',
            pinnedPosts: _extraList<PostModel>(state.extra, 'pinnedPosts'),
          );
        },
      ),
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionsScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/find-people',
        builder: (context, state) => const FindPeopleScreen(),
      ),
      GoRoute(
        path: '/contact-matches',
        builder: (context, state) => const ContactMatchesScreen(),
      ),
      GoRoute(
        path: '/phone-auth',
        builder: (context, state) => const PhoneAuthScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => ResetPasswordScreen(
          token:
              _extraValue<String>(state.extra, 'token') ??
              state.uri.queryParameters['token'],
          email:
              _extraValue<String>(state.extra, 'email') ??
              state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        path: '/choose-username',
        builder: (context, state) => ChooseUsernameScreen(
          displayName: _extraValue<String>(state.extra, 'displayName'),
        ),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => VerifyEmailScreen(
          email:
              _extraValue<String>(state.extra, 'email') ??
              state.uri.queryParameters['email'] ??
              '',
          displayName: _extraValue<String>(state.extra, 'displayName'),
        ),
      ),
      GoRoute(
        path: '/session-expired',
        builder: (context, state) => const SessionExpiredScreen(),
      ),

      // Followers/Following Routes
      GoRoute(
        path: '/profile/:uid/media',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? const {};
          return ProfileMediaScreen(
            uid: state.pathParameters['uid'] ?? '',
            username: extra['username'] as String? ?? '',
            displayName: extra['displayName'] as String?,
            avatarUrl: extra['avatarUrl'] as String?,
            stats: ProfileStats(
              postsCount: extra['postsCount'] as int? ?? 0,
              followersCount: extra['followersCount'] as int? ?? 0,
              followingCount: extra['followingCount'] as int? ?? 0,
              mediaCount: extra['mediaCount'] as int? ?? 0,
            ),
          );
        },
      ),
      GoRoute(
        path: '/profile/:uid/followers',
        builder: (context, state) {
          final uid = state.pathParameters['uid'] ?? '';
          return FollowersScreen(uid: uid, showFollowers: true);
        },
      ),
      GoRoute(
        path: '/profile/:uid/following',
        builder: (context, state) {
          final uid = state.pathParameters['uid'] ?? '';
          return FollowingScreen(uid: uid);
        },
      ),
      GoRoute(
        path: '/follow-requests',
        builder: (context, state) => const FollowRequestsScreen(),
      ),
      GoRoute(
        path: '/followers',
        builder: (context, state) {
          final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
          if (uid.isEmpty) {
            return const LoginScreen();
          }
          return FollowersScreen(uid: uid, showFollowers: true);
        },
      ),

      // 2FA Routes
      GoRoute(
        path: '/settings/two-factor/setup',
        builder: (context, state) => const TwoFactorSetupScreen(),
      ),
      GoRoute(
        path: '/settings/two-factor/verify',
        builder: (context, state) {
          final method =
              _typedExtra<TwoFactorMethod>(state.extra) ??
              _extraEnum(state.extra, 'method', TwoFactorMethod.values) ??
              _enumFromName(
                state.uri.queryParameters['method'],
                TwoFactorMethod.values,
                TwoFactorMethod.totp,
              );
          final step =
              _extraEnum(state.extra, 'step', TwoFactorSetupStep.values) ??
              _enumFromName(
                state.uri.queryParameters['step'],
                TwoFactorSetupStep.values,
                TwoFactorSetupStep.verifySetup,
              );
          return TwoFactorVerifyScreen(method: method, step: step);
        },
      ),
      GoRoute(
        path: '/settings/two-factor/backup-codes',
        builder: (context, state) {
          final backupCodes = state.extra is List
              ? _stringList(state.extra)
              : _extraList<String>(state.extra, 'backupCodes');
          final step =
              _extraEnum(state.extra, 'step', TwoFactorSetupStep.values) ??
              _enumFromName(
                state.uri.queryParameters['step'],
                TwoFactorSetupStep.values,
                TwoFactorSetupStep.complete,
              );
          return TwoFactorBackupCodesScreen(
            backupCodes: backupCodes,
            step: step,
          );
        },
      ),
      GoRoute(
        path: '/two-factor-challenge',
        builder: (context, state) => const TwoFactorLoginScreen(),
      ),
      GoRoute(
        path: '/settings/two-factor/manage',
        builder: (context, state) => const TwoFactorManageScreen(),
      ),

      // Sessions Management Routes
      GoRoute(
        path: '/settings/sessions',
        builder: (context, state) => const SessionsListScreen(),
      ),
      GoRoute(
        path: '/settings/sessions/detail',
        builder: (context, state) => SessionDetailScreen(
          session: state.extra is SessionModel
              ? state.extra as SessionModel
              : null,
        ),
      ),
      GoRoute(
        path: '/settings/sessions/statistics',
        builder: (context, state) => const SessionsStatisticsScreen(),
      ),
      GoRoute(
        path: '/settings/sessions/settings',
        builder: (context, state) => const SessionsSettingsScreen(),
      ),

      // Keep this root-level publish route ahead of the shell's
      // `/reels/:reelId` route so `publish` is not treated as a reel ID.
      GoRoute(
        path: '/reels/publish',
        builder: (context, state) => ReelPublishScreen(
          videoPath:
              _extraValue<String>(state.extra, 'videoPath') ??
              (state.extra is String ? state.extra as String : null),
          effect: _extraValue<String>(state.extra, 'effect'),
          speed: _extraValue<double>(state.extra, 'speed'),
          musicId: _extraValue<String>(state.extra, 'musicId'),
          musicName: _extraValue<String>(state.extra, 'musicName'),
          musicArtist: _extraValue<String>(state.extra, 'musicArtist'),
          musicUrl: _extraValue<String>(state.extra, 'musicUrl'),
          duetOfReelId: _extraValue<String>(state.extra, 'duetOfReelId'),
          replyToCommentId:
              _extraValue<String>(state.extra, 'replyToCommentId'),
        ),
      ),

      // Main shell layout with responsive bottom navigation / web sidebar
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return ResponsiveShell(child: child);
        },
        routes: [
          GoRoute(
            path: '/messaging',
            builder: (context, state) => const ChatListScreen(),
          ),
          GoRoute(
            path: '/home',
            builder: (context, state) => const LatestFeedScreen(),
          ),
          GoRoute(
            path: '/filter-feed',
            builder: (context, state) => const FilterFeedScreen(),
          ),
          GoRoute(
            path: '/following',
            builder: (context, state) {
              final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
              if (uid.isEmpty) {
                return const LoginScreen();
              }
              return FollowingScreen(uid: uid);
            },
          ),
          GoRoute(
            path: '/highlights/new',
            builder: (context, state) => NewHighlightScreen(
              initialStoryIds: state.extra is List<String>
                  ? state.extra as List<String>
                  : [],
            ),
          ),
          GoRoute(
            path: '/highlights/:highlightId/edit',
            builder: (context, state) => NewHighlightScreen(
              highlightId: state.pathParameters['highlightId'],
            ),
          ),
          GoRoute(
            path: '/reels',
            builder: (context, state) => const ReelsFeedScreen(),
          ),
          GoRoute(
            path: '/reels/camera',
            builder: (context, state) => ReelCameraScreen(
              musicId: _extraValue<String>(state.extra, 'musicId'),
              musicName: _extraValue<String>(state.extra, 'musicName'),
              musicArtist: _extraValue<String>(state.extra, 'musicArtist'),
              musicUrl: _extraValue<String>(state.extra, 'musicUrl'),
              duetOfReelId: _extraValue<String>(state.extra, 'duetOfReelId'),
              duetVideoUrl: _extraValue<String>(state.extra, 'duetVideoUrl'),
              replyToCommentId:
                  _extraValue<String>(state.extra, 'replyToCommentId'),
              replyCommentText:
                  _extraValue<String>(state.extra, 'replyCommentText'),
            ),
          ),
          GoRoute(
            path: '/reels/sound/:soundId',
            builder: (context, state) => ReelSoundScreen(
              soundId: state.pathParameters['soundId'] ?? '',
              initialSound: state.extra is ReelSound
                  ? state.extra as ReelSound
                  : null,
            ),
          ),
          GoRoute(
            path: '/reels/legacy',
            builder: (context, state) => const ReelsScreen(),
          ),
          GoRoute(
            path: '/reels/fullscreen',
            builder: (context, state) => const FullScreenReelsViewer(),
          ),
          GoRoute(
            path: '/reels/:reelId',
            builder: (context, state) =>
                ReelViewerScreen(reelId: state.pathParameters['reelId'] ?? ''),
          ),
          GoRoute(
            path: '/live',
            builder: (context, state) => const LiveStreamsScreen(),
          ),
          // Static /live/* routes MUST precede '/live/:liveId' so GoRouter
          // doesn't shadow them (streamId='go'/'schedule' PERMISSION_DENIED).
          GoRoute(
            path: '/live/go',
            builder: (context, state) =>
                GoLiveScreen(streamId: state.uri.queryParameters['streamId']),
          ),
          GoRoute(
            path: '/live/schedule',
            builder: (context, state) => const LiveScheduleScreen(),
          ),
          GoRoute(
            path: '/live/:liveId',
            builder: (context, state) {
              // Defence in depth: some go_router versions let the dynamic segment
              // swallow /live/go and /live/schedule, opening the viewer with
              // streamId go and failing with PERMISSION_DENIED.
              switch (state.pathParameters['liveId']) {
                case 'go':
                  return GoLiveScreen(
                    streamId: state.uri.queryParameters['streamId'],
                  );
                case 'schedule':
                  return const LiveScheduleScreen();
              }
              return LiveStreamViewerScreen(
                streamId: state.pathParameters['liveId'] ?? '',
              );
            },
          ),
          GoRoute(
            path: '/market',
            builder: (context, state) => MarketScreen(
              initialMode: state.uri.queryParameters['mode'],
            ),
          ),
          GoRoute(
            path: '/shops',
            builder: (context, state) => const ShopHomeScreen(),
          ),
          GoRoute(
            path: '/shops/create',
            builder: (context, state) => const CreateShopScreen(),
          ),
          GoRoute(
            path: '/shops/cart',
            builder: (context, state) => const ShopCartScreen(),
          ),
          GoRoute(
            path: '/shops/orders',
            builder: (context, state) => const ShopBuyerOrdersScreen(),
          ),
          GoRoute(
            path: '/shops/:shopId',
            builder: (context, state) => ShopProfileScreen(
              shopId: state.pathParameters['shopId'] ?? '',
            ),
          ),
          GoRoute(
            path: '/shops/:shopId/dashboard',
            builder: (context, state) => ShopDashboardScreen(
              shopId: state.pathParameters['shopId'] ?? '',
            ),
          ),
          GoRoute(
            path: '/shops/:shopId/products/:productId',
            builder: (context, state) => ShopProductDetailScreen(
              shopId: state.pathParameters['shopId'] ?? '',
              productId: state.pathParameters['productId'] ?? '',
            ),
          ),
          GoRoute(
            path: '/create-post',
            builder: (context, state) => CreatePostScreen(
              initialVideo: _extraValue<File>(state.extra, 'video'),
              initialFiles: _extraValue<List<File>>(state.extra, 'files'),
              initialDraft: _typedExtra<DraftModel>(state.extra),
              initialAudience: _extraValue<AudienceType>(state.extra, 'audience'),
            ),
          ),
          GoRoute(
            path: '/polls/editor',
            builder: (context, state) {
              final imageUrl =
                  _typedExtra<String>(state.extra) ??
                  _extraValue<String>(state.extra, 'imageUrl');
              final attach = _extraValue<bool>(state.extra, 'attach') ?? false;
              return PollEditorScreen(imageUrl: imageUrl, attachToPost: attach);
            },
          ),
          GoRoute(
            path: '/close-friends',
            builder: (context, state) => const CloseFriendsScreen(),
          ),
          GoRoute(
            path: '/complete-profile',
            builder: (context, state) => const CompleteProfileScreen(),
          ),
          GoRoute(
            path: '/hashtags',
            builder: (context, state) => const HashtagSuggestionsScreen(),
          ),
          GoRoute(
            path: '/video-creation',
            builder: (context, state) => const VideoCreationScreen(),
          ),
          GoRoute(
            path: '/drafts',
            builder: (context, state) => const DraftsScreen(),
          ),
          GoRoute(
            path: '/audience-selection',
            builder: (context, state) => AudienceSelectionScreen(
              initialSelection: _extraValue<AudienceType>(
                state.extra,
                'initialSelection',
              ),
              onSelectionChanged: _extraValue<Function(AudienceType)>(
                state.extra,
                'onSelectionChanged',
              ),
            ),
          ),
          GoRoute(
            path: '/post/:postId/insights',
            builder: (context, state) {
              final postId = state.pathParameters['postId'] ?? '';
              return PostInsightsScreen(
                postId: postId,
                post: _extraValue<PostModel>(state.extra, 'post'),
              );
            },
          ),
          GoRoute(
            path: '/schedule-post',
            builder: (context, state) {
              final post =
                  _extraValue<PostModel>(state.extra, 'post') ??
                  _typedExtra<PostModel>(state.extra);
              if (post == null) {
                return const _RouteErrorScreen(
                  message: 'Choose a post before scheduling it.',
                );
              }
              return SchedulePostScreen(
                post: post,
                imageUrl: _extraValue<String>(state.extra, 'imageUrl'),
                mediaUrls: _optionalExtraList<String>(state.extra, 'mediaUrls'),
              );
            },
          ),
          GoRoute(
            path: '/scheduled-posts',
            builder: (context, state) => const ScheduledPostsScreen(),
          ),
          GoRoute(
            path: '/post/:postId/reposts',
            builder: (context, state) {
              final postId = state.pathParameters['postId'] ?? '';
              return RepostsScreen(postId: postId);
            },
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) {
              final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
              if (uid.isEmpty) {
                return const _RouteErrorScreen(
                  message: 'Sign in to see your profile.',
                );
              }
              return ProfileScreen(uid: uid);
            },
          ),
          GoRoute(
            path: '/profile/:uid',
            builder: (context, state) =>
                ProfileScreen(uid: state.pathParameters['uid'] ?? ''),
          ),
          // Mentions link to a username; the route resolves it to a user id.
          GoRoute(
            path: '/u/:username',
            builder: (context, state) => UsernameProfileRoute(
              username: state.pathParameters['username'] ?? '',
            ),
          ),
          GoRoute(
            path: '/profile/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          // Primary destinations moved into the shell so they render with the
          // responsive sidebar (desktop) / rail (tablet) instead of a standalone
          // mobile bottom bar. Their sub/detail routes stay top-level.
          GoRoute(
            path: '/search',
            builder: (context, state) => const SearchScreen(),
          ),
          GoRoute(
            path: '/bookmarks',
            builder: (context, state) => const BookmarksScreen(),
          ),
          GoRoute(
            path: '/trending',
            builder: (context, state) => const TrendingTopicsScreen(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: '/groups',
            builder: (context, state) => const GroupsScreen(),
          ),
          GoRoute(
            path: '/channels',
            builder: (context, state) => const ChannelsScreen(),
          ),
          GoRoute(
            path: '/communities',
            builder: (context, state) => const CommunitiesScreen(),
          ),
          GoRoute(
            path: '/communities/topic/:topic',
            builder: (context, state) =>
                CommunitiesScreen(topic: state.pathParameters['topic']),
          ),
        ],
      ),

      // Core destinations
      GoRoute(
        path: '/profile-settings',
        builder: (context, state) => const ProfileSettingsScreen(),
      ),
      GoRoute(
        path: '/edit-profile',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/edit-profile-photo',
        builder: (context, state) => EditProfilePhotoScreen(
          currentPhotoUrl: _extraValue<String>(state.extra, 'currentPhotoUrl'),
        ),
      ),
      GoRoute(
        path: '/edit-cover',
        builder: (context, state) => EditCoverScreen(
          currentCoverUrl: _extraValue<String>(state.extra, 'currentCoverUrl'),
        ),
      ),
      GoRoute(
        path: '/saved-grid',
        builder: (context, state) => const SavedGridScreen(),
      ),
      GoRoute(
        path: '/saved-reels',
        builder: (context, state) => const SavedReelsScreen(),
      ),
      GoRoute(
        path: '/notes',
        builder: (context, state) => const NotesScreen(),
      ),
      GoRoute(
        path: '/settings/account',
        builder: (context, state) => const AccountSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/feed-preferences',
        builder: (context, state) => const FeedPreferencesScreen(),
      ),
      GoRoute(
        path: '/onboarding/2',
        builder: (context, state) => const OnboardingScreen2(),
      ),
      GoRoute(
        path: '/onboarding/3',
        builder: (context, state) => const OnboardingScreen3(),
      ),
      GoRoute(
        path: '/stories',
        builder: (context, state) => StoriesScreen(
          initialStoryId:
              _extraValue<String>(state.extra, 'storyId') ??
              state.uri.queryParameters['storyId'],
          initialStory: _extraValue<StoryModel>(state.extra, 'story'),
        ),
      ),
      GoRoute(
        path: '/stories/view',
        builder: (context, state) => StoriesScreen(
          initialStoryId:
              _extraValue<String>(state.extra, 'storyId') ??
              state.uri.queryParameters['storyId'],
          initialStory: _extraValue<StoryModel>(state.extra, 'story'),
        ),
      ),
      GoRoute(
        path: '/stories/create',
        builder: (context, state) {
          final extra = state.extra;
          final media = _extraValue<XFile>(extra, 'mediaFile');
          final type = _extraValue<StoryMediaType>(extra, 'mediaType');
          return CreateStoryScreen(initialMedia: media, initialMediaType: type);
        },
      ),
      GoRoute(
        path: '/stories/discovery',
        builder: (context, state) => const StoriesDiscoveryScreen(),
      ),
      GoRoute(
        path: '/stories/archive',
        builder: (context, state) => const StoryArchiveScreen(),
      ),
      GoRoute(
        path: '/stories/insights',
        builder: (context, state) =>
            StoryInsightsScreen(storyId: state.uri.queryParameters['storyId']),
      ),
      GoRoute(
        path: '/stories/viewers',
        builder: (context, state) =>
            StoryViewersScreen(storyId: state.uri.queryParameters['storyId']),
      ),
      GoRoute(
        path: '/stories/audience',
        builder: (context, state) => StoryAudienceScreen(
          initialAudience: state.extra is StoryAudience
              ? state.extra as StoryAudience
              : null,
        ),
      ),
      GoRoute(
        path: '/stories/question-sticker',
        builder: (context, state) => QuestionStickerScreen(
          mediaFile: state.extra is XFile ? state.extra as XFile : null,
        ),
      ),
      GoRoute(
        path: '/highlights',
        builder: (context, state) => const StoryHighlightsMainScreen(),
      ),
      GoRoute(
        path: '/topic/:name',
        builder: (context, state) => TopicDetailScreen(
          topicName: state.pathParameters['name'] ?? 'Technology',
        ),
      ),
      GoRoute(
        path: '/channels/create',
        builder: (context, state) => const CreateChannelScreen(),
      ),
      GoRoute(
        path: '/communities/create',
        builder: (context, state) => const CreateCommunityScreen(),
      ),
      // UIUX: Communities & groups
      GoRoute(
        path: '/communities/discover',
        builder: (context, state) => const DiscoverCommunitiesScreen(),
      ),
      GoRoute(
        path: '/communities/invitations',
        builder: (context, state) => const GroupInvitationsScreen(),
      ),
      GoRoute(
        path: '/communities/invite-friends',
        builder: (context, state) => const CommunityInvitationsScreen(),
      ),
      GoRoute(
        path: '/communities/activity',
        builder: (context, state) => const CommunityActivityScreen(),
      ),
      GoRoute(
        path: '/communities/join-requests',
        builder: (context, state) => JoinRequestsScreen(
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/communities/:communityId/join-requests',
        builder: (context, state) => JoinRequestsScreen(
          communityId: state.pathParameters['communityId'],
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/communities/roles',
        builder: (context, state) => CommunityRolesScreen(
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/communities/:communityId/roles',
        builder: (context, state) => CommunityRolesScreen(
          communityId: state.pathParameters['communityId'],
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/communities/pinned-messages',
        builder: (context, state) => const PinnedMessagesScreen(),
      ),
      GoRoute(
        path: '/communities/:communityId/pinned-messages',
        builder: (context, state) => PinnedMessagesScreen(
          communityId: state.pathParameters['communityId'],
        ),
      ),
      GoRoute(
        path: '/communities/group-media',
        builder: (context, state) => const GroupMediaScreen(),
      ),
      GoRoute(
        path: '/communities/:communityId/group-media',
        builder: (context, state) =>
            GroupMediaScreen(communityId: state.pathParameters['communityId']),
      ),
      GoRoute(
        path: '/communities/invite-link',
        builder: (context, state) => const InviteLinkScreen(),
      ),
      GoRoute(
        path: '/communities/:communityId/invite-link',
        builder: (context, state) =>
            InviteLinkScreen(communityId: state.pathParameters['communityId']),
      ),
      GoRoute(
        path: '/communities/add-members',
        builder: (context, state) => const AddMembersScreen(),
      ),
      GoRoute(
        path: '/communities/:communityId/add-members',
        builder: (context, state) => AddMembersScreen(
          communityId: state.pathParameters['communityId'],
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/communities/:communityId',
        builder: (context, state) => CommunityDetailScreen(
          communityId: state.pathParameters['communityId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/communities/:communityId/settings',
        builder: (context, state) => CommunitySettingsScreen(
          communityId: state.pathParameters['communityId'],
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/communities/:communityId/rules',
        builder: (context, state) => CommunityRulesScreen(
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/communities/:communityId/members',
        builder: (context, state) => CommunityMembersScreen(
          communityId: state.pathParameters['communityId'],
          community: _typedExtra<CommunityModel>(state.extra),
        ),
      ),
      // UIUX: Calls
      GoRoute(
        path: '/calls',
        builder: (context, state) => const CallsHubScreen(),
      ),
      GoRoute(
        path: '/calls/history',
        builder: (context, state) => const CallHistoryScreen(),
      ),
      GoRoute(
        path: '/calls/permissions',
        builder: (context, state) => const CallPermissionsScreen(),
      ),
      GoRoute(
        path: '/calls/settings',
        builder: (context, state) => const CallSettingsScreen(),
      ),
      GoRoute(
        path: '/calls/settings/blocked',
        builder: (context, state) => const BlockedCallersScreen(),
      ),
      GoRoute(
        path: '/calls/participants',
        builder: (context, state) => CallParticipantsScreen(
          callTitle:
              _extraValue<String>(state.extra, 'title') ??
              (state.extra is String ? state.extra as String : 'Call'),
          call: _typedExtra<CallModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/calls/new',
        builder: (context, state) => NewCallScreen(
          isVideo: state.extra is bool ? state.extra as bool : true,
        ),
      ),
      GoRoute(
        path: '/calls/invite',
        builder: (context, state) => const AddMembersScreen(),
      ),
      GoRoute(
        path: '/calls/incoming',
        builder: (context, state) => IncomingCallScreen(
          callId: _extraValue<String>(state.extra, 'callId') ?? '',
          callerUid: _extraValue<String>(state.extra, 'callerUid') ?? '',
          isVideo: _extraValue<bool>(state.extra, 'video') ?? true,
        ),
      ),
      GoRoute(
        path: '/calls/active',
        builder: (context, state) {
          return ActiveCallScreen(
            callId: _extraValue<String>(state.extra, 'callId') ?? '',
            targetUid: _extraValue<String>(state.extra, 'targetUid') ?? '',
            name: _extraValue<String>(state.extra, 'name') ?? 'Call',
            photo: _extraValue<String>(state.extra, 'photo'),
            isVideo: _extraValue<bool>(state.extra, 'video') ?? false,
            isIncoming: _extraValue<bool>(state.extra, 'isIncoming') ?? false,
          );
        },
      ),
      GoRoute(
        path: '/calls/group',
        builder: (context, state) => GroupCallScreen(
          groupName: _extraValue<String>(state.extra, 'name'),
          memberCount: _extraValue<int>(state.extra, 'count'),
          isVideo: _extraValue<bool>(state.extra, 'video'),
          roomId:
              _extraValue<String>(state.extra, 'roomId') ??
              'default_group_room',
        ),
      ),
      GoRoute(
        path: '/calls/:callId',
        builder: (context, state) {
          final call = _typedExtra<CallModel>(state.extra);
          final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
          return ActiveCallScreen(
            callId: state.pathParameters['callId'] ?? '',
            targetUid: call?.peerUidFor(currentUid) ?? '',
            name: call?.peerNameFor(currentUid) ?? 'Call',
            photo: call?.peerPhotoFor(currentUid),
            isVideo: call?.type == CallType.video,
          );
        },
      ),
      // UIUX: Collections
      GoRoute(
        path: '/collections',
        builder: (context, state) => const MyCollectionsScreen(),
      ),
      GoRoute(
        path: '/collections/shared',
        builder: (context, state) => const SharedCollectionsScreen(),
      ),
      GoRoute(
        path: '/collections/new',
        builder: (context, state) => const CollectionFormScreen(),
      ),
      GoRoute(
        path: '/collections/detail',
        builder: (context, state) => CollectionDetailScreen(
          collectionId:
              _extraValue<String>(state.extra, 'id') ??
              (state.extra is String ? state.extra as String : ''),
          ownerId: _extraValue<String>(state.extra, 'ownerId') ?? '',
        ),
      ),
      GoRoute(
        path: '/collections/share',
        builder: (context, state) => CollectionShareScreen(
          collectionId: _extraValue<String>(state.extra, 'id') ?? '',
          ownerId: _extraValue<String>(state.extra, 'ownerId') ?? '',
        ),
      ),
      GoRoute(
        path: '/collections/edit',
        builder: (context, state) => CollectionFormScreen(
          isEdit: true,
          collectionId: _extraValue<String>(state.extra, 'id'),
          collectionName:
              _extraValue<String>(state.extra, 'name') ??
              (state.extra is String ? state.extra as String : null),
        ),
      ),
      GoRoute(
        path: '/collections/add-items',
        builder: (context, state) => CollectionSavedPostsScreen(
          collectionId: state.extra is String ? state.extra as String : '',
        ),
      ),
      // UIUX: Notifications
      GoRoute(
        path: '/notifications/all',
        builder: (context, state) => const NotificationsListScreen(kind: 'all'),
      ),
      GoRoute(
        path: '/notifications/messages',
        builder: (context, state) =>
            const NotificationsListScreen(kind: 'messages'),
      ),
      GoRoute(
        path: '/notifications/calls',
        builder: (context, state) =>
            const NotificationsListScreen(kind: 'calls'),
      ),
      GoRoute(
        path: '/notifications/mentions',
        builder: (context, state) =>
            const NotificationsListScreen(kind: 'mentions'),
      ),
      GoRoute(
        path: '/notifications/likes',
        builder: (context, state) =>
            const NotificationsListScreen(kind: 'likes'),
      ),
      GoRoute(
        path: '/notifications/details',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is! NotificationModel) {
            return const Scaffold(
              body: Center(child: Text('Notification not found')),
            );
          }
          return NotificationDetailsScreen(notification: extra);
        },
      ),
      GoRoute(
        path: '/notifications/preferences',
        builder: (context, state) => const NotificationPreferencesScreen(),
      ),
      // UIUX: Creator & analytics
      GoRoute(
        path: '/creator',
        builder: (context, state) => const CreatorStudioScreen(),
      ),
      GoRoute(
        path: '/creator/analytics',
        builder: (context, state) => const CreatorAnalyticsScreen(),
      ),
      GoRoute(
        path: '/feed-analytics',
        builder: (context, state) => const FeedAnalyticsScreen(),
      ),
      GoRoute(
        path: '/creator/audience',
        builder: (context, state) => const AudienceInsightsScreen(),
      ),
        GoRoute(
          path: '/creator/content-performance',
          builder: (context, state) =>
              const CreatorContentPerformanceScreen(),
        ),
        GoRoute(
          path: '/creator/monetization',
          builder: (context, state) => const CreatorMonetizationScreen(),
        ),
        GoRoute(
          path: '/creator/payouts',
          builder: (context, state) => const CreatorPayoutsScreen(),
        ),
      // UIUX: Live extras
      GoRoute(
        path: '/live-summary',
        builder: (context, state) =>
            LiveSummaryScreen(streamId: state.uri.queryParameters['streamId']),
      ),
      GoRoute(
        path: '/live-invite-guests',
        builder: (context, state) => LiveInviteGuestsScreen(
          streamId: state.uri.queryParameters['streamId'],
        ),
      ),
      // UIUX: Media & admin
      GoRoute(
        path: '/media/library',
        builder: (context, state) => const MediaLibraryScreen(),
      ),
      GoRoute(
        path: '/media/uploads',
        builder: (context, state) => const UploadManagerScreen(),
      ),
      GoRoute(
        path: '/media/storage',
        builder: (context, state) => const StorageManagementScreen(),
      ),
      GoRoute(
        path: '/admin/moderation',
        builder: (context, state) => const ModerationCenterScreen(),
      ),
      GoRoute(
        path: '/admin/reels-analytics',
        builder: (context, state) => const ReelsAnalyticsScreen(),
      ),
      // UIUX: rich editors
      GoRoute(
        path: '/editor/photo',
        builder: (context, state) => PhotoEditorScreen(
          imageUrl:
              _extraValue<String>(state.extra, 'imageUrl') ??
              (state.extra is String ? state.extra as String : ''),
        ),
      ),
      GoRoute(
        path: '/editor/video',
        builder: (context, state) => VideoEditorScreen(
          videoUrl:
              _extraValue<String>(state.extra, 'videoUrl') ??
              (state.extra is String ? state.extra as String : null),
        ),
      ),
      GoRoute(
        path: '/story/text-editor',
        builder: (context, state) => StoryTextEditorScreen(
          initialText:
              _extraValue<String>(state.extra, 'text') ??
              (state.extra is String ? state.extra as String : null),
        ),
      ),
      GoRoute(
        path: '/story/stickers',
        builder: (context, state) => const StickerPickerScreen(),
      ),
      GoRoute(
        path: '/stories/new',
        builder: (context, state) => const NewStoryScreen(),
      ),
      GoRoute(
        path: '/groups/create',
        builder: (context, state) => const CreateGroupScreen(),
      ),
      // Groups suite: settings / members / media (UIUX x(8,9,14,20,24,49,50,60))
      // NOTE: static /groups/* routes must stay ABOVE any /groups/:id detail
      // route so `invitations` is never swallowed by the :id param.
      GoRoute(
        path: '/groups/invitations',
        builder: (context, state) =>
            const group_members.GroupInvitationsScreen(),
      ),
      GoRoute(
        path: '/groups/:groupId/settings',
        builder: (context, state) => group_settings.GroupSettingsScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/edit-info',
        builder: (context, state) => group_settings.EditGroupInformationScreen(
          groupId: state.pathParameters['groupId']!,
          group: state.extra is GroupModel ? state.extra! as GroupModel : null,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/permissions',
        builder: (context, state) => group_settings.GroupPermissionsScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/members',
        builder: (context, state) => group_members.GroupMembersScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/administrators',
        builder: (context, state) => group_members.GroupAdministratorsScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/media',
        builder: (context, state) => group_media.GroupMediaScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/pinned',
        builder: (context, state) => group_media.GroupPinnedMessagesScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/invite',
        builder: (context, state) => group_media.GroupInviteLinkScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/invite-members',
        builder: (context, state) => group_invite.GroupInviteMembersScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/join-requests',
        builder: (context, state) => group_requests.GroupJoinRequestsScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/call',
        builder: (context, state) => GroupCallScreen(
          roomId: 'group_${state.pathParameters['groupId']}',
          isVideo: true,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/leave',
        builder: (context, state) => group_media.LeaveGroupScreen(
          groupId: state.pathParameters['groupId']!,
        ),
      ),
      // Group detail hub (header + Feed/About/Members + Join/Leave).
      // Placed AFTER all static /groups/:groupId/* routes above.
      GoRoute(
        path: '/groups/:groupId',
        builder: (context, state) =>
            GroupDetailScreen(groupId: state.pathParameters['groupId']!),
      ),
      GoRoute(
        path: '/messaging/new-chat',
        builder: (context, state) => NewChatScreen(
          storyToShare: _extraValue<StoryModel>(state.extra, 'story'),
          targetUid: _extraValue<String>(state.extra, 'targetUid') ?? '',
          targetName: _extraValue<String>(state.extra, 'targetName') ?? 'Chat',
          targetPhotoUrl: _extraValue<String>(state.extra, 'targetPhotoUrl'),
        ),
      ),
      GoRoute(
        path: '/messaging/chat/:conversationId',
        builder: (context, state) => ChatDetailScreen(
          conversationId: state.pathParameters['conversationId'] ?? '',
          targetUid: _extraValue<String>(state.extra, 'targetUid') ?? '',
          targetName: _extraValue<String>(state.extra, 'targetName') ?? 'Chat',
          targetPhotoUrl: _extraValue<String>(state.extra, 'targetPhotoUrl'),
        ),
      ),
      GoRoute(
        path: '/publish-success',
        builder: (context, state) {
          final post =
              _typedExtra<PostModel>(state.extra) ??
              _extraValue<PostModel>(state.extra, 'post');
          if (post == null) {
            return const _RouteErrorScreen(
              message: 'Published post is unavailable.',
            );
          }
          return PublishSuccessScreen(post: post);
        },
      ),
      GoRoute(
        path: '/call/:callId',
        builder: (context, state) => OneToOneCallScreen(
          callId: state.pathParameters['callId'] ?? '',
          targetUid: _extraValue<String>(state.extra, 'targetUid') ?? '',
          targetName: _extraValue<String>(state.extra, 'targetName') ?? 'Call',
          targetPhotoUrl: _extraValue<String>(state.extra, 'targetPhotoUrl'),
          isVideo: _extraValue<bool>(state.extra, 'isVideo') ?? true,
          isIncoming: _extraValue<bool>(state.extra, 'isIncoming') ?? false,
        ),
      ),
      // Voice notes are recorded and played inline via the Messaging composer
      // (messaging/providers/audio_recorder_provider.dart). The former standalone
      // /voice-notes/* routes had no callers and a duplicate write path to the
      // voice_notes collection, so they were removed.

      GoRoute(
        path: '/story-highlights/edit',
        builder: (context, state) => StoryHighlightsEditScreen(
          highlightId: state.uri.queryParameters['id'],
        ),
      ),
      GoRoute(
        path: '/story-highlights/:userId',
        builder: (context, state) => StoryHighlightsScreen(
          userId: state.pathParameters['userId'] ?? '',
          isCurrentUser:
              _extraValue<bool>(state.extra, 'isCurrentUser') ??
              (state.pathParameters['userId'] ==
                  FirebaseAuth.instance.currentUser?.uid),
        ),
      ),
      GoRoute(
        path: '/story-highlights/:userId/category/:category',
        builder: (context, state) => StoryHighlightCategoryScreen(
          userId: state.pathParameters['userId'] ?? '',
          category: Uri.decodeComponent(state.pathParameters['category'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/story-highlights/:userId/highlight/:highlightId',
        builder: (context, state) => StoryHighlightViewerScreen(
          userId: state.pathParameters['userId'] ?? '',
          highlightId: state.pathParameters['highlightId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/blocked/:userId',
        builder: (context, state) =>
            BlockedProfileScreen(userId: state.pathParameters['userId']),
      ),
      GoRoute(
        path: '/comments/:postId',
        builder: (context, state) => CommentsScreen(
          postId: state.pathParameters['postId'] ?? '',
          post: _typedExtra<PostModel>(state.extra),
        ),
      ),
      GoRoute(
        path: '/post/:postId/comments',
        builder: (context, state) {
          final extra = state.extra;
          final post = extra is PostModel
              ? extra
              : extra is Map
              ? extra['post'] as PostModel?
              : null;
          return CommentsScreen(
            postId: state.pathParameters['postId'] ?? '',
            post: post,
          );
        },
      ),
      GoRoute(path: '/polls', builder: (context, state) => const PollsScreen()),
      GoRoute(
        path: '/polls/create',
        builder: (context, state) => const CreatePollScreen(),
      ),
      GoRoute(
        path: '/trending-hashtags',
        builder: (context, state) => const TrendingHashtagsScreen(),
      ),
      GoRoute(
        path: '/suggested-for-you',
        builder: (context, state) => const SuggestedForYouScreen(),
      ),
      GoRoute(
        path: '/popular-accounts',
        builder: (context, state) => const PopularAccountsScreen(),
      ),
      GoRoute(
        path: '/recent-searches',
        builder: (context, state) => const RecentSearchesScreen(),
      ),
      GoRoute(
        path: '/search-media',
        builder: (context, state) {
          final q = state.uri.queryParameters['q'] ?? 'Mountain Photography';
          return SearchResultsMediaScreen(query: q);
        },
      ),
      GoRoute(
        path: '/search-posts',
        builder: (context, state) {
          final q = state.uri.queryParameters['q'] ?? 'Flutter';
          return SearchResultsPostsScreen(query: q);
        },
      ),
      GoRoute(
        path: '/search-hashtags',
        builder: (context, state) {
          final q = state.uri.queryParameters['q'] ?? '#Travel';
          return SearchHashtagsDarkScreen(query: q);
        },
      ),
      // ------------------------------------------------------------
      // Settings suite (userinterface reference screens)
      // ------------------------------------------------------------
      GoRoute(
        path: '/settings/account-information',
        builder: (context, state) => const AccountInformationScreen(),
      ),
      GoRoute(
        path: '/settings/account-management',
        builder: (context, state) => const AccountManagementScreen(),
      ),
      GoRoute(
        path: '/settings/privacy',
        builder: (context, state) => const PrivacySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/blocked-accounts',
        builder: (context, state) => const BlockedAccountsScreen(),
      ),
      GoRoute(
        path: '/settings/content-preferences',
        builder: (context, state) => const ContentPreferencesScreen(),
      ),
      GoRoute(
        path: '/settings/blocked-words',
        builder: (context, state) => const BlockedWordsScreen(),
      ),
      GoRoute(
        path: '/settings/security',
        builder: (context, state) => const SecuritySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/login-activity',
        builder: (context, state) => const SessionsListScreen(),
      ),
      GoRoute(
        path: '/settings/devices',
        builder: (context, state) => const SessionsListScreen(),
      ),
      GoRoute(
        path: '/settings/appearance',
        builder: (context, state) => const AppearanceThemeScreen(),
      ),
      GoRoute(
        path: '/settings/accessibility',
        builder: (context, state) => const AccessibilityScreen(),
      ),
      GoRoute(
        path: '/settings/language',
        builder: (context, state) => const LanguageRegionScreen(),
      ),
      GoRoute(
        path: '/settings/translation',
        builder: (context, state) => const TranslationPreferencesScreen(),
      ),
      GoRoute(
        path: '/settings/data-usage',
        builder: (context, state) => const ds.DataUsageScreen(),
      ),
      GoRoute(
        path: '/settings/storage',
        builder: (context, state) => const StorageManagementScreen(),
      ),
      GoRoute(
        path: '/settings/connected-apps',
        builder: (context, state) => const ConnectedAppsScreen(),
      ),
      GoRoute(
        path: '/settings/help',
        builder: (context, state) => const HelpCenterScreen(),
      ),
      GoRoute(
        path: '/settings/support-chat',
        builder: (context, state) => const SupportChatScreen(),
      ),
      GoRoute(
        path: '/settings/support-requests',
        builder: (context, state) => const SupportRequestsScreen(),
      ),
      GoRoute(
        path: '/settings/report-problem',
        builder: (context, state) => const ReportProblemScreen(),
      ),
      GoRoute(
        path: '/settings/about',
        builder: (context, state) => const AboutScreen(),
      ),
      // ------------------------------------------------------------
      // Channels suite (userinterface reference screens)
      // ------------------------------------------------------------
      GoRoute(
        path: '/channels/search',
        builder: (context, state) => const ChannelSearchScreen(),
      ),
      GoRoute(
        path: '/channel/:channelId',
        builder: (context, state) =>
            ChannelHomeScreen(channelId: state.pathParameters['channelId']),
      ),
      GoRoute(
        path: '/channel/:channelId/compose',
        builder: (context, state) => ChannelPostComposerScreen(
          channelId: state.pathParameters['channelId'],
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/settings',
        builder: (context, state) => ChannelSettingsHubScreen(
          channelId: state.pathParameters['channelId'],
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/edit',
        builder: (context, state) => EditChannelInformationScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/notifications',
        builder: (context, state) => ChannelNotificationSettingsScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/rules',
        builder: (context, state) => ChannelRulesScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/invite-link',
        builder: (context, state) => ChannelInviteLinkScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/invite',
        builder: (context, state) => InviteToChannelScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/members',
        builder: (context, state) => ChannelMembersScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/administrators',
        builder: (context, state) => ChannelAdministratorsScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/roles',
        builder: (context, state) => ChannelRolesScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/permissions',
        builder: (context, state) => ChannelPermissionsScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/banned',
        builder: (context, state) => BannedMembersScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/muted',
        builder: (context, state) => MutedMembersScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/moderation',
        builder: (context, state) => ChannelModerationQueueScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/pinned',
        builder: (context, state) => ChannelPinnedPostsScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/scheduled',
        builder: (context, state) => ChannelScheduledPostsScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/channel/:channelId/analytics',
        builder: (context, state) => ChannelAnalyticsScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      // ── Legal, Safety Center & System Screens (Modules 12, 13, 15) ────────
      GoRoute(
        path: '/settings/terms',
        builder: (context, state) => const TermsOfServiceScreen(),
      ),
      GoRoute(
        path: '/settings/privacy-policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
      GoRoute(
        path: '/settings/community-guidelines',
        builder: (context, state) => const CommunityGuidelinesScreen(),
      ),
      GoRoute(
        path: '/sports-select',
        builder: (context, state) => const SportsSelectScreen(),
      ),
      GoRoute(
        path: '/roles-select',
        builder: (context, state) => const RolesSelectScreen(),
      ),
      GoRoute(
        path: '/verification-code',
        builder: (context, state) => VerificationCodeScreen(
          destination: state.uri.queryParameters['to'] ??
              _extraValue<String>(state.extra, 'destination') ??
              '',
          isPhone: state.uri.queryParameters['phone'] == 'true' ||
              (_extraValue<bool>(state.extra, 'isPhone') ?? false),
          verificationId:
              _extraValue<String>(state.extra, 'verificationId'),
          nextRoute: state.uri.queryParameters['next'] ?? '/setup-complete',
        ),
      ),
      GoRoute(
        path: '/sms-verify',
        builder: (context, state) => SmsVerifyScreen(
          initialPhone: state.uri.queryParameters['phone'] ??
              _extraValue<String>(state.extra, 'phone'),
        ),
      ),
      GoRoute(
        path: '/set-new-password',
        builder: (context, state) => SetNewPasswordScreen(
          oobCode: state.uri.queryParameters['oobCode'] ??
              _extraValue<String>(state.extra, 'oobCode'),
        ),
      ),
      GoRoute(
        path: '/setup-profile',
        builder: (context, state) => const SetupProfileScreen(),
      ),
      GoRoute(
        path: '/verify-account',
        builder: (context, state) => const VerifyAccountScreen(),
      ),
      GoRoute(
        path: '/safety-center',
        builder: (context, state) => const SafetyCenterScreen(),
      ),
      GoRoute(
        path: '/system/offline',
        builder: (context, state) => const NoInternetScreen(),
      ),
      GoRoute(
        path: '/system/connection-lost',
        builder: (context, state) => const ConnectionLostScreen(),
      ),
      GoRoute(
        path: '/system/maintenance',
        builder: (context, state) => const MaintenanceScreen(),
      ),
      GoRoute(
        path: '/system/status',
        builder: (context, state) => const ServiceStatusScreen(),
      ),
      GoRoute(
        path: '/system/error',
        builder: (context, state) => SomethingWentWrongScreen(
          details: _extraValue<String>(state.extra, 'details'),
        ),
      ),
      GoRoute(
        path: '/system/not-found',
        builder: (context, state) =>
            PageNotFoundScreen(location: state.uri.queryParameters['path']),
      ),
      GoRoute(
        path: '/system/access-denied',
        builder: (context, state) => const AccessDeniedScreen(),
      ),
      GoRoute(
        path: '/system/loading',
        builder: (context, state) => const SystemLoadingScreen(),
      ),
      GoRoute(
        path: '/system/empty',
        builder: (context, state) => const SystemEmptyStateScreen(),
      ),
      GoRoute(
        path: '/system/retry',
        builder: (context, state) => const SystemRetryScreen(),
      ),
      GoRoute(
        path: '/system/force-update',
        builder: (context, state) => const ForceUpdateScreen(),
      ),
      GoRoute(
        path: '/system/update-available',
        builder: (context, state) => const AppUpdateAvailableScreen(),
      ),
      GoRoute(
        path: '/system/unsupported-device',
        builder: (context, state) => const UnsupportedDeviceScreen(),
      ),
      GoRoute(
        path: '/system/permissions/:type',
        builder: (context, state) => SystemPermissionScreen(
          permissionType: state.pathParameters['type'] ?? 'storage',
        ),
      ),
      GoRoute(
        path: '/system/deep-link',
        builder: (context, state) =>
            DeepLinkScreen(target: state.uri.queryParameters['to']),
      ),
    ],
  );
}

class _RouteErrorScreen extends StatelessWidget {
  const _RouteErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.link_off_rounded,
                size: 34,
                color: context.palette.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: context.palette.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Go home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
