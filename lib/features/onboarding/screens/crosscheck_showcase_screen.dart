import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/debug/debug_showcase_repository.dart';
import 'splash_screen.dart';
import 'welcome_screen.dart';
import 'onboarding_screen_1.dart';
import 'onboarding_screen_2.dart';
import 'onboarding_screen_3.dart';
import 'package:postgram/features/authentication/screens/login_screen.dart';
import 'package:postgram/features/authentication/screens/account_setup_screen.dart';

import 'package:postgram/features/profile/screens/settings/profile_settings_screen.dart';
import 'package:postgram/screens/close_friends_screen.dart';
import 'package:postgram/features/followers/screens/mutual_followers_screen.dart';
import 'package:postgram/features/discovery/screens/suggested_for_you_screen.dart';
import 'package:postgram/features/followers/screens/follow_requests_screen.dart';
import 'package:postgram/features/followers/screens/following_screen.dart';
import 'package:postgram/features/followers/screens/followers_screen.dart';
import 'package:postgram/features/profiles/screens/profile_media_screen.dart';
import 'package:postgram/features/profiles/models/profile_media_model.dart';
import 'package:postgram/features/profiles/screens/profile_replies_screen.dart';
import 'package:postgram/features/profiles/screens/user_profile_view_screen.dart';
import 'package:postgram/features/media/screens/media_viewer_screen.dart';
import 'package:postgram/features/media/models/media_item_model.dart';
import 'package:postgram/features/media/screens/avatar_lightbox_screen.dart';
import 'package:postgram/features/profiles/screens/edit_cover_screen.dart';
import 'package:postgram/features/profiles/screens/edit_profile_photo_screen.dart';
import 'package:postgram/features/profiles/screens/edit_profile_screen.dart';
import 'package:postgram/features/profiles/screens/profile_screen.dart';
import 'package:postgram/features/editor/screens/photo_editor_screen.dart';
import 'package:postgram/features/posts/screens/multiple_images_picker_screen.dart';
import 'package:postgram/features/posts/screens/publish_success_screen.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/features/posts/screens/gif_picker_screen.dart';
import 'package:postgram/features/drafts/screens/drafts_screen.dart';
import 'package:postgram/features/editor/screens/video_editor_screen.dart';
import 'package:postgram/features/posts/screens/select_video_screen.dart';
import 'package:postgram/features/polls/screens/create_poll_screen.dart';
import 'package:postgram/features/posts/screens/create_post_rich_screen.dart';
import 'package:postgram/features/posts/screens/create_post_screen.dart';
import 'package:postgram/features/posts/screens/tag_people_screen.dart';
import 'package:postgram/features/stories/screens/stories_feed_screen.dart';
import 'package:postgram/features/posts/screens/schedule_post_screen.dart';
import 'package:postgram/features/posts/screens/publishing_post_screen.dart';
import 'package:postgram/features/posts/screens/scheduled_posts_screen.dart';
import 'package:postgram/features/links/screens/add_link_screen.dart';
import 'package:postgram/features/bookmarks/screens/bookmarks_screen.dart';
import 'package:postgram/features/posts/screens/quote_post_screen.dart';
import 'package:postgram/features/posts/screens/reposts_screen.dart';
import 'package:postgram/features/comments/screens/reply_post_screen.dart';
import 'package:postgram/features/comments/screens/comments_dark_screen.dart';
import 'package:postgram/features/posts/screens/post_detail_view_screen.dart';
import 'package:postgram/features/posts/screens/post_menu_sheet_screen.dart';
import 'package:postgram/features/feed/screens/filter/filter_feed_screen.dart';
import 'package:postgram/features/live/screens/live_summary_screen.dart';
import 'package:postgram/features/live/screens/live_invite_guests_screen.dart';
import 'package:postgram/features/live/screens/live_stream_viewer_screen.dart';
import 'package:postgram/features/live/screens/live_streams_screen.dart';
import 'package:postgram/features/audio_library/screens/audio_library_screen.dart';
import 'package:postgram/features/reels/screens/reel_viewer_screen.dart';
import 'package:postgram/features/reels/screens/reels_feed_screen.dart';
import 'package:postgram/features/story_highlights/screens/new_highlight_screen.dart';

import 'package:postgram/features/stories/screens/story_archive_screen.dart';
import 'package:postgram/features/stories/screens/story_insights_screen.dart';
import 'package:postgram/features/stories/screens/story_viewers_screen.dart';
import 'package:postgram/features/stories/screens/question_sticker_screen.dart';
import 'package:postgram/features/stories/screens/story_audience_screen.dart';
import 'package:postgram/features/polls/screens/poll_editor_screen.dart';
import 'package:postgram/features/trending/screens/topic_detail_screen.dart';
import 'package:postgram/features/trending/screens/trending_hashtags_screen.dart';
import 'package:postgram/features/trending/screens/trending_topics_screen.dart';
import 'package:postgram/features/feed/screens/latest_feed_screen.dart';
import 'package:postgram/features/discovery/screens/popular_accounts_screen.dart';
import 'package:postgram/features/search/screens/recent_searches_screen.dart';
import 'package:postgram/features/search/screens/search_results_media_screen.dart';
import 'package:postgram/features/search/screens/search_results_posts_screen.dart';
import 'package:postgram/features/hashtags/screens/hashtag_detail_screen.dart';
import 'package:postgram/screens/crosscheck_ui_101.dart';
import 'package:postgram/screens/crosscheck_ui_102.dart';
import 'package:postgram/screens/crosscheck_ui_103.dart';
import 'package:postgram/screens/crosscheck_ui_104.dart';
import 'package:postgram/screens/crosscheck_ui_105.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Interactive UI Showcase for Crosscheck images a (1) to a (105)
class CrosscheckShowcaseScreen extends ConsumerStatefulWidget {
  const CrosscheckShowcaseScreen({super.key});

  @override
  ConsumerState<CrosscheckShowcaseScreen> createState() =>
      _CrosscheckShowcaseScreenState();
}

class _CrosscheckShowcaseScreenState
    extends ConsumerState<CrosscheckShowcaseScreen> {
  int _selectedIndex = 0;
  String _selectedBatch = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _restoreSavedBatch();
  }

  Future<void> _restoreSavedBatch() async {
    final saved = await ref
        .read(debugShowcaseRepositoryProvider)
        .getSavedShowcaseBatch();
    if (mounted && saved.isNotEmpty) {
      setState(() => _selectedBatch = saved);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_ScreenInfo> _buildScreens(DebugDiagnostics? diag) {
    final sampleMediaUrl = diag?.sampleMedia?.mediaUrl ?? '';
    final sampleAvatarUrl = diag?.samplePost?.authorPhotoUrl ?? '';
    final samplePost = diag?.samplePost ??
        PostModel(
          id: 'p_preview',
          authorUid: diag?.uid ?? '',
          authorDisplayName: 'Postgram Creator',
          authorUsername: 'postgram_user',
          authorPhotoUrl: sampleAvatarUrl,
          content: 'Live post preview',
          createdAt: DateTime.now(),
          likesCount: 0,
          commentsCount: 0,
        );
    final sampleMedia = diag?.sampleMedia ??
        MediaItem(
          id: 'item1',
          userId: diag?.uid ?? '',
          username: samplePost.authorUsername,
          mediaUrl: sampleMediaUrl,
          type: MediaType.image,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
    return [
    // --- Batch 1-20 ---
    const _ScreenInfo(
      id: 'a (1)',
      batch: '1-20',
      title: 'User Profile View',
      description: 'Sarah Wilson user profile view with bio and feed',
      route: '/user-profile',
      widget: UserProfileViewScreen(),
    ),
    const _ScreenInfo(
      id: 'a (2)',
      batch: '1-20',
      title: 'Saved Bookmarks',
      description: 'Organize saved posts, videos, and media',
      route: '/bookmarks',
      widget: BookmarksScreen(),
    ),
    const _ScreenInfo(
      id: 'a (3)',
      batch: '1-20',
      title: 'Live Stream Summary',
      description:
          'Live broadcast ended stats, total viewers, comments, new followers',
      route: '/live-summary',
      widget: LiveSummaryScreen(),
    ),
    const _ScreenInfo(
      id: 'a (4)',
      batch: '1-20',
      title: 'Invite Guests to Live',
      description: 'Search friends and invite guests to join live broadcast',
      route: '/live-invite-guests',
      widget: LiveInviteGuestsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (5)',
      batch: '1-20',
      title: 'Live Stream Viewer',
      description:
          'Live stream player with live comments, hearts, and gift option',
      route: '/live-stream-viewer',
      widget: LiveStreamViewerScreen(),
    ),

    // --- Batch 23-30 ---
    const _ScreenInfo(
      id: 'a (23)',
      batch: '23-30',
      title: 'Live Stream Send Gift',
      description: 'Send gift sheet overlay during live broadcast',
      route: '/live-stream-viewer',
      widget: LiveStreamViewerScreen(),
    ),
    const _ScreenInfo(
      id: 'a (24)',
      batch: '23-30',
      title: 'Live Streams Discovery',
      description: 'Discover active live streams categorized by topics',
      route: '/live-streams',
      widget: LiveStreamsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (25)',
      batch: '23-30',
      title: 'Edit Cover Frame',
      description: 'Edit cover image, frame selection, and text options',
      route: '/edit-cover',
      widget: EditCoverScreen(),
    ),
    const _ScreenInfo(
      id: 'a (26)',
      batch: '23-30',
      title: 'Audio Library',
      description: 'Browse trending audio tracks and saved sounds',
      route: '/audio-library',
      widget: AudioLibraryScreen(),
    ),
    const _ScreenInfo(
      id: 'a (27)',
      batch: '23-30',
      title: 'Video Editor Timeline',
      description: 'Video trim, split, speed, volume, and transition tools',
      route: '/video-editor',
      widget: VideoEditorScreen(),
    ),
    const _ScreenInfo(
      id: 'a (28)',
      batch: '23-30',
      title: 'Create Post with Music',
      description:
          'Rich post creation with music track, gallery, and flash options',
      route: '/create-post',
      widget: CreatePostScreen(),
    ),
    const _ScreenInfo(
      id: 'a (29)',
      batch: '23-30',
      title: 'Reel Fullscreen Viewer',
      description: 'Full screen vertical reel player with interaction buttons',
      route: '/reel-viewer',
      widget: ReelViewerScreen(reelId: 'r1'),
    ),
    const _ScreenInfo(
      id: 'a (30)',
      batch: '23-30',
      title: 'Reels Feed',
      description: 'Short video reels feed with audio track label',
      route: '/reels-feed',
      widget: ReelsFeedScreen(),
    ),

    // --- Batch 31-40 ---
    const _ScreenInfo(
      id: 'a (31)',
      batch: '31-40',
      title: 'New Highlight Picker',
      description:
          'Select stories from archive to create new profile highlight',
      route: '/new-highlight',
      widget: NewHighlightScreen(),
    ),
    const _ScreenInfo(
      id: 'a (32)',
      batch: '31-40',
      title: 'Story Highlights',
      description: 'Profile story highlights list with story count',
      route: '/story-highlights',
      widget: NewHighlightScreen(),
    ),
    const _ScreenInfo(
      id: 'a (33)',
      batch: '31-40',
      title: 'Story Archive',
      description: 'Calendar view of archived photos and video stories',
      route: '/story-archive',
      widget: StoryArchiveScreen(),
    ),
    const _ScreenInfo(
      id: 'a (34)',
      batch: '31-40',
      title: 'Story Insights',
      description: 'Story views analytics, impressions, and viewer stats',
      route: '/story-insights',
      widget: StoryInsightsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (35)',
      batch: '31-40',
      title: 'Story Viewers',
      description: 'List of users who viewed your story with search',
      route: '/story-viewers',
      widget: StoryViewersScreen(),
    ),
    const _ScreenInfo(
      id: 'a (36)',
      batch: '31-40',
      title: 'Question Sticker Editor',
      description: 'Ask me anything question sticker editor for stories',
      route: '/question-sticker',
      widget: QuestionStickerScreen(),
    ),
    const _ScreenInfo(
      id: 'a (37)',
      batch: '31-40',
      title: 'Story Audience',
      description: 'Story privacy settings: Everyone, Close Friends, Custom',
      route: '/story-audience',
      widget: StoryAudienceScreen(),
    ),
    const _ScreenInfo(
      id: 'a (38)',
      batch: '31-40',
      title: 'Poll Editor',
      description: 'Create and edit interactive poll questions and options',
      route: '/poll-editor',
      widget: PollEditorScreen(),
    ),
    const _ScreenInfo(
      id: 'a (39)',
      batch: '31-40',
      title: 'Add Music Picker',
      description: 'Search and pick trending music tracks for stories or posts',
      route: '/audio-library',
      widget: AudioLibraryScreen(),
    ),
    const _ScreenInfo(
      id: 'a (40)',
      batch: '31-40',
      title: 'Trending Topic Detail',
      description:
          'Detailed view of selected trending topic and related discussions',
      route: '/topic-detail',
      widget: TopicDetailScreen(topicName: 'Technology'),
    ),

    // --- Batch 41-50 ---
    const _ScreenInfo(
      id: 'a (41)',
      batch: '41-50',
      title: 'Home Feed (Explore retired)',
      description: 'Trending, Popular Accounts and Channels live on Home now',
      route: '/home',
      widget: LatestFeedScreen(),
    ),
    const _ScreenInfo(
      id: 'a (43)',
      batch: '41-50',
      title: 'Suggested for You',
      description: 'Recommended accounts based on interests and connections',
      route: '/suggested-for-you',
      widget: SuggestedForYouScreen(),
    ),
    const _ScreenInfo(
      id: 'a (44)',
      batch: '41-50',
      title: 'Popular Accounts',
      description:
          'Top creator profiles sorted by category with follow buttons',
      route: '/popular-accounts',
      widget: PopularAccountsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (45)',
      batch: '41-50',
      title: 'Trending Hashtags',
      description:
          'Top trending hashtags with post counts and growth percentage',
      route: '/trending-hashtags',
      widget: TrendingHashtagsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (46)',
      batch: '41-50',
      title: 'Trending Topics',
      description: 'Top trending topics across technology, sports, travel',
      route: '/trending-topics',
      widget: TrendingTopicsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (47)',
      batch: '41-50',
      title: 'Recent Searches',
      description:
          'Search screen with recent search history for people and hashtags',
      route: '/recent-searches',
      widget: RecentSearchesScreen(),
    ),
    const _ScreenInfo(
      id: 'a (48)',
      batch: '41-50',
      title: 'Search Results Media',
      description:
          'Search results media grid for mountain photography and nature',
      route: '/search-results-media',
      widget: SearchResultsMediaScreen(),
    ),
    const _ScreenInfo(
      id: 'a (49)',
      batch: '41-50',
      title: 'Hashtag Detail',
      description:
          'Detailed hashtag page for #Travel with top and latest posts',
      route: '/hashtag-detail',
      widget: HashtagDetailScreen(hashtag: 'Travel'),
    ),
    const _ScreenInfo(
      id: 'a (50)',
      batch: '41-50',
      title: 'Search Results Posts',
      description:
          'Search results list for Flutter posts and community updates',
      route: '/search-results-posts',
      widget: SearchResultsPostsScreen(),
    ),

    // --- Batch 51-60 ---
    const _ScreenInfo(
      id: 'a (57)',
      batch: '51-60',
      title: 'Splash Screen',
      description: 'Flying bird logo, ripple rings, tagline & spinner',
      route: '/',
      widget: SplashScreen(),
    ),
    const _ScreenInfo(
      id: 'a (56)',
      batch: '51-60',
      title: 'Welcome Screen',
      description: 'Social group illustration, Get Started & Sign In',
      route: '/welcome',
      widget: WelcomeScreen(),
    ),
    const _ScreenInfo(
      id: 'a (55)',
      batch: '51-60',
      title: 'Onboarding 1',
      description:
          'Connect with People, circle of friends card & 3-bar indicator',
      route: '/onboarding',
      widget: OnboardingScreen1(),
    ),
    const _ScreenInfo(
      id: 'a (54)',
      batch: '51-60',
      title: 'Onboarding 2',
      description: 'Share Your World, woman with phone & polaroids',
      route: '/onboarding/2',
      widget: OnboardingScreen2(),
    ),
    const _ScreenInfo(
      id: 'a (53)',
      batch: '51-60',
      title: 'Onboarding 3',
      description: 'Join the Community, hands holding phones & Get Started CTA',
      route: '/onboarding/3',
      widget: OnboardingScreen3(),
    ),
    const _ScreenInfo(
      id: 'a (52)',
      batch: '51-60',
      title: 'Login Screen',
      description: 'Welcome Back header, email/password fields, social logins',
      route: '/login',
      widget: LoginScreen(),
    ),
    const _ScreenInfo(
      id: 'a (51)',
      batch: '51-60',
      title: 'Account Setup',
      description: 'Create Account, full name, email, password & Continue CTA',
      route: '/account-setup',
      widget: AccountSetupScreen(),
    ),

    // --- Batch 61-70 ---
    const _ScreenInfo(
      id: 'a (61)',
      batch: '61-70',
      title: 'Profile Settings',
      description: 'Edit profile, account privacy, notifications, help center',
      route: '/profile-settings',
      widget: ProfileSettingsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (62)',
      batch: '61-70',
      title: 'Close Friends List',
      description: 'Manage close friends list with add/remove indicators',
      route: '/close-friends',
      widget: CloseFriendsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (63)',
      batch: '61-70',
      title: 'Mutual Followers',
      description: 'List of mutual connections and shared followers',
      route: '/mutual-followers',
      widget: MutualFollowersScreen(),
    ),
    const _ScreenInfo(
      id: 'a (64)',
      batch: '61-70',
      title: 'Suggested for You',
      description: 'Discovery screen with recommended user profiles',
      route: '/suggested-for-you',
      widget: SuggestedForYouScreen(),
    ),
    const _ScreenInfo(
      id: 'a (65)',
      batch: '61-70',
      title: 'Follow Requests',
      description: 'Pending follower requests with accept/decline actions',
      route: '/follow-requests',
      widget: FollowRequestsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (66)',
      batch: '61-70',
      title: 'Following List',
      description: 'Accounts you follow with search and unfollow options',
      route: '/following',
      widget: FollowingScreen(),
    ),
    const _ScreenInfo(
      id: 'a (67)',
      batch: '61-70',
      title: 'Followers List',
      description: 'List of followers with remove options',
      route: '/followers',
      widget: FollowersScreen(uid: 'u1'),
    ),
    _ScreenInfo(
      id: 'a (68)',
      batch: '61-70',
      title: 'Profile Media Grid',
      description: 'Grid of uploaded photos and videos on profile',
      route: '/profile-media',
      widget: ProfileMediaScreen(
        uid: 'u1',
        username: 'sarah_wilson',
        stats: ProfileStats(
            postsCount: 142,
            followersCount: 12800,
            followingCount: 450,
            mediaCount: 88),
      ),
    ),
    const _ScreenInfo(
      id: 'a (69)',
      batch: '61-70',
      title: 'Profile Replies & Likes',
      description: 'Profile tabs showing user replies, posts, media, and likes',
      route: '/profile-replies',
      widget: ProfileRepliesScreen(),
    ),
    const _ScreenInfo(
      id: 'a (70)',
      batch: '61-70',
      title: 'Profile Replies',
      description: 'User replies and comment activity timeline',
      route: '/profile-replies',
      widget: ProfileRepliesScreen(),
    ),

    // --- Batch 71-80 ---
    const _ScreenInfo(
      id: 'a (71)',
      batch: '71-80',
      title: 'User Profile View',
      description: 'Public profile view of another user with follow action',
      route: '/user-profile',
      widget: UserProfileViewScreen(),
    ),
    _ScreenInfo(
      id: 'a (72)',
      batch: '71-80',
      title: 'Media Viewer Lightbox',
      description: 'Full-screen media viewer with photo/video controls',
      route: '/media-viewer',
      widget: MediaViewerScreen(mediaItem: sampleMedia),
    ),
    _ScreenInfo(
      id: 'a (73)',
      batch: '71-80',
      title: 'Avatar Lightbox',
      description: 'Full-screen profile photo zoom lightbox',
      route: '/avatar-lightbox',
      widget: AvatarLightboxScreen(
        imageUrl: sampleAvatarUrl,
        userName: samplePost.authorDisplayName,
        userHandle: samplePost.authorUsername,
      ),
    ),
    const _ScreenInfo(
      id: 'a (74)',
      batch: '71-80',
      title: 'Edit Cover Photo',
      description: 'Crop and adjust profile cover banner photo',
      route: '/edit-cover',
      widget: EditCoverScreen(),
    ),
    const _ScreenInfo(
      id: 'a (75)',
      batch: '71-80',
      title: 'Edit Profile Photo',
      description: 'Change and crop profile avatar image',
      route: '/edit-profile-photo',
      widget: EditProfilePhotoScreen(),
    ),
    const _ScreenInfo(
      id: 'a (76)',
      batch: '71-80',
      title: 'Edit Profile Screen',
      description: 'Edit name, username, bio, links, and website',
      route: '/edit-profile',
      widget: EditProfileScreen(),
    ),
    const _ScreenInfo(
      id: 'a (77)',
      batch: '71-80',
      title: 'Main Profile Screen',
      description:
          'Personal profile with posts, followers count, and settings icon',
      route: '/profile',
      widget: ProfileScreen(uid: 'u1'),
    ),
    _ScreenInfo(
      id: 'a (78)',
      batch: '71-80',
      title: 'Photo Editor',
      description: 'Filters, brightness, contrast, and crop tools for photos',
      route: '/photo-editor',
      widget: PhotoEditorScreen(imageUrl: sampleMediaUrl),
    ),
    const _ScreenInfo(
      id: 'a (79)',
      batch: '71-80',
      title: 'Multiple Images Picker',
      description: 'Select multiple photos from gallery for post creation',
      route: '/multiple-images-picker',
      widget: MultipleImagesPickerScreen(),
    ),
    _ScreenInfo(
      id: 'a (80)',
      batch: '71-80',
      title: 'Publish Success',
      description: 'Confirmation screen after post is published',
      route: '/publish-success',
      widget: PublishSuccessScreen(post: samplePost),
    ),

    // --- Batch 81-90 ---
    const _ScreenInfo(
      id: 'a (81)',
      batch: '81-90',
      title: 'GIF Picker Screen',
      description: 'Search and select trending GIFs for posts or comments',
      route: '/gif-picker',
      widget: GifPickerScreen(),
    ),
    const _ScreenInfo(
      id: 'a (82)',
      batch: '81-90',
      title: 'Post Drafts',
      description: 'Manage saved post drafts with edit and delete options',
      route: '/drafts',
      widget: DraftsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (83)',
      batch: '81-90',
      title: 'Video Editor',
      description: 'Trim, add audio, and edit video clip parameters',
      route: '/video-editor',
      widget: VideoEditorScreen(),
    ),
    const _ScreenInfo(
      id: 'a (84)',
      batch: '81-90',
      title: 'Select Video',
      description: 'Choose video files from local gallery',
      route: '/select-video',
      widget: SelectVideoScreen(),
    ),
    const _ScreenInfo(
      id: 'a (85)',
      batch: '81-90',
      title: 'Create Poll',
      description: 'Add poll question, options, and duration settings',
      route: '/create-poll',
      widget: CreatePollScreen(),
    ),
    const _ScreenInfo(
      id: 'a (86)',
      batch: '81-90',
      title: 'Create Rich Post',
      description:
          'Rich text formatting, attachments, audience picker for post',
      route: '/create-post-rich',
      widget: CreatePostRichScreen(),
    ),
    const _ScreenInfo(
      id: 'a (87)',
      batch: '81-90',
      title: 'Tag People',
      description: 'Search and tag friends in post media',
      route: '/tag-people',
      widget: TagPeopleScreen(),
    ),
    const _ScreenInfo(
      id: 'a (88)',
      batch: '81-90',
      title: 'Stories Feed',
      description: 'Top horizontal story bubbles and full story viewer feed',
      route: '/stories-feed',
      widget: StoriesFeedScreen(),
    ),
    const _ScreenInfo(
      id: 'a (89)',
      batch: '81-90',
      title: 'Schedule Post',
      description: 'Set date and time to publish scheduled posts automatically',
      route: '/schedule-post',
      widget: SchedulePostScreen(),
    ),
    const _ScreenInfo(
      id: 'a (90)',
      batch: '81-90',
      title: 'Publishing Post Progress',
      description: 'Upload progress bar and background publishing status',
      route: '/publishing-post',
      widget: PublishingPostScreen(),
    ),

    // --- Batch 91-100 ---
    const _ScreenInfo(
      id: 'a (91)',
      batch: '91-100',
      title: 'Scheduled Posts List',
      description: 'List of scheduled upcoming posts with edit options',
      route: '/scheduled-posts',
      widget: ScheduledPostsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (92)',
      batch: '91-100',
      title: 'Add Link to Post',
      description: 'Attach web URLs and link metadata previews to posts',
      route: '/add-link',
      widget: AddLinkScreen(),
    ),
    const _ScreenInfo(
      id: 'a (93)',
      batch: '91-100',
      title: 'Saved Bookmarks',
      description: 'Saved posts organized into collections and tags',
      route: '/bookmarks',
      widget: BookmarksScreen(),
    ),
    const _ScreenInfo(
      id: 'a (94)',
      batch: '91-100',
      title: 'Quote Post',
      description: 'Quote another user post with custom commentary',
      route: '/quote-post',
      widget: QuotePostScreen(),
    ),
    const _ScreenInfo(
      id: 'a (95)',
      batch: '91-100',
      title: 'Reposts List',
      description: 'List of users who reposted or shared the post',
      route: '/reposts',
      widget: RepostsScreen(),
    ),
    const _ScreenInfo(
      id: 'a (96)',
      batch: '91-100',
      title: 'Reply to Post',
      description: 'Threaded reply screen with rich text input',
      route: '/reply-post',
      widget: ReplyPostScreen(),
    ),
    const _ScreenInfo(
      id: 'a (97)',
      batch: '91-100',
      title: 'Comments Dark Mode',
      description: 'Dark themed comments section with nested replies',
      route: '/comments-dark',
      widget: CommentsDarkScreen(),
    ),
    const _ScreenInfo(
      id: 'a (98)',
      batch: '91-100',
      title: 'Post Detail View',
      description:
          'Sophia Martinez post with Daniel Kim comment and recommendations',
      route: '/post-detail-view',
      widget: PostDetailViewScreen(),
    ),
    const _ScreenInfo(
      id: 'a (99)',
      batch: '91-100',
      title: 'Post Options Menu',
      description:
          'Interactive post modal bottom sheet with actions like save, unfollow',
      route: '/post-menu-sheet',
      widget: PostMenuSheetScreen(),
    ),
    const _ScreenInfo(
      id: 'a (100)',
      batch: '91-100',
      title: 'Feed Filters',
      description:
          'Content types, date ranges, people and topic filter options',
      route: '/filter-feed',
      widget: FilterFeedScreen(),
    ),

    // --- Batch 101-105 ---
    const _ScreenInfo(
      id: 'a (101)',
      batch: '101-105',
      title: 'Feed Preferences',
      description:
          'Personalize feed, content preferences, topics, muted keywords',
      route: '/feed-preferences',
      widget: CrosscheckUI101(),
    ),
    const _ScreenInfo(
      id: 'a (102)',
      batch: '101-105',
      title: 'Recommended Feed',
      description:
          'For You / Following feed with search bar & recommended cards',
      route: '/recommended-feed',
      widget: CrosscheckUI102(),
    ),
    const _ScreenInfo(
      id: 'a (103)',
      batch: '101-105',
      title: 'Latest Feed & Audio',
      description: 'Latest feed tab with podcast player card & new posts toast',
      route: '/latest-feed-audio',
      widget: CrosscheckUI103(),
    ),
    const _ScreenInfo(
      id: 'a (104)',
      batch: '101-105',
      title: 'Location-Tagged Feed',
      description: 'Feed items with location badges & featured top comments',
      route: '/location-tagged-feed',
      widget: CrosscheckUI104(),
    ),
    const _ScreenInfo(
      id: 'a (105)',
      batch: '101-105',
      title: 'Add Location',
      description:
          'Location search, nearby locations list & recently selected places',
      route: '/add-location-picker',
      widget: CrosscheckUI105(),
    ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final diag = ref.watch(debugDiagnosticsProvider).valueOrNull;
    final screens = _buildScreens(diag);
    final q = _searchQuery.trim().toLowerCase();
    final filtered = screens.where((s) {
      final batchMatch = _selectedBatch == 'All' || s.batch == _selectedBatch;
      final queryMatch = q.isEmpty ||
          s.id.toLowerCase().contains(q) ||
          s.title.toLowerCase().contains(q) ||
          s.description.toLowerCase().contains(q) ||
          s.route.toLowerCase().contains(q);
      return batchMatch && queryMatch;
    }).toList();

    final safeIndex = _selectedIndex < filtered.length ? _selectedIndex : 0;
    final current = filtered.isNotEmpty ? filtered[safeIndex] : screens.first;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1B4B),
        foregroundColor: Colors.white,
        title: const Text(
          'Crosscheck UI Showcase (All Screens)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Open in Route',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => context.go(current.route),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(42),
          child: Container(
            color: const Color(0xFF14122E),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _batchFilterChip('All'),
                  const SizedBox(width: 8),
                  _batchFilterChip('1-20'),
                  const SizedBox(width: 8),
                  _batchFilterChip('23-30'),
                  const SizedBox(width: 8),
                  _batchFilterChip('31-40'),
                  const SizedBox(width: 8),
                  _batchFilterChip('41-50'),
                  const SizedBox(width: 8),
                  _batchFilterChip('51-60'),
                  const SizedBox(width: 8),
                  _batchFilterChip('61-70'),
                  const SizedBox(width: 8),
                  _batchFilterChip('71-80'),
                  const SizedBox(width: 8),
                  _batchFilterChip('81-90'),
                  const SizedBox(width: 8),
                  _batchFilterChip('91-100'),
                  const SizedBox(width: 8),
                  _batchFilterChip('101-105'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() {
                _searchQuery = v;
                _selectedIndex = 0;
              }),
              decoration: InputDecoration(
                hintText: 'Search screens by title, ID, or route...',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                            _selectedIndex = 0;
                          });
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: context.palette.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          // Selector chips for each screen
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            color: context.palette.surface,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(filtered.length, (index) {
                  final item = filtered[index];
                  final isSelected = index == safeIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${item.id}: ${item.title}'),
                      selected: isSelected,
                      selectedColor: const Color(0xFF6D28D9),
                      labelStyle: TextStyle(
                        color:
                            isSelected ? Colors.white : const Color(0xFF334155),
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 12.5,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedIndex = index);
                      },
                    ),
                  );
                }),
              ),
            ),
          ),

          // Subtitle / Description banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFFE2E8F0),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 16, color: Color(0xFF475569)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${current.id} - ${current.title}: ${current.description}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          // Active Screen Widget
          Expanded(
            child: ClipRect(
              child: current.widget,
            ),
          ),
        ],
      ),
    );
  }

  Widget _batchFilterChip(String label) {
    final isSelected = _selectedBatch == label;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: const Color(0xFF8B5CF6),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : context.palette.textMuted,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12,
      ),
      backgroundColor: const Color(0xFF1E1B4B),
      onSelected: (val) {
        if (val) {
          setState(() {
            _selectedBatch = label;
            _selectedIndex = 0;
          });
          ref.read(debugShowcaseRepositoryProvider).saveShowcaseBatch(label);
        }
      },
    );
  }
}

class _ScreenInfo {
  final String id;
  final String batch;
  final String title;
  final String description;
  final String route;
  final Widget widget;

  const _ScreenInfo({
    required this.id,
    required this.batch,
    required this.title,
    required this.description,
    required this.route,
    required this.widget,
  });
}
