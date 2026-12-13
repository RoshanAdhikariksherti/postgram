# POSTGRAM Screen Effects Audit

**Total Screens: 196**

## Category: Authentication (8 screens)
| Screen | Required Effects |
|--------|-----------------|
| login_screen.dart | AuroraBackground, GlassCard, PressScale, SkeletonShimmer |
| register_screen.dart | AuroraBackground, GlassCard, PressScale, SkeletonShimmer |
| choose_username_screen.dart | GlassCard, PressScale, SkeletonShimmer, AuroraBackground |
| verify_email_screen.dart | GlassCard, PressScale, SkeletonShimmer |
| phone_auth_screen.dart | GlassCard, PressScale, SkeletonShimmer |
| forgot_password_screen.dart | GlassCard, PressScale, SkeletonShimmer |
| reset_password_screen.dart | GlassCard, PressScale, SkeletonShimmer |
| setup_complete_screen.dart | AuroraBackground, GlassCard, PressScale, ReactionBurst |
| session_expired_screen.dart | GlassCard, PressScale |

## Category: Onboarding (6 screens)
| Screen | Required Effects |
|--------|-----------------|
| splash_screen.dart | AuroraBackground, AnimatedLogo, StaggeredReveal |
| welcome_screen.dart | AuroraBackground, GlassCard, HeroAnimation, ParallaxHeader |
| onboarding_screen_1.dart | LiquidSwipe, StaggeredReveal, ParallaxHeader |
| onboarding_screen_2.dart | LiquidSwipe, StaggeredReveal, ParallaxHeader |
| onboarding_screen_3.dart | LiquidSwipe, StaggeredReveal, ParallaxHeader |
| select_interests_screen.dart | GlassCard, ElasticButton, StaggeredReveal, ReactionBurst |
| permissions_screen.dart | GlassCard, PressScale, SkeletonShimmer |
| crosscheck_showcase_screen.dart | AuroraBackground, StaggeredReveal |

## Category: Feed (4 screens)
| Screen | Required Effects |
|--------|-----------------|
| latest_feed_screen.dart | SkeletonShimmer, ReactionBurst, HeartBurst, FloatingHeart, StaggeredReveal, PullToRefresh |
| screens.dart (filter_feed_screen.dart) | SkeletonShimmer, ReactionBurst, StaggeredReveal, ShimmerContainer |

## Category: Posts (18 screens)
| Screen | Required Effects |
|--------|-----------------|
| create_post_screen.dart | GlassCard, PressScale, MorphingFAB, ElasticButton, StaggeredReveal |
| create_post_rich_screen.dart | GlassCard, PressScale, MorphingFAB, ExpandableText, StaggeredReveal |
| create_post_sheet.dart | GlassSurface, MorphingFAB, ElasticButton, HeroMedia |
| publishing_post_screen.dart | SkeletonShimmer, AnimatedProgressIndicator, SuccessIndicator |
| post_detail_screen.dart | HeroMedia, ParallaxHeader, ReactionBurst, FloatingHeart, ExpandableText |
| post_detail_view_screen.dart | HeroMedia, ParallaxHeader, ReactionBurst, FloatingHeart |
| post_insights_screen.dart | GlassCard, AnimatedChart, StaggeredReveal |
| post_menu_sheet_screen.dart | GlassSurface, ElasticButton, StaggeredReveal |
| schedule_post_screen.dart | GlassCard, PressScale, DatePickerTransition |
| scheduled_posts_screen.dart | SkeletonShimmer, SwipeActionContainer |
| select_video_screen.dart | GlassCard, HeroMedia, PressScale |
| multiple_images_picker_screen.dart | GlassCard, HeroMedia, DragDrop, StaggeredReveal |
| gif_picker_screen.dart | GlassCard, HeroMedia, StaggeredReveal, PressScale |
| tag_people_screen.dart | GlassCard, SearchTransition, StaggeredReveal |
| add_location_screen.dart | GlassCard, MapTransition, PressScale |
| audience_selection_screen.dart | GlassCard, ElasticButton, StaggeredReveal |
| quote_post_screen.dart | GlassCard, HeroMedia, PressScale |
| reposts_screen.dart | SkeletonShimmer, StaggeredReveal |
| publish_success_screen.dart | ReactionBurst, SuccessIndicator, GlassCard |

## Category: Reels (5 screens)
| Screen | Required Effects |
|--------|-----------------|
| reels_screen.dart | HeroMedia, SwipeNavigation, AutoHideControls |
| reels_feed_screen.dart | HeroMedia, SwipeNavigation, AutoHideControls, ReactionBurst, FloatingHeart |
| reel_viewer_screen.dart | HeroMedia, SwipeNavigation, AutoHideControls, ReactionBurst, FloatingHeart, CommentSheetTransition |
| reel_camera_screen.dart | GlassSurface, MorphingFAB, ElasticButton, CameraTransition |
| reel_publish_screen.dart | GlassCard, MorphingFAB, ElasticButton, UploadProgress |
| reel_sound_screen.dart | GlassCard, AudioSpectrum, StaggeredReveal, PressScale |

## Category: Stories (12 screens)
| Screen | Required Effects |
|--------|-----------------|
| stories_screen.dart | AnimatedStoryRing, HeroMedia, SwipeNavigation |
| stories_feed_screen.dart | AnimatedStoryRing, HeroMedia, StaggeredReveal |
| create_story_screen.dart | GlassSurface, MorphingFAB, ElasticButton, CameraTransition |
| new_story_screen.dart | GlassSurface, MorphingFAB, ElasticButton, CameraTransition |
| story_sticker_picker_screen.dart | GlassCard, ElasticButton, StaggeredReveal, DragDrop |
| question_sticker_screen.dart | GlassCard, ElasticButton, StaggeredReveal |
| story_text_editor_screen.dart | GlassCard, ElasticButton, ExpandableText |
| stories_discovery_screen.dart | AnimatedStoryRing, HeroMedia, ParallaxHeader, StaggeredReveal |
| story_archive_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeActionContainer |
| story_insights_screen.dart | GlassCard, AnimatedChart, StaggeredReveal |
| story_viewers_screen.dart | AnimatedStoryRing, StaggeredReveal, LivePulseIndicator |
| story_audience_screen.dart | GlassCard, ElasticButton, StaggeredReveal |

## Category: Story Highlights (5 screens)
| Screen | Required Effects |
|--------|-----------------|
| story_highlights_screen.dart | AnimatedStoryRing, HeroMedia, StaggeredReveal |
| story_highlights_main_screen.dart | AnimatedStoryRing, HeroMedia, ParallaxHeader |
| story_highlight_viewer_screen.dart | HeroMedia, SwipeNavigation, AutoHideControls |
| new_highlight_screen.dart | GlassCard, ElasticButton, StaggeredReveal, HeroMedia |
| screens.dart | - |

## Category: Profiles (9 screens)
| Screen | Required Effects |
|--------|-----------------|
| profile_screen.dart | HeroMedia, ParallaxHeader, SharedElementTransition, GlassNavigationBar |
| edit_profile_screen.dart | GlassCard, PressScale, HeroMedia, StaggeredReveal |
| edit_profile_photo_screen.dart | GlassCard, HeroMedia, CropTransition, PressScale |
| edit_cover_screen.dart | GlassCard, HeroMedia, ParallaxHeader, PressScale |
| profile_media_screen.dart | HeroMedia, StaggeredReveal, HeroAnimation |
| profile_replies_screen.dart | SkeletonShimmer, StaggeredReveal |
| pinned_posts_screen.dart | HeroMedia, StaggeredReveal |
| user_profile_view_screen.dart | HeroMedia, ParallaxHeader, SharedElementTransition |
| username_profile_route.dart | - |
| blocked_accounts_screen.dart | SkeletonShimmer, SwipeActionContainer |
| blocked_profile_screen.dart | GlassCard, PressScale |

## Category: Messaging (7 screens)
| Screen | Required Effects |
|--------|-----------------|
| chat_list_screen.dart | SkeletonShimmer, SwipeActionContainer, AnimatedPresenceIndicator |
| chat_detail_screen.dart | TypingIndicator, VoiceWaveform, MessageTransition, ReadReceiptAnimation, ReplyTransition, MessageReaction, KeyboardAwareComposer |
| new_chat_screen.dart | GlassCard, SearchTransition, StaggeredReveal |
| voice_note_player_screen.dart | VoiceWaveform, AudioSpectrum, PressScale |
| voice_recorder_screen.dart | VoiceWaveform, RecordingAnimation, ElasticButton |
| screens.dart (voice_notes) | - |
| audio_library_screen.dart | GlassCard, AudioSpectrum, StaggeredReveal |

## Category: Calls (9 screens)
| Screen | Required Effects |
|--------|-----------------|
| calls_hub_screen.dart | SkeletonShimmer, LivePulseIndicator, StaggeredReveal |
| call_history_screen.dart | SkeletonShimmer, SwipeActionContainer |
| call_permissions_screen.dart | GlassCard, PressScale, SkeletonShimmer |
| call_settings_screen.dart | GlassCard, ElasticButton, ToggleAnimation |
| call_participants_screen.dart | SkeletonShimmer, StaggeredReveal, LivePulseIndicator |
| call_settings_screen.dart | GlassCard, ElasticButton, ToggleAnimation |
| group_call_screen.dart | LivePulseIndicator, ParticipantTransition, AutoHideControls, ConnectionIndicator |
| active_call_screen.dart | LivePulseIndicator, AudioSpectrum, AutoHideControls, ConnectionIndicator, PiPTransition |
| blocked_callers_screen.dart | SkeletonShimmer, SwipeActionContainer |

## Category: Video Calling (2 screens)
| Screen | Required Effects |
|--------|-----------------|
| one_to_one_call_screen.dart | LivePulseIndicator, AudioSpectrum, AutoHideControls, ConnectionIndicator, PiPTransition |
| new_call_screen.dart | GlassCard, ElasticButton, StaggeredReveal, LivePulseIndicator |

## Category: Live Streaming (5 screens)
| Screen | Required Effects |
|--------|-----------------|
| live_streams_screen.dart | LivePulseIndicator, AnimatedStoryRing, StaggeredReveal, ViewerCountTransition |
| live_stream_viewer_screen.dart | LivePulseIndicator, AnimatedComments, ViewerCountTransition, ReactionBurst, FloatingHeart, GiftAnimation |
| live_extra_screens.dart (GoLiveScreen) | GlassSurface, MorphingFAB, LivePulseIndicator, CameraTransition, BeautyFilters |
| live_invite_guests_screen.dart | GlassCard, StaggeredReveal, ElasticButton |
| live_summary_screen.dart | GlassCard, AnimatedChart, ReactionBurst, StaggeredReveal |

## Category: Notifications (2 screens)
| Screen | Required Effects |
|--------|-----------------|
| notifications_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeToDismiss, ContextualActions, ReadUnreadTransition |
| notification_variants_screens.dart | GlassCard, StaggeredReveal |

## Category: Search (6 screens)
| Screen | Required Effects |
|--------|-----------------|
| search_screen.dart | GlassCard, SearchTransition, SkeletonShimmer, StaggeredReveal |
| search_results_posts_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia |
| search_results_media_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia |
| search_hashtags_dark_screen.dart | GlassCard, StaggeredReveal, HeroMedia |
| recent_searches_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeActionContainer |
| screens.dart | - |

## Category: Discovery (4 screens)
| Screen | Required Effects |
|--------|-----------------|
| find_people_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeCardStack, ProfilePreview |
| contact_matches_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeCardStack |
| suggested_for_you_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeCardStack, InteractiveSuggestions |
| popular_accounts_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia |

## Category: Followers (5 screens)
| Screen | Required Effects |
|--------|-----------------|
| followers_screen.dart | SkeletonShimmer, StaggeredReveal, FollowTransition, ProfilePreview |
| following_screen.dart | SkeletonShimmer, StaggeredReveal, FollowTransition, ProfilePreview |
| follow_requests_screen.dart | SkeletonShimmer, StaggeredReveal, FollowTransition |
| mutual_followers_screen.dart | SkeletonShimmer, StaggeredReveal, ProfilePreview |
| screens.dart | - |

## Category: Hashtags (2 screens)
| Screen | Required Effects |
|--------|-----------------|
| hashtag_detail_screen.dart | HeroMedia, ParallaxHeader, StaggeredReveal, SkeletonShimmer |
| screens.dart | - |

## Category: Trending (4 screens)
| Screen | Required Effects |
|--------|-----------------|
| trending_topics_screen.dart | SkeletonShimmer, StaggeredReveal, AnimatedStoryRing |
| trending_hashtags_screen.dart | SkeletonShimmer, StaggeredReveal |
| topic_detail_screen.dart | HeroMedia, ParallaxHeader, StaggeredReveal, SkeletonShimmer |
| screens.dart | - |

## Category: Communities (6 screens)
| Screen | Required Effects |
|--------|-----------------|
| communities_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia, SwipeCardStack |
| community_detail_screen.dart | HeroMedia, ParallaxHeader, StaggeredReveal, SharedElementTransition |
| create_community_screen.dart | GlassCard, PressScale, MorphingFAB, ElasticButton |
| community_rules_screen.dart | GlassCard, StaggeredReveal, ExpandableText |
| community_settings_screens.dart | GlassCard, ElasticButton, ToggleAnimation |
| community_extra_screens.dart | - |

## Category: Groups (6 screens)
| Screen | Required Effects |
|--------|-----------------|
| groups_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia, SwipeCardStack |
| group_detail_screen.dart | HeroMedia, ParallaxHeader, StaggeredReveal, SharedElementTransition |
| create_group_screen.dart | GlassCard, PressScale, MorphingFAB, ElasticButton |
| group_members_screens.dart | SkeletonShimmer, StaggeredReveal, FollowTransition |
| group_media_screens.dart | HeroMedia, StaggeredReveal, HeroAnimation |
| group_settings_screens.dart | GlassCard, ElasticButton, ToggleAnimation |

## Category: Channels (7 screens)
| Screen | Required Effects |
|--------|-----------------|
| channels_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia, SwipeCardStack |
| channel_home_screen.dart | HeroMedia, ParallaxHeader, StaggeredReveal, LivePulseIndicator |
| channel_search_screen.dart | GlassCard, SearchTransition, SkeletonShimmer, StaggeredReveal |
| create_channel_screen.dart | GlassCard, PressScale, MorphingFAB, ElasticButton |
| channel_settings_screens.dart | GlassCard, ElasticButton, ToggleAnimation |
| channel_moderation_screens.dart | GlassCard, SkeletonShimmer, SwipeActionContainer |
| channel_post_composer_screen.dart | GlassCard, MorphingFAB, ElasticButton, HeroMedia |
| channel_invite_screen.dart | GlassCard, StaggeredReveal, ElasticButton |
| channel_members_screens.dart | SkeletonShimmer, StaggeredReveal, FollowTransition |

## Category: Settings (19 screens)
| Screen | Required Effects |
|--------|-----------------|
| settings_screen.dart | GlassCard, ElasticButton, ToggleAnimation, Material3Transitions |
| account_settings_screen.dart | GlassCard, ElasticButton, PressScale |
| account_screens.dart | - |
| appearance_settings_screens.dart | GlassCard, ElasticButton, ThemeTransition, ToggleAnimation |
| privacy_settings_screens.dart | GlassCard, ElasticButton, ToggleAnimation, ExpandableText |
| security_settings_screens.dart | GlassCard, ElasticButton, PressScale, ToggleAnimation |
| feed_preferences_screen.dart | GlassCard, ElasticButton, ToggleAnimation |
| language_settings_screens.dart | GlassCard, ElasticButton, SearchTransition |
| help_support_screens.dart | GlassCard, ElasticButton, StaggeredReveal |
| legal_safety_screens.dart | GlassCard, ElasticButton, StaggeredReveal |
| data_storage_screens.dart | GlassCard, AnimatedChart, PressScale |
| dialogs.dart | GlassSurface, ElasticButton, PressScale |
| logout_confirmation_dialog.dart | GlassSurface, ElasticButton, ReactionBurst |

## Category: Authentication/2FA (4 screens)
| Screen | Required Effects |
|--------|-----------------|
| two_factor_setup_screen.dart | GlassCard, PressScale, SkeletonShimmer, ReactionBurst |
| two_factor_verify_screen.dart | GlassCard, PressScale, SkeletonShimmer |
| two_factor_manage_screen.dart | GlassCard, ElasticButton, PressScale |
| two_factor_backup_codes_screen.dart | GlassCard, PressScale, CopyFeedback |

## Category: Polls (4 screens)
| Screen | Required Effects |
|--------|-----------------|
| polls_screen.dart | SkeletonShimmer, StaggeredReveal, VoteAnimation |
| create_poll_screen.dart | GlassCard, MorphingFAB, ElasticButton, StaggeredReveal |
| poll_editor_screen.dart | GlassCard, MorphingFAB, ElasticButton, StaggeredReveal |
| screens.dart | - |

## Category: Voice Notes (3 screens)
| Screen | Required Effects |
|--------|-----------------|
| voice_note_player_screen.dart | VoiceWaveform, AudioSpectrum, PressScale, ExpandableMedia |
| voice_recorder_screen.dart | VoiceWaveform, RecordingAnimation, ElasticButton, PressScale |
| screens.dart | - |

## Category: Audio Library (2 screens)
| Screen | Required Effects |
|--------|-----------------|
| audio_library_screen.dart | GlassCard, AudioSpectrum, StaggeredReveal, HeroMedia |
| screens.dart | - |

## Category: Bookmarks (2 screens)
| Screen | Required Effects |
|--------|-----------------|
| bookmarks_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeActionContainer, BookmarkFeedback |
| saved_grid_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia, HeroAnimation |

## Category: Links (2 screens)
| Screen | Required Effects |
|--------|-----------------|
| add_link_screen.dart | GlassCard, PressScale, ElasticButton |
| links.dart | - |

## Category: Drafts (1 screen)
| Screen | Required Effects |
|--------|-----------------|
| drafts_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeActionContainer |

## Category: Comments (3 screens)
| Screen | Required Effects |
|--------|-----------------|
| comments_screen.dart | SkeletonShimmer, StaggeredReveal, TypingIndicator, MessageReaction |
| comments_dark_screen.dart | SkeletonShimmer, StaggeredReveal, TypingIndicator, MessageReaction |
| reply_post_screen.dart | GlassCard, MorphingFAB, ElasticButton, TypingIndicator |

## Category: Media (3 screens)
| Screen | Required Effects |
|--------|-----------------|
| media_viewer_screen.dart | HeroMedia, PinchZoom, SwipeNavigation, AutoHideControls |
| avatar_lightbox_screen.dart | HeroMedia, PinchZoom, SharedElementTransition |
| media_admin_screens.dart | GlassCard, SkeletonShimmer, StaggeredReveal |

## Category: Profile (1 screen)
| Screen | Required Effects |
|--------|-----------------|
| add_link_screen.dart | GlassCard, PressScale, ElasticButton |

## Category: Creator (1 screen)
| Screen | Required Effects |
|--------|-----------------|
| creator_screens.dart | GlassCard, AnimatedChart, StaggeredReveal |

## Category: Market (1 screen)
| Screen | Required Effects |
|--------|-----------------|
| market_screen.dart | SkeletonShimmer, StaggeredReveal, HeroMedia, SwipeCardStack |

## Category: Sessions Management (4 screens)
| Screen | Required Effects |
|--------|-----------------|
| sessions_list_screen.dart | SkeletonShimmer, StaggeredReveal, SwipeActionContainer |
| session_detail_screen.dart | GlassCard, AnimatedChart, PressScale |
| sessions_settings_screen.dart | GlassCard, ElasticButton, ToggleAnimation |
| sessions_statistics_screen.dart | GlassCard, AnimatedChart, StaggeredReveal |

## Category: System (1 screen)
| Screen | Required Effects |
|--------|-----------------|
| system_screens.dart | GlassCard, PressScale |

---

## Effect Coverage Summary

### Core Visual Effects (100% screens)
- GlassSurface / GlassCard
- DepthCard / Depth Effects
- GradientSurface
- PressScale

### Motion Effects (Per Category)
| Effect | Screens Needing |
|--------|-----------------|
| ReactionBurst / HeartBurst | Feed, Posts, Reels, Stories, Live, Comments |
| FloatingHeart | Feed, Posts, Reels, Live, Stories |
| TypingIndicator / VoiceWaveform | Messaging, Calls, Voice Notes, Comments |
| LivePulseIndicator | Live, Calls, Video Calling |
| AnimatedStoryRing | Stories, Story Highlights, Live |
| SkeletonShimmer | All data-loading screens (~120 screens) |
| StaggeredReveal | All list/grid screens (~150 screens) |
| HeroMedia / SharedElementTransition | Profile, Media, Posts, Reels, Stories |
| ParallaxHeader | Profile, Post Detail, Stories, Channels |
| SwipeNavigation / SwipeCardStack | Reels, Stories, Discovery, Communities |
| AutoHideControls | Reels, Stories, Live, Calls, Media Viewer |

### Specialized Effects
| Effect | Screens |
|--------|---------|
| AuroraBackground | Auth, Onboarding, Premium |
| MorphingFAB | Create Post, Create Reel, Create Story, Create Channel/Group/Community |
| ElasticButton | All interactive buttons |
| KeyboardAwareComposer | Messaging, Comments |
| VoiceWaveform / AudioSpectrum | Voice Notes, Calls, Audio Library |
| BeautyFilters | Live (GoLive), Create Story |
| GiftAnimation | Live Streaming |
| PinchZoom | Media Viewer, Avatar Lightbox |
| PiPTransition | Calls, Video Calling, Active Call |
| UploadProgress | Publishing Post, Reel Publish |
| AnimatedChart | Insights, Creator, Sessions Statistics |

---

## Implementation Priority

### Phase 1: Core Components (Week 1)
1. Complete effect component library
2. Update design tokens for all effects
3. Add missing animation tokens

### Phase 2: High-Impact Screens (Week 2)
1. Feed & Posts (highest user time)
2. Reels & Stories (high engagement)
3. Messaging & Calls (real-time features)

### Phase 3: Remaining Screens (Week 3)
1. Profiles & Discovery
3. Settings & Auth
4. Live Streaming

### Phase 4: Polish & Testing (Week 4)
1. Cross-screen consistency
2. Performance optimization
3. Reduced motion support
4. Accessibility audit
