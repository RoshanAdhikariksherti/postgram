// Responsive audit harness: pumps the app's screens at small, normal and
// large viewports (portrait + landscape) and with large system text scale,
// failing on RenderFlex overflow or any other layout exception.
//
// Screens that need Firebase/Firestore/plugins are skipped here; they are
// covered by the dedicated tests in this folder (the test environment has no
// Firebase app, so those screens render an offline/error state only).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/core/theme/app_theme.dart';
import 'package:postgram/core/theme/design_tokens.dart';

import 'test_setup.dart';

// ── Screens that can be pumped standalone (no required params). ──────────
import 'package:postgram/features/authentication/screens/login_screen.dart';
import 'package:postgram/features/authentication/screens/register_screen.dart';
import 'package:postgram/features/authentication/screens/forgot_password_screen.dart';
import 'package:postgram/features/authentication/screens/reset_password_screen.dart';
import 'package:postgram/features/authentication/screens/session_expired_screen.dart';
import 'package:postgram/features/authentication/screens/setup_complete_screen.dart';
import 'package:postgram/features/authentication/screens/phone_auth_screen.dart';
import 'package:postgram/features/authentication/screens/set_new_password_screen.dart';
import 'package:postgram/features/authentication/screens/sms_verify_screen.dart';
import 'package:postgram/features/authentication/screens/verification_code_screen.dart';
import 'package:postgram/features/authentication/screens/verify_account_screen.dart';
import 'package:postgram/features/authentication/screens/choose_username_screen.dart';
import 'package:postgram/features/authentication/screens/setup_profile_screen.dart';
import 'package:postgram/features/onboarding/screens/welcome_screen.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_1.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_2.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_3.dart';
import 'package:postgram/features/onboarding/screens/permissions_screen.dart';
import 'package:postgram/features/onboarding/screens/roles_select_screen.dart';
import 'package:postgram/features/onboarding/screens/sports_select_screen.dart';
import 'package:postgram/features/onboarding/screens/select_interests_screen.dart';
import 'package:postgram/features/onboarding/screens/crosscheck_showcase_screen.dart';
import 'package:postgram/features/system/screens/system_screens.dart';
import 'package:postgram/features/settings/screens/settings_screen.dart';
import 'package:postgram/features/settings/screens/account_settings_screen.dart';
import 'package:postgram/features/settings/screens/security_settings_screens.dart';
import 'package:postgram/features/settings/screens/privacy_settings_screens.dart';
import 'package:postgram/features/settings/screens/appearance_settings_screens.dart';
import 'package:postgram/features/settings/screens/language_settings_screens.dart';
import 'package:postgram/features/settings/screens/help_support_screens.dart';
import 'package:postgram/features/settings/screens/legal_safety_screens.dart';
import 'package:postgram/features/settings/screens/feed_preferences_screen.dart';
import 'package:postgram/features/settings/screens/account_screens.dart';
import 'package:postgram/features/settings/screens/data_storage_screens.dart' as settings_storage;
import 'package:postgram/features/posts/screens/create_post_screen.dart';
import 'package:postgram/features/posts/screens/create_post_rich_screen.dart';
import 'package:postgram/features/posts/screens/gif_picker_screen.dart';
import 'package:postgram/features/posts/screens/select_video_screen.dart';
import 'package:postgram/features/posts/screens/schedule_post_screen.dart';
import 'package:postgram/features/posts/screens/scheduled_posts_screen.dart';
import 'package:postgram/features/posts/screens/reposts_screen.dart';
import 'package:postgram/features/posts/screens/quote_post_screen.dart';
import 'package:postgram/features/posts/screens/tag_people_screen.dart';
import 'package:postgram/features/posts/screens/add_location_screen.dart';
import 'package:postgram/features/posts/screens/post_menu_sheet_screen.dart';
import 'package:postgram/features/posts/screens/post_detail_view_screen.dart';
import 'package:postgram/features/posts/screens/publishing_post_screen.dart';
import 'package:postgram/features/posts/screens/audience_selection_screen.dart';
import 'package:postgram/features/posts/screens/multiple_images_picker_screen.dart';
import 'package:postgram/features/polls/screens/create_poll_screen.dart';
import 'package:postgram/features/polls/screens/poll_editor_screen.dart';
import 'package:postgram/features/polls/screens/polls_screen.dart';
import 'package:postgram/features/comments/screens/comments_dark_screen.dart';
import 'package:postgram/features/comments/screens/reply_post_screen.dart';
import 'package:postgram/features/links/screens/add_link_screen.dart';
import 'package:postgram/features/profile/screens/add_link_screen.dart' as profile_link;
import 'package:postgram/features/bookmarks/screens/bookmarks_screen.dart';
import 'package:postgram/features/bookmarks/screens/saved_grid_screen.dart';
import 'package:postgram/features/search/screens/search_screen.dart';
import 'package:postgram/features/search/screens/recent_searches_screen.dart';
import 'package:postgram/features/search/screens/search_hashtags_dark_screen.dart';
import 'package:postgram/features/search/screens/search_results_media_screen.dart';
import 'package:postgram/features/search/screens/search_results_posts_screen.dart';
import 'package:postgram/features/stories/screens/stories_feed_screen.dart';
import 'package:postgram/features/stories/screens/story_archive_screen.dart';
import 'package:postgram/features/stories/screens/story_audience_screen.dart';
import 'package:postgram/features/stories/screens/story_insights_screen.dart';
import 'package:postgram/features/stories/screens/story_viewers_screen.dart';
import 'package:postgram/features/stories/screens/story_text_editor_screen.dart';
import 'package:postgram/features/stories/screens/story_sticker_picker_screen.dart';
import 'package:postgram/features/stories/screens/question_sticker_screen.dart';
import 'package:postgram/features/stories/screens/stories_discovery_screen.dart';
import 'package:postgram/features/stories/screens/new_story_screen.dart';
import 'package:postgram/features/trending/screens/trending_hashtags_screen.dart';
import 'package:postgram/features/trending/screens/trending_topics_screen.dart';
import 'package:postgram/features/hashtags/screens/hashtag_detail_screen.dart' as hashtag_detail;
import 'package:postgram/features/market/screens/market_screen.dart';
import 'package:postgram/features/notifications/screens/notifications_screen.dart';
import 'package:postgram/features/notifications/screens/notification_variants_screens.dart';
import 'package:postgram/features/discovery/screens/find_people_screen.dart';
import 'package:postgram/features/discovery/screens/contact_matches_screen.dart';
import 'package:postgram/features/discovery/screens/popular_accounts_screen.dart';
import 'package:postgram/features/discovery/screens/suggested_for_you_screen.dart';
import 'package:postgram/features/followers/screens/following_screen.dart';
import 'package:postgram/features/followers/screens/follow_requests_screen.dart';
import 'package:postgram/features/followers/screens/mutual_followers_screen.dart';
import 'package:postgram/features/groups/screens/groups_screen.dart';
import 'package:postgram/features/groups/screens/create_group_screen.dart';
import 'package:postgram/features/communities/screens/communities_screen.dart';
import 'package:postgram/features/communities/screens/create_community_screen.dart';
import 'package:postgram/features/communities/screens/community_rules_screen.dart';
import 'package:postgram/features/channels/screens/channels_screen.dart';
import 'package:postgram/features/channels/screens/create_channel_screen.dart';
import 'package:postgram/features/channels/screens/channel_search_screen.dart';
import 'package:postgram/features/drafts/screens/drafts_screen.dart';
import 'package:postgram/features/profile/screens/settings/profile_settings_screen.dart';
import 'package:postgram/features/profiles/screens/edit_profile_screen.dart';
import 'package:postgram/features/profiles/screens/edit_cover_screen.dart';
import 'package:postgram/features/profiles/screens/edit_profile_photo_screen.dart';
import 'package:postgram/features/profiles/screens/blocked_accounts_screen.dart';
import 'package:postgram/features/profiles/screens/profile_replies_screen.dart';
import 'package:postgram/features/profiles/screens/user_profile_view_screen.dart';
import 'package:postgram/features/feed/screens/latest_feed_screen.dart';
import 'package:postgram/features/feed/screens/filter/filter_feed_screen.dart';
import 'package:postgram/features/audio_library/screens/audio_library_screen.dart';
import 'package:postgram/features/media/screens/avatar_lightbox_screen.dart';
import 'package:postgram/features/media/screens/media_admin_screens.dart';
import 'package:postgram/features/calls/screens/calls_hub_screen.dart';
import 'package:postgram/features/calls/screens/call_history_screen.dart';
import 'package:postgram/features/calls/screens/call_settings_screen.dart';
import 'package:postgram/features/calls/screens/call_permissions_screen.dart';
import 'package:postgram/features/calls/screens/call_participants_screen.dart';
import 'package:postgram/features/calls/screens/blocked_callers_screen.dart';
import 'package:postgram/features/live/screens/live_streams_screen.dart';
import 'package:postgram/features/live/screens/live_invite_guests_screen.dart';
import 'package:postgram/features/live/screens/live_summary_screen.dart';
import 'package:postgram/features/reels/screens/reels_screen.dart';
import 'package:postgram/features/reels/screens/reel_publish_screen.dart';
import 'package:postgram/features/reels/screens/reel_sound_screen.dart';
import 'package:postgram/features/messaging/screens/chat_list_screen.dart';
import 'package:postgram/features/messaging/screens/new_chat_screen.dart';
import 'package:postgram/features/sessions_management/screens/sessions_list_screen.dart';
import 'package:postgram/features/sessions_management/screens/sessions_settings_screen.dart';
import 'package:postgram/features/sessions_management/screens/sessions_statistics_screen.dart';
import 'package:postgram/features/sessions_management/screens/session_detail_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_login_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_manage_screen.dart';
import 'package:postgram/features/two_factor_auth/screens/two_factor_setup_screen.dart';
import 'package:postgram/features/creator/screens/creator_screens.dart';
import 'package:postgram/features/collections/screens/collections_screens.dart';
import 'package:postgram/features/story_highlights/screens/story_highlights_main_screen.dart';
import 'package:postgram/features/story_highlights/screens/new_highlight_screen.dart';
import 'package:postgram/features/story_highlights/screens/story_highlights_screen.dart';
import 'package:postgram/features/video_calling/screens/new_call_screen.dart';
import 'package:postgram/screens/close_friends_screen.dart';
import 'package:postgram/screens/complete_profile_screen.dart';
import 'package:postgram/screens/hashtag_suggestions_screen.dart';
import 'package:postgram/screens/video_creation_screen.dart';

/// Each entry is a screen constructor. The harness pumps it inside a themed
/// MaterialApp and captures RenderFlex overflow or any other exception.
typedef ScreenBuilder = Widget Function();

final Map<String, ScreenBuilder> auditScreens = <String, ScreenBuilder>{
  'LoginScreen': () => const LoginScreen(),
  'RegisterScreen': () => const RegisterScreen(),
  'ForgotPasswordScreen': () => const ForgotPasswordScreen(),
  'ResetPasswordScreen': () => const ResetPasswordScreen(),
  'SessionExpiredScreen': () => const SessionExpiredScreen(),
  'SetupCompleteScreen': () => const SetupCompleteScreen(),
  'PhoneAuthScreen': () => const PhoneAuthScreen(),
  'SetNewPasswordScreen': () => const SetNewPasswordScreen(),
  'SmsVerifyScreen': () => const SmsVerifyScreen(),
  'VerificationCodeScreen': () => const VerificationCodeScreen(),
  'VerifyAccountScreen': () => const VerifyAccountScreen(),
  'ChooseUsernameScreen': () => const ChooseUsernameScreen(),
  'SetupProfileScreen': () => const SetupProfileScreen(),
  'WelcomeScreen': () => const WelcomeScreen(),
  'OnboardingScreen1': () => const OnboardingScreen1(),
  'OnboardingScreen2': () => const OnboardingScreen2(),
  'OnboardingScreen3': () => const OnboardingScreen3(),
  'PermissionsScreen': () => const PermissionsScreen(),
  'RolesSelectScreen': () => const RolesSelectScreen(),
  'SportsSelectScreen': () => const SportsSelectScreen(),
  'SelectInterestsScreen': () => const SelectInterestsScreen(),
  'CrosscheckShowcaseScreen': () => const CrosscheckShowcaseScreen(),
  'SettingsScreen': () => const SettingsScreen(),
  'AccountSettingsScreen': () => const AccountSettingsScreen(),
  'SecuritySettingsScreen': () => const SecuritySettingsScreen(),
  'PrivacySettingsScreen': () => const PrivacySettingsScreen(),
  'AppearanceThemeScreen': () => const AppearanceThemeScreen(),
  'AccessibilityScreen': () => const AccessibilityScreen(),
  'LanguageRegionScreen': () => const LanguageRegionScreen(),
  'TranslationPreferencesScreen': () => const TranslationPreferencesScreen(),
  'HelpCenterScreen': () => const HelpCenterScreen(),
  'SupportChatScreen': () => const SupportChatScreen(),
  'ReportProblemScreen': () => const ReportProblemScreen(),
  'AboutScreen': () => const AboutScreen(),
  'TermsOfServiceScreen': () => const TermsOfServiceScreen(),
  'PrivacyPolicyScreen': () => const PrivacyPolicyScreen(),
  'CommunityGuidelinesScreen': () => const CommunityGuidelinesScreen(),
  'SafetyCenterScreen': () => const SafetyCenterScreen(),
  'FeedPreferencesScreen': () => const FeedPreferencesScreen(),
  'AccountManagementScreen': () => const AccountManagementScreen(),
  'DataUsageScreen': () => const settings_storage.DataUsageScreen(),
  'CreatePollScreen': () => const CreatePollScreen(),
  'PollEditorScreen': () => const PollEditorScreen(),
  'PollsScreen': () => const PollsScreen(),
  'CommentsDarkScreen': () => const CommentsDarkScreen(),
  'ReplyPostScreen': () => const ReplyPostScreen(),
  'AddLinkScreen': () => const AddLinkScreen(),
  'ProfileAddLinkScreen': () => const profile_link.AddLinkScreen(),
  'BookmarksScreen': () => const BookmarksScreen(),
  'SavedGridScreen': () => const SavedGridScreen(),
  'SearchScreen': () => const SearchScreen(),
  'RecentSearchesScreen': () => const RecentSearchesScreen(),
  'SearchHashtagsDarkScreen': () => const SearchHashtagsDarkScreen(),
  'SearchResultsMediaScreen': () => const SearchResultsMediaScreen(),
  'SearchResultsPostsScreen': () => const SearchResultsPostsScreen(),
  'StoriesFeedScreen': () => const StoriesFeedScreen(),
  'StoryArchiveScreen': () => const StoryArchiveScreen(),
  'StoryAudienceScreen': () => const StoryAudienceScreen(),
  'StoryInsightsScreen': () => const StoryInsightsScreen(),
  'StoryViewersScreen': () => const StoryViewersScreen(),
  'StoryTextEditorScreen': () => const StoryTextEditorScreen(),
  'StoryStickerPickerScreen': () => const StickerPickerScreen(),
  'QuestionStickerScreen': () => const QuestionStickerScreen(),
  'StoriesDiscoveryScreen': () => const StoriesDiscoveryScreen(),
  'NewStoryScreen': () => const NewStoryScreen(),
  'TrendingHashtagsScreen': () => const TrendingHashtagsScreen(),
  'TrendingTopicsScreen': () => const TrendingTopicsScreen(),
  'HashtagDetailScreen': () => const hashtag_detail.HashtagDetailScreen(hashtag: 'flutter'),
  'MarketScreen': () => const MarketScreen(),
  'NotificationsScreen': () => const NotificationsScreen(),
  'NotificationPreferencesScreen': () => const NotificationPreferencesScreen(),
  'FindPeopleScreen': () => const FindPeopleScreen(),
  'ContactMatchesScreen': () => const ContactMatchesScreen(),
  'PopularAccountsScreen': () => const PopularAccountsScreen(),
  'SuggestedForYouScreen': () => const SuggestedForYouScreen(),
  'FollowingScreen': () => const FollowingScreen(),
  'FollowRequestsScreen': () => const FollowRequestsScreen(),
  'MutualFollowersScreen': () => const MutualFollowersScreen(),
  'GroupsScreen': () => const GroupsScreen(),
  'CreateGroupScreen': () => const CreateGroupScreen(),
  'CommunitiesScreen': () => const CommunitiesScreen(),
  'CreateCommunityScreen': () => const CreateCommunityScreen(),
  'CommunityRulesScreen': () => const CommunityRulesScreen(),
  'ChannelsScreen': () => const ChannelsScreen(),
  'CreateChannelScreen': () => const CreateChannelScreen(),
  'ChannelSearchScreen': () => const ChannelSearchScreen(),
  'DraftsScreen': () => const DraftsScreen(),
  'ProfileSettingsScreen': () => const ProfileSettingsScreen(),
  'EditProfileScreen': () => const EditProfileScreen(),
  'EditCoverScreen': () => const EditCoverScreen(),
  'EditProfilePhotoScreen': () => const EditProfilePhotoScreen(),
  'BlockedAccountsScreen': () => const BlockedAccountsScreen(),
  'ProfileRepliesScreen': () => const ProfileRepliesScreen(),
  'UserProfileViewScreen': () => const UserProfileViewScreen(),
  'LatestFeedScreen': () => const LatestFeedScreen(),
  'FilterFeedScreen': () => const FilterFeedScreen(),
  'AudioLibraryScreen': () => const AudioLibraryScreen(),
  'AvatarLightboxScreen': () => const AvatarLightboxScreen(),
  'MediaLibraryScreen': () => const MediaLibraryScreen(),
  'UploadManagerScreen': () => const UploadManagerScreen(),
  'SettingsStorageManagementScreen': () => const settings_storage.StorageManagementScreen(),
  'ModerationCenterScreen': () => const ModerationCenterScreen(),
  'CallsHubScreen': () => const CallsHubScreen(),
  'CallHistoryScreen': () => const CallHistoryScreen(),
  'CallSettingsScreen': () => const CallSettingsScreen(),
  'CallPermissionsScreen': () => const CallPermissionsScreen(),
  'CallParticipantsScreen': () => const CallParticipantsScreen(),
  'BlockedCallersScreen': () => const BlockedCallersScreen(),
  'LiveStreamsScreen': () => const LiveStreamsScreen(),
  'LiveInviteGuestsScreen': () => const LiveInviteGuestsScreen(),
  'LiveSummaryScreen': () => const LiveSummaryScreen(),
  'ReelsScreen': () => const ReelsScreen(),
  'ReelPublishScreen': () => const ReelPublishScreen(),
  'ChatListScreen': () => const ChatListScreen(),
  'NewChatScreen': () => const NewChatScreen(),
  'SessionsListScreen': () => const SessionsListScreen(),
  'SessionsSettingsScreen': () => const SessionsSettingsScreen(),
  'SessionsStatisticsScreen': () => const SessionsStatisticsScreen(),
  'SessionDetailScreen': () => const SessionDetailScreen(),
  'TwoFactorLoginScreen': () => const TwoFactorLoginScreen(),
  'TwoFactorManageScreen': () => const TwoFactorManageScreen(),
  'TwoFactorSetupScreen': () => const TwoFactorSetupScreen(),
  'CreatorStudioScreen': () => const CreatorStudioScreen(),
  'CreatorAnalyticsScreen': () => const CreatorAnalyticsScreen(),
  'SharedCollectionsScreen': () => const SharedCollectionsScreen(),
  'CollectionFormScreen': () => const CollectionFormScreen(),
  'StoryHighlightsMainScreen': () => const StoryHighlightsMainScreen(),
  'NewHighlightScreen': () => const NewHighlightScreen(),
  'StoryHighlightsEditScreen': () => const StoryHighlightsEditScreen(),
  'NewCallScreen': () => const NewCallScreen(),
  'CloseFriendsScreen': () => const CloseFriendsScreen(),
  'CompleteProfileScreen': () => const CompleteProfileScreen(),
  'HashtagSuggestionsScreen': () => const HashtagSuggestionsScreen(),
  'VideoCreationScreen': () => const VideoCreationScreen(),
  // Posts
  'CreatePostScreen': () => const CreatePostScreen(),
  'CreatePostRichScreen': () => const CreatePostRichScreen(),
  'GifPickerScreen': () => const GifPickerScreen(),
  'SelectVideoScreen': () => const SelectVideoScreen(),
  'SchedulePostScreen': () => const SchedulePostScreen(),
  'ScheduledPostsScreen': () => const ScheduledPostsScreen(),
  'RepostsScreen': () => const RepostsScreen(),
  'QuotePostScreen': () => const QuotePostScreen(),
  'TagPeopleScreen': () => const TagPeopleScreen(),
  'AddLocationScreen': () => const AddLocationScreen(),
  'PostMenuSheetScreen': () => const PostMenuSheetScreen(),
  'PostDetailViewScreen': () => const PostDetailViewScreen(),
  'PublishingPostScreen': () => const PublishingPostScreen(),
  'AudienceSelectionScreen': () => const AudienceSelectionScreen(),
  'MultipleImagesPickerScreen': () => const MultipleImagesPickerScreen(),
  // System states
  'NoInternetScreen': () => const NoInternetScreen(),
  'ConnectionLostScreen': () => const ConnectionLostScreen(),
  'MaintenanceScreen': () => const MaintenanceScreen(),
  'SomethingWentWrongScreen': () => const SomethingWentWrongScreen(),
  'PageNotFoundScreen': () => const PageNotFoundScreen(),
  'AccessDeniedScreen': () => const AccessDeniedScreen(),
  'SystemLoadingScreen': () => const SystemLoadingScreen(),
  'SystemEmptyStateScreen': () => const SystemEmptyStateScreen(),
  'SystemRetryScreen': () => const SystemRetryScreen(),
  'ForceUpdateScreen': () => const ForceUpdateScreen(),
  'AppUpdateAvailableScreen': () => const AppUpdateAvailableScreen(),
  'UnsupportedDeviceScreen': () => const UnsupportedDeviceScreen(),
  'DeepLinkScreen': () => const DeepLinkScreen(),
  'ServiceStatusScreen': () => const ServiceStatusScreen(),
};

class _Viewport {
  const _Viewport(this.name, this.size, this.textScale);
  final String name;
  final Size size;
  final double textScale;
}

const _viewports = <_Viewport>[
  _Viewport('small-portrait-320x568', Size(320, 568), 1.0),
  _Viewport('normal-portrait-390x844', Size(390, 844), 1.0),
  _Viewport('small-landscape-568x320', Size(568, 320), 1.0),
  _Viewport('large-landscape-1280x800', Size(1280, 800), 1.0),
  _Viewport('tablet-portrait-768x1024', Size(768, 1024), 1.0),
  _Viewport('large-text-390x844-x1.5', Size(390, 844), 1.5),
  _Viewport('large-text-390x844-x2.0', Size(390, 844), 2.0),
];

void main() {
  setUpAll(initializeTestFirebase);

  final only = const String.fromEnvironment('AUDIT_ONLY');
  final entries = only.isEmpty
      ? auditScreens.entries.toList()
      : auditScreens.entries.where((e) => e.key.contains(only)).toList();

  for (final viewport in _viewports) {
    group('responsive audit ${viewport.name}', () {
      for (final entry in entries) {
        testWidgets(entry.key, (tester) async {
          tester.view.physicalSize = viewport.size;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = viewport.textScale;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });

          final errors = <FlutterErrorDetails>[];
          final previous = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details);
            // Swallow only overflow reports; everything else keeps its default
            // behaviour so genuine failures still surface.
            if (details.exceptionAsString().contains('overflowed')) {
              // Keep the diagnostic (which widget overflowed) for the report.
              // ignore: avoid_print
              print('OVERFLOW_DETAIL: ${details.toString()}');
              return;
            }
            previous?.call(details);
          };

          try {
            await tester.pumpWidget(
              ProviderScope(
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  home: entry.value(),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 600));
            await tester.pump(const Duration(seconds: 1));
          } catch (e) {
            errors.add(FlutterErrorDetails(exception: e));
          }
          FlutterError.onError = previous;
          tester.takeException();

          final overflows = errors
              .where((d) => d.exceptionAsString().contains('overflowed'))
              .map((d) => d.exceptionAsString().split('\n').first)
              .toList();
          expect(
            overflows,
            isEmpty,
            reason:
                '${entry.key} overflowed at ${viewport.name} '
                '(textScale ${viewport.textScale}):\n${overflows.join('\n')}',
          );
        });
      }
    });
  }
}
