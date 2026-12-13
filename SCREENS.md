# Postgram - Screen Inventory

Total screen classes: 229

| Screen class | File | Category | AppBar title (literal) | Route(s) |
|---|---|---|---|---|
| _RouteErrorScreen | `core/network/app_router.dart` | core | - | `/profile`, `/voice-notes/player` |
| AudioLibraryScreen | `features/audio_library/screens/audio_library_screen.dart` | audio_library | Add Music | `/audio-library` |
| AccountSetupScreen | `features/authentication/screens/account_setup_screen.dart` | authentication | - | `/account-setup` |
| ChooseUsernameScreen | `features/authentication/screens/choose_username_screen.dart` | authentication | - | `/choose-username` |

| ForgotPasswordScreen | `features/authentication/screens/forgot_password_screen.dart` | authentication | - | `/forgot-password` |
| LoginScreen | `features/authentication/screens/login_screen.dart` | authentication | Use another Google account | `/followers`, `/following`, `/login` |
| PhoneAuthScreen | `features/authentication/screens/phone_auth_screen.dart` | authentication | Phone Number Verification | `/phone-auth` |
| RegisterScreen | `features/authentication/screens/register_screen.dart` | authentication | - | `/register` |
| ResetPasswordScreen | `features/authentication/screens/reset_password_screen.dart` | authentication | Reset Password | `/reset-password` |

| SessionExpiredScreen | `features/authentication/screens/session_expired_screen.dart` | authentication | - | `/session-expired` |
| SetupCompleteScreen | `features/authentication/screens/setup_complete_screen.dart` | authentication | - | `/setup-complete` |
| VerifyEmailScreen | `features/authentication/screens/verify_email_screen.dart` | authentication | - | `/verify-email` |
| BookmarksScreen | `features/bookmarks/screens/bookmarks_screen.dart` | bookmarks | ${collection.postCount} items | `/bookmarks` |
| SavedGridScreen | `features/bookmarks/screens/saved_grid_screen.dart` | bookmarks | Open post | `/saved-grid` |

| ActiveCallScreen | `features/calls/screens/active_call_screen.dart` | calls | - | - |
| IncomingCallScreen | `features/calls/screens/active_call_screen.dart` | calls | - | `/calls/incoming` |
| BlockedCallersScreen | `features/calls/screens/blocked_callers_screen.dart` | calls | Blocked Callers | `/calls/settings/blocked` |
| CallHistoryScreen | `features/calls/screens/call_history_screen.dart` | calls | Call History | `/calls/history` |
| CallParticipantsScreen | `features/calls/screens/call_participants_screen.dart` | calls | Participants | `/calls/participants` |
| CallPermissionsScreen | `features/calls/screens/call_permissions_screen.dart` | calls | Call Permissions | `/calls/permissions` |
| CallSettingsScreen | `features/calls/screens/call_settings_screen.dart` | calls | Call Settings | `/calls/settings` |
| CallsHubScreen | `features/calls/screens/calls_hub_screen.dart` | calls | Calls | `/calls` |
| GroupCallScreen | `features/calls/screens/group_call_screen.dart` | calls | - | `/calls/group`, `/groups/:groupId/call` |

| ChannelHomeScreen | `features/channels/screens/channel_home_screen.dart` | channels | Channel | `/channel/:channelId` |
| BannedMembersScreen | `features/channels/screens/channel_members_screens.dart` | channels | - | `/channel/:channelId/banned` |
| ChannelAdministratorsScreen | `features/channels/screens/channel_members_screens.dart` | channels | - | `/channel/:channelId/administrators` |
| ChannelMembersScreen | `features/channels/screens/channel_members_screens.dart` | channels | - | `/channel/:channelId/members` |
| ChannelPermissionsScreen | `features/channels/screens/channel_members_screens.dart` | channels | - | `/channel/:channelId/permissions` |
| ChannelRolesScreen | `features/channels/screens/channel_members_screens.dart` | channels | - | `/channel/:channelId/roles` |
| MutedMembersScreen | `features/channels/screens/channel_members_screens.dart` | channels | - | `/channel/:channelId/muted` |
| ChannelAnalyticsScreen | `features/channels/screens/channel_moderation_screens.dart` | channels | Pinned Posts | - |
| ChannelModerationQueueScreen | `features/channels/screens/channel_moderation_screens.dart` | channels | Pinned Posts | `/channel/:channelId/moderation` |
| ChannelPinnedPostsScreen | `features/channels/screens/channel_moderation_screens.dart` | channels | Pinned Posts | `/channel/:channelId/pinned` |
| ChannelScheduledPostsScreen | `features/channels/screens/channel_moderation_screens.dart` | channels | Pinned Posts | `/channel/:channelId/scheduled` |
| ChannelPostComposerScreen | `features/channels/screens/channel_post_composer_screen.dart` | channels | Create channel post | `/channel/:channelId/compose` |
| ChannelSearchScreen | `features/channels/screens/channel_search_screen.dart` | channels | - | `/channels/search` |
| ChannelInviteLinkScreen | `features/channels/screens/channel_settings_screens.dart` | channels | Delete this channel? | `/channel/:channelId/invite-link` |
| ChannelNotificationSettingsScreen | `features/channels/screens/channel_settings_screens.dart` | channels | Delete this channel? | `/channel/:channelId/notifications` |
| ChannelRulesScreen | `features/channels/screens/channel_settings_screens.dart` | channels | Delete this channel? | `/channel/:channelId/rules` |
| ChannelSettingsHubScreen | `features/channels/screens/channel_settings_screens.dart` | channels | Delete this channel? | `/channel/:channelId/settings` |
| EditChannelInformationScreen | `features/channels/screens/channel_settings_screens.dart` | channels | Delete this channel? | `/channel/:channelId/edit` |
| InviteToChannelScreen | `features/channels/screens/channel_settings_screens.dart` | channels | Delete this channel? | `/channel/:channelId/invite` |
| ChannelsScreen | `features/channels/screens/channels_screen.dart` | channels | Channels | `/channels` |
| CreateChannelScreen | `features/channels/screens/create_channel_screen.dart` | channels | Create Broadcasting Channel | `/channels/create` |
| ChannelPage | `features/channels/widgets/channel_access.dart` | channels | - | - |

| CollectionDetailScreen | `features/collections/screens/collections_screens.dart` | collections | My Collections | `/collections/detail` |
| CollectionFormScreen | `features/collections/screens/collections_screens.dart` | collections | My Collections | `/collections/edit`, `/collections/new` |
| CollectionSavedPostsScreen | `features/collections/screens/collections_screens.dart` | collections | My Collections | `/collections/add-items` |
| CollectionShareScreen | `features/collections/screens/collections_screens.dart` | collections | My Collections | `/collections/share` |
| MyCollectionsScreen | `features/collections/screens/collections_screens.dart` | collections | My Collections | `/collections` |
| SharedCollectionsScreen | `features/collections/screens/collections_screens.dart` | collections | My Collections | `/collections/shared` |

| CommentsDarkScreen | `features/comments/screens/comments_dark_screen.dart` | comments | - | `/comments-dark` |
| CommentsScreen | `features/comments/screens/comments_screen.dart` | comments | Comments | `/comments/:postId` |
| ReplyPostScreen | `features/comments/screens/reply_post_screen.dart` | comments | - | `/reply-post` |

| CommunitiesScreen | `features/communities/screens/communities_screen.dart` | communities | - | `/communities`, `/communities/topic/:topic` |
| CommunityDetailScreen | `features/communities/screens/community_detail_screen.dart` | communities | Leave community? | `/communities/:communityId` |
| AddMembersScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/calls/invite`, `/communities/:communityId/add-members`, `/communities/add-members` |
| CommunityActivityScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/activity` |

| CommunityInvitationsScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/invite-friends` |
| CommunityRolesScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/:communityId/roles`, `/communities/roles` |
| DiscoverCommunitiesScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/discover` |

| GroupInvitationsScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/invitations`, `/groups/invitations` |
| GroupMediaScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/group-media`, `/groups/:groupId/media` |
| InviteLinkScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/invite-link` |
| JoinRequestsScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/:communityId/join-requests`, `/communities/join-requests` |

| PinnedMessagesScreen | `features/communities/screens/community_extra_screens.dart` | communities | Group Invitations | `/communities/pinned-messages` |
| CommunityRulesScreen | `features/communities/screens/community_rules_screen.dart` | communities | Community Rules | `/communities/:communityId/rules` |
| CommunityMembersScreen | `features/communities/screens/community_settings_screens.dart` | communities | Community privacy | `/communities/:communityId/members` |
| CommunitySettingsScreen | `features/communities/screens/community_settings_screens.dart` | communities | Community privacy | `/communities/:communityId/settings` |
| CreateCommunityScreen | `features/communities/screens/create_community_screen.dart` | communities | Create Community | `/communities/create` |

| AudienceInsightsScreen | `features/creator/screens/creator_screens.dart` | creator | Creator Studio | `/creator/audience`, `/creator/payouts` |
| CreatorAnalyticsScreen | `features/creator/screens/creator_screens.dart` | creator | Creator Studio | `/creator/analytics`, `/creator/content-performance` |
| CreatorStudioScreen | `features/creator/screens/creator_screens.dart` | creator | Creator Studio | `/creator`, `/creator/monetization` |

| ContactMatchesScreen | `features/discovery/screens/contact_matches_screen.dart` | discovery | Contacts access is off | `/contact-matches` |
| FindPeopleScreen | `features/discovery/screens/find_people_screen.dart` | discovery | Find people | `/find-people` |
| PopularAccountsScreen | `features/discovery/screens/popular_accounts_screen.dart` | discovery | Popular Accounts | `/popular-accounts` |
| SuggestedForYouScreen | `features/discovery/screens/suggested_for_you_screen.dart` | discovery | Suggested For You | `/suggested-for-you` |
| DraftsScreen | `features/drafts/screens/drafts_screen.dart` | drafts | Drafts | `/drafts` |
| PhotoEditorScreen | `features/editor/screens/photo_editor_screen.dart` | editor | Postgram | `/editor/photo` (picker → Edit) |
| VideoEditorScreen | `features/editor/screens/video_editor_screen.dart` | editor | - | `/editor/video` (select video → Next) |
| FilterFeedScreen | `features/feed/screens/filter/filter_feed_screen.dart` | feed | @${person.username} | `/filter-feed` |

| LatestFeedScreen | `features/feed/screens/latest_feed_screen.dart` | feed | Report post | `/home` |
| FollowRequestsScreen | `features/followers/screens/follow_requests_screen.dart` | followers | Follow Requests | `/follow-requests` |
| FollowersScreen | `features/followers/screens/followers_screen.dart` | followers | Remove | `/followers`, `/profile/:uid/followers` |
| FollowingScreen | `features/followers/screens/following_screen.dart` | followers | Following | `/following`, `/profile/:uid/following` |
| MutualFollowersScreen | `features/followers/screens/mutual_followers_screen.dart` | followers | Mutual Followers | `/mutual-followers` |
| CreateGroupScreen | `features/groups/screens/create_group_screen.dart` | groups | Create New Group | `/groups/create` |
| GroupDetailScreen | `features/groups/screens/group_detail_screen.dart` | groups | Group | `/groups/:groupId` |
| GroupInviteLinkScreen | `features/groups/screens/group_media_screens.dart` | groups | Group Media | `/groups/:groupId/invite` |

| GroupPinnedMessagesScreen | `features/groups/screens/group_media_screens.dart` | groups | Group Media | `/groups/:groupId/pinned` |
| LeaveGroupScreen | `features/groups/screens/group_media_screens.dart` | groups | Group Media | `/groups/:groupId/leave` |
| GroupAdministratorsScreen | `features/groups/screens/group_members_screens.dart` | groups | View Profile | `/groups/:groupId/administrators` |
| GroupMembersScreen | `features/groups/screens/group_members_screens.dart` | groups | View Profile | `/groups/:groupId/members` |
| EditGroupInformationScreen | `features/groups/screens/group_settings_screens.dart` | groups | Group Settings | `/groups/:groupId/edit-info` |
| GroupPermissionsScreen | `features/groups/screens/group_settings_screens.dart` | groups | Group Settings | `/groups/:groupId/permissions` |
| GroupSettingsScreen | `features/groups/screens/group_settings_screens.dart` | groups | Group Settings | `/groups/:groupId/settings` |
| GroupsScreen | `features/groups/screens/groups_screen.dart` | groups | Groups | `/groups` |

| HashtagDetailScreen | `features/hashtags/screens/hashtag_detail_screen.dart` | hashtags | #${widget.hashtag.replaceAll( | `/hashtag/:name` |
| AddLinkScreen | `features/links/screens/add_link_screen.dart` | links | - | `/add-link` |
| GoLiveScreen | `features/live/screens/live_extra_screens.dart` | live | Go Live | `/live/go` |
| LiveScheduleScreen | `features/live/screens/live_extra_screens.dart` | live | Go Live | `/live/schedule` |
| LiveInviteGuestsScreen | `features/live/screens/live_invite_guests_screen.dart` | live | Invite Guests | `/live-invite-guests` |
| LiveStreamViewerScreen | `features/live/screens/live_stream_viewer_screen.dart` | live | Copy link | - |
| LiveStreamsScreen | `features/live/screens/live_streams_screen.dart` | live | - | `/live` |
| LiveSummaryScreen | `features/live/screens/live_summary_screen.dart` | live | Live Summary | `/live-summary` |
| MarketScreen | `features/market/screens/market_screen.dart` | market | Market | `/market` |
| AvatarLightboxScreen | `features/media/screens/avatar_lightbox_screen.dart` | media | - | - |

| MediaLibraryScreen | `features/media/screens/media_admin_screens.dart` | media | Create album | `/media/library` |
| ModerationCenterScreen | `features/media/screens/media_admin_screens.dart` | media | Create album | `/admin/moderation` |
| StorageManagementScreen | `features/media/screens/media_admin_screens.dart` | media | Create album | `/media/storage`, `/settings/storage` |
| UploadManagerScreen | `features/media/screens/media_admin_screens.dart` | media | Create album | `/media/uploads` |
| MediaViewerScreen | `features/media/screens/media_viewer_screen.dart` | media | - | - |
| ChatDetailScreen | `features/messaging/screens/chat_detail_screen.dart` | messaging | Disappearing messages | `/messaging/chat/:conversationId` |
| ChatListScreen | `features/messaging/screens/chat_list_screen.dart` | messaging | - | `/messaging` |
| NewChatScreen | `features/messaging/screens/new_chat_screen.dart` | messaging | - | `/messaging/new-chat` |

| NotificationDetailsScreen | `features/notifications/screens/notification_variants_screens.dart` | notifications | Notification Details | `/notifications/details` |
| NotificationPreferencesScreen | `features/notifications/screens/notification_variants_screens.dart` | notifications | Notification Details | `/notifications/preferences` |
| NotificationsListScreen | `features/notifications/screens/notification_variants_screens.dart` | notifications | Notification Details | `/notifications/all`, `/notifications/calls`, `/notifications/likes`, `/notifications/mentions`, `/notifications/messages` |
| NotificationsScreen | `features/notifications/screens/notifications_screen.dart` | notifications | Notifications | `/notifications` |
| OnboardingScreen | `features/onboarding/screens/onboarding_screen.dart` | onboarding | - | `/onboarding` |
| PermissionsScreen | `features/onboarding/screens/permissions_screen.dart` | onboarding | - | `/permissions` |
| SelectInterestsScreen | `features/onboarding/screens/select_interests_screen.dart` | onboarding | - | - |

| SplashScreen | `features/onboarding/screens/splash_screen.dart` | onboarding | - | `/` |
| WelcomeScreen | `features/onboarding/screens/welcome_screen.dart` | onboarding | - | `/welcome` |
| CreatePollScreen | `features/polls/screens/create_poll_screen.dart` | polls | - | - |
| PollEditorScreen | `features/polls/screens/poll_editor_screen.dart` | polls | Create a Poll | `/create-poll`, `/polls/editor` |
| PollsScreen | `features/polls/screens/polls_screen.dart` | polls | Polls | `/polls` |
| AddLocationScreen | `features/posts/screens/add_location_screen.dart` | posts | - | `/add-location` |
| AudienceSelectionScreen | `features/posts/screens/audience_selection_screen.dart` | posts | Audience Selection | - |
| CreatePostRichScreen | `features/posts/screens/create_post_rich_screen.dart` | posts | - | `/create-post-rich` |
| CreatePostScreen | `features/posts/screens/create_post_screen.dart` | posts | Add a link | `/create-post` |

| GifPickerScreen | `features/posts/screens/gif_picker_screen.dart` | posts | - | `/gif-picker` |
| MultipleImagesPickerScreen | `features/posts/screens/multiple_images_picker_screen.dart` | posts | Multiple Images | `/multiple-images` |
| PostDetailScreen | `features/posts/screens/post_detail_screen.dart` | posts | Post | - |
| PostDetailViewScreen | `features/posts/screens/post_detail_view_screen.dart` | posts | - | `/post-detail-view` |
| PostInsightsScreen | `features/posts/screens/post_insights_screen.dart` | posts | Post Insights | `/post/:postId/insights` |
| PostMenuSheetScreen | `features/posts/screens/post_menu_sheet_screen.dart` | posts | - | `/post-menu-sheet` |
| PublishSuccessScreen | `features/posts/screens/publish_success_screen.dart` | posts | - | - |
| PublishingPostScreen | `features/posts/screens/publishing_post_screen.dart` | posts | - | `/publishing-post` |

| QuotePostScreen | `features/posts/screens/quote_post_screen.dart` | posts | - | `/quote-post` |
| RepostsScreen | `features/posts/screens/reposts_screen.dart` | posts | Reposts & Quotes | `/post/:postId/reposts`, `/reposts` |
| SchedulePostScreen | `features/posts/screens/schedule_post_screen.dart` | posts | Schedule Post | `/schedule-post-preview` |
| ScheduledPostsScreen | `features/posts/screens/scheduled_posts_screen.dart` | posts | Scheduled Posts | `/scheduled-posts` |
| SelectVideoScreen | `features/posts/screens/select_video_screen.dart` | posts | - | `/select-video` |
| TagPeopleScreen | `features/posts/screens/tag_people_screen.dart` | posts | - | `/tag-people` |
| ProfileSettingsScreen | `features/profile/screens/settings/profile_settings_screen.dart` | profile | Profile Settings | `/profile-settings` |

| BlockedAccountsScreen | `features/profiles/screens/blocked_accounts_screen.dart` | profiles | - | `/settings/blocked-accounts` |
| BlockedProfileScreen | `features/profiles/screens/blocked_profile_screen.dart` | profiles | Postgram | `/blocked/:userId` |
| EditCoverScreen | `features/profiles/screens/edit_cover_screen.dart` | profiles | Remove cover photo? | `/edit-cover` |
| EditProfilePhotoScreen | `features/profiles/screens/edit_profile_photo_screen.dart` | profiles | Edit Profile Photo | `/edit-profile-photo` |
| EditProfileScreen | `features/profiles/screens/edit_profile_screen.dart` | profiles | Edit Profile | `/edit-profile` |
| PinnedPostsScreen | `features/profiles/screens/pinned/pinned_posts_screen.dart` | profiles | Pinned Posts | - |
| ProfileMediaScreen | `features/profiles/screens/profile_media_screen.dart` | profiles | @${widget.username} | `/profile/:uid/media` (Profile → Media → View all) |

| ProfileRepliesScreen | `features/profiles/screens/profile_replies_screen.dart` | profiles | - | `/profile-replies` |
| ProfileScreen | `features/profiles/screens/profile_screen.dart` | profiles | Settings | `/profile`, `/profile/:uid` |
| UserProfileViewScreen | `features/profiles/screens/user_profile_view_screen.dart` | profiles | @${profileAsync.value?.username ??  | `/user-profile` |
| ReelCameraScreen | `features/reels/screens/reel_camera_screen.dart` | reels | - | `/reels/camera` |
| ReelPublishScreen | `features/reels/screens/reel_publish_screen.dart` | reels | New Reel | - |
| ReelViewerScreen | `features/reels/screens/reel_viewer_screen.dart` | reels | Reel | `/reels/:reelId` |
| ReelsFeedScreen | `features/reels/screens/reels_feed_screen.dart` | reels | Copy Reel Link | `/reels` |

| ReelsScreen | `features/reels/screens/reels_screen.dart` | reels | - | `/reels/legacy` |
| RecentSearchesScreen | `features/search/screens/recent_searches_screen.dart` | search | Recent Searches | `/recent-searches` |
| SearchHashtagsDarkScreen | `features/search/screens/search_hashtags_dark_screen.dart` | search | - | `/search-hashtags` |
| SearchResultsMediaScreen | `features/search/screens/search_results_media_screen.dart` | search | - | `/search-media` |
| SearchResultsPostsScreen | `features/search/screens/search_results_posts_screen.dart` | search | - | `/search-posts` |
| SearchScreen | `features/search/screens/search_screen.dart` | search | - | `/search` |
| SessionDetailScreen | `features/sessions_management/screens/session_detail_screen.dart` | sessions_management | Metadata only. This flag does not change sign-in or 2FA enforcement. | `/settings/sessions/detail` |
| SessionsListScreen | `features/sessions_management/screens/sessions_list_screen.dart` | sessions_management | Rename device record | `/settings/devices`, `/settings/login-activity`, `/settings/sessions` |
| SessionsSettingsScreen | `features/sessions_management/screens/sessions_settings_screen.dart` | sessions_management | Clear expired records? | `/settings/sessions/settings` |

| SessionsStatisticsScreen | `features/sessions_management/screens/sessions_statistics_screen.dart` | sessions_management | - | `/settings/sessions/statistics` |
| AccountInformationScreen | `features/settings/screens/account_screens.dart` | settings | - | `/settings/account-information` |
| AccountManagementScreen | `features/settings/screens/account_screens.dart` | settings | - | `/settings/account-management` |
| ConnectedAppsScreen | `features/settings/screens/account_screens.dart` | settings | - | `/settings/connected-apps` |
| AccountSettingsScreen | `features/settings/screens/account_settings_screen.dart` | settings | Account Settings | `/settings/account` |
| AccessibilityScreen | `features/settings/screens/appearance_settings_screens.dart` | settings | - | `/settings/accessibility` |

| AppearanceThemeScreen | `features/settings/screens/appearance_settings_screens.dart` | settings | - | `/settings/appearance` |
| DataUsageScreen | `features/settings/screens/data_storage_screens.dart` | settings | - | `/settings/data-usage` |
| FeedPreferencesScreen | `features/settings/screens/feed_preferences_screen.dart` | settings | Feed Preferences | `/settings/feed-preferences` |
| AboutScreen | `features/settings/screens/help_support_screens.dart` | settings | - | `/settings/about` |
| HelpCenterScreen | `features/settings/screens/help_support_screens.dart` | settings | - | `/settings/help` |
| ReportProblemScreen | `features/settings/screens/help_support_screens.dart` | settings | - | `/settings/report-problem` |

| SupportChatScreen | `features/settings/screens/help_support_screens.dart` | settings | - | `/settings/support-chat` |
| SupportRequestsScreen | `features/settings/screens/help_support_screens.dart` | settings | - | `/settings/support-requests` |
| LanguageRegionScreen | `features/settings/screens/language_settings_screens.dart` | settings | - | `/settings/language` |
| TranslationPreferencesScreen | `features/settings/screens/language_settings_screens.dart` | settings | - | `/settings/translation` |
| BlockedWordsScreen | `features/settings/screens/privacy_settings_screens.dart` | settings | - | `/settings/blocked-words` |
| ContentPreferencesScreen | `features/settings/screens/privacy_settings_screens.dart` | settings | - | `/settings/content-preferences` |

| PrivacySettingsScreen | `features/settings/screens/privacy_settings_screens.dart` | settings | - | `/settings/privacy` |
| SecuritySettingsScreen | `features/settings/screens/security_settings_screens.dart` | settings | Change password | `/settings/security` |
| SettingsScreen | `features/settings/screens/settings_screen.dart` | settings | Settings | `/profile/settings`, `/settings` |
| CreateStoryScreen | `features/stories/screens/create_story_screen.dart` | stories | Photo | `/stories/create` |
| NewStoryScreen | `features/stories/screens/new_story_screen.dart` | stories | - | `/stories/new` |
| QuestionStickerScreen | `features/stories/screens/question_sticker_screen.dart` | stories | - | `/stories/question-sticker` |
| StoriesDiscoveryScreen | `features/stories/screens/stories_discovery_screen.dart` | stories | - | `/stories/discovery` |
| StoriesFeedScreen | `features/stories/screens/stories_feed_screen.dart` | stories | - | `/stories-feed` |

| StoriesScreen | `features/stories/screens/stories_screen.dart` | stories | Reply to story | `/stories`, `/stories/view` |
| _StoryPage | `features/stories/screens/stories_screen.dart` | stories | Reply to story | - |
| StoryArchiveScreen | `features/stories/screens/story_archive_screen.dart` | stories | Story Archive | `/stories/archive` |
| StoryAudienceScreen | `features/stories/screens/story_audience_screen.dart` | stories | Story Audience | `/stories/audience` |
| StoryInsightsScreen | `features/stories/screens/story_insights_screen.dart` | stories | Story Insights | `/stories/insights` |
| StickerPickerScreen | `features/stories/screens/story_sticker_picker_screen.dart` | stories | - | `/story/stickers` |
| StoryTextEditorScreen | `features/stories/screens/story_text_editor_screen.dart` | stories | - | `/story/text-editor` |

| StoryViewersScreen | `features/stories/screens/story_viewers_screen.dart` | stories | Story Viewers | `/stories/viewers` |
| NewHighlightScreen | `features/story_highlights/screens/new_highlight_screen.dart` | story_highlights | Choose a cover story | `/highlights/:highlightId/edit`, `/highlights/new` |
| StoryHighlightCategoryScreen | `features/story_highlights/screens/story_highlight_viewer_screen.dart` | story_highlights | - | `/story-highlights/:userId/category/:category` |
| StoryHighlightViewerScreen | `features/story_highlights/screens/story_highlight_viewer_screen.dart` | story_highlights | - | `/story-highlights/:userId/highlight/:highlightId` |
| StoryHighlightsMainScreen | `features/story_highlights/screens/story_highlights_main_screen.dart` | story_highlights | Story Highlights | `/highlights` |

| StoryHighlightsEditScreen | `features/story_highlights/screens/story_highlights_screen.dart` | story_highlights | Edit Highlight | `/story-highlights/edit` |
| StoryHighlightsScreen | `features/story_highlights/screens/story_highlights_screen.dart` | story_highlights | Edit Highlight | `/story-highlights/:userId` |
| TopicDetailScreen | `features/trending/screens/topic_detail_screen.dart` | trending | Postgram | `/topic/:name` |
| TrendingHashtagsScreen | `features/trending/screens/trending_hashtags_screen.dart` | trending | Trending Hashtags | `/trending-hashtags` |
| TrendingTopicsScreen | `features/trending/screens/trending_topics_screen.dart` | trending | Trending Topics | `/trending` |
| TwoFactorBackupCodesScreen | `features/two_factor_auth/screens/two_factor_backup_codes_screen.dart` | two_factor_auth | I have saved my backup codes in a safe place | - |
| TwoFactorManageScreen | `features/two_factor_auth/screens/two_factor_manage_screen.dart` | two_factor_auth | Authenticator App Setup | `/settings/two-factor/manage` |

| TwoFactorSetupScreen | `features/two_factor_auth/screens/two_factor_setup_screen.dart` | two_factor_auth | - | `/settings/two-factor/setup` |
| TwoFactorVerifyScreen | `features/two_factor_auth/screens/two_factor_verify_screen.dart` | two_factor_auth | - | - |
| NewCallScreen | `features/video_calling/screens/new_call_screen.dart` | video_calling | Phone linked · @${user.username} | `/calls/new` |
| OneToOneCallScreen | `features/video_calling/screens/one_to_one_call_screen.dart` | video_calling | @${data[ | - |
| VoiceNotePlayerScreen | `features/voice_notes/screens/voice_note_player_screen.dart` | voice_notes | Voice Message | `/voice-notes/player` |

| VoiceRecorderScreen | `features/voice_notes/screens/voice_recorder_screen.dart` | voice_notes | Voice Message | `/voice-notes/record/:conversationId` |
| CloseFriendsScreen | `screens/close_friends_screen.dart` | screens | Close Friends | `/close-friends` |
| CompleteProfileScreen | `screens/complete_profile_screen.dart` | screens | Complete Your Profile | `/complete-profile` |
| HashtagSuggestionsScreen | `screens/hashtag_suggestions_screen.dart` | screens | Hashtag Suggestions | `/hashtags` |
| MentionPeopleScreen | `screens/mention_people_screen.dart` | screens | Create Post | - |
| VideoCreationScreen | `screens/video_creation_screen.dart` | screens | Create Reel | `/video-creation` |
