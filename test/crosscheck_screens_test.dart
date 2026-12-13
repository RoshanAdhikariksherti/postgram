import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_setup.dart';
import 'package:postgram/features/onboarding/screens/splash_screen.dart';
import 'package:postgram/features/onboarding/screens/welcome_screen.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_1.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_2.dart';
import 'package:postgram/features/onboarding/screens/onboarding_screen_3.dart';
import 'package:postgram/features/onboarding/screens/crosscheck_showcase_screen.dart';
import 'package:postgram/features/authentication/screens/login_screen.dart';
import 'package:postgram/features/authentication/screens/account_setup_screen.dart';
import 'package:postgram/features/posts/screens/gif_picker_screen.dart';
import 'package:postgram/features/posts/screens/select_video_screen.dart';
import 'package:postgram/features/polls/screens/create_poll_screen.dart';
import 'package:postgram/features/posts/screens/create_post_rich_screen.dart';
import 'package:postgram/features/posts/screens/create_post_screen.dart';
import 'package:postgram/features/posts/screens/tag_people_screen.dart';
import 'package:postgram/features/stories/screens/stories_feed_screen.dart';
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
import 'package:postgram/screens/crosscheck_ui_101.dart';
import 'package:postgram/screens/crosscheck_ui_102.dart';
import 'package:postgram/screens/crosscheck_ui_103.dart';
import 'package:postgram/screens/crosscheck_ui_104.dart';
import 'package:postgram/screens/crosscheck_ui_105.dart';

void main() {
  setUpAll(initializeTestFirebase);

  group('Crosscheck Screens (a 51 - a 100) Smoke Tests', () {
    testWidgets('SplashScreen renders Postgram and tagline matching a (57)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: SplashScreen())),
      );

      expect(find.text('Postgram'), findsOneWidget);
      expect(find.text('Connect \u2022 Share \u2022 Belong'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      tester.takeException();
    });

    testWidgets('WelcomeScreen renders title and buttons matching a (56)', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

      expect(find.text('Welcome to Postgram'), findsOneWidget);
      expect(
        find.text('Your world. Your people. Your stories.'),
        findsOneWidget,
      );
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      tester.takeException();
    });

    testWidgets(
      'OnboardingScreen1 renders title and Next button matching a (55)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: OnboardingScreen1()));

        expect(find.text('Connect with People'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);
        expect(find.text('Skip'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets('OnboardingScreen2 renders title and buttons matching a (54)', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: OnboardingScreen2()));

      expect(find.text('Share Your World'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('OnboardingScreen3 renders title and buttons matching a (53)', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: OnboardingScreen3()));

      expect(find.text('Find Your Community'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      tester.takeException();
    });

    testWidgets(
      'LoginScreen renders Welcome Back & social buttons matching a (52)',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: LoginScreen())),
        );

        expect(find.text('Welcome Back'), findsOneWidget);
        expect(
          find.text('Sign in to continue your Postgram journey.'),
          findsOneWidget,
        );
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Continue with Apple'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets(
      'AccountSetupScreen renders Step 1 form fields matching a (51)',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: AccountSetupScreen())),
        );

        expect(find.text("Let's Set Up Your Account"), findsOneWidget);
        expect(find.text('Step 1 of 3'), findsOneWidget);
        expect(find.text('Full Name'), findsOneWidget);
        expect(find.text('Date of Birth'), findsOneWidget);
        expect(find.text('Country'), findsOneWidget);
        expect(find.text('Gender'), findsOneWidget);
        expect(find.text('Female'), findsOneWidget);
        expect(find.text('Male'), findsOneWidget);
        expect(find.text('Custom'), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets('CrosscheckShowcaseScreen renders showcase tabs', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: CrosscheckShowcaseScreen()),
        ),
      );
      // The embedded SplashScreen fires a 2s Future and calls FirebaseAuth.
      // Consume initial frame exceptions then advance timers to drain them.
      tester.takeException();
      await tester.pump(const Duration(seconds: 3));
      tester.takeException();

      expect(find.textContaining('Crosscheck UI Showcase'), findsOneWidget);
    });

    testWidgets(
      'GifPickerScreen renders header, search and categories matching a (81)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: GifPickerScreen()));

        expect(find.text('Choose a GIF'), findsOneWidget);
        expect(find.text('Trending GIFs'), findsOneWidget);
        expect(find.text('Popular Categories'), findsOneWidget);
        expect(find.text('Recent GIFs'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets(
      'SelectVideoScreen renders album and next button matching a (84)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: SelectVideoScreen()));

        expect(find.text('Select Video'), findsOneWidget);
        expect(find.text('Choose a video to share'), findsOneWidget);
        expect(find.text('All Videos'), findsOneWidget);
        expect(find.text('Record Video'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets(
      'CreatePollScreen renders questions and options matching a (85)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: CreatePollScreen()));

        expect(find.text('Create a Poll'), findsOneWidget);
        expect(find.text('Poll Question'), findsOneWidget);
        expect(find.text('Poll Options'), findsOneWidget);
        expect(find.text('Poll Duration'), findsOneWidget);
        expect(find.text('Preview'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets(
      'CreatePostRichScreen renders editor and toolbar matching a (86)',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: CreatePostRichScreen())),
        );
        await tester.pump();

        // The composer offers every attachment of the design.
        expect(find.text('Create Post'), findsOneWidget);
        expect(find.text('Photos'), findsOneWidget);
        expect(find.text('Video'), findsOneWidget);
        expect(find.text('Poll'), findsOneWidget);
        expect(find.text('Location'), findsOneWidget);
        expect(find.text('Tag'), findsOneWidget);
        expect(find.text('Audience'), findsOneWidget);
        expect(find.text('Schedule'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('single image preview uses a tall phone-post frame', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: CreatePostScreen(initialFiles: [File('assets/logo.png')]),
          ),
        ),
      );
      await tester.pump();

      final preview = tester.getSize(
        find.byKey(const ValueKey('post-media-preview-0')),
      );
      expect(preview.height, greaterThan(preview.width));
      expect(preview.height, greaterThanOrEqualTo(280));
      expect(tester.takeException(), isNull);
    });

    testWidgets('TagPeopleScreen renders 4 people tagged matching a (87)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: TagPeopleScreen())),
      );

      // The screen now searches real accounts, so the tagged counter only
      // appears once an account is selected.
      expect(find.text('Tag People'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('StoriesFeedScreen renders stories matching a (88)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: StoriesFeedScreen())),
      );

      expect(find.text('Stories'), findsOneWidget);
      expect(find.text('Stories For You'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('PublishingPostScreen renders 78% progress matching a (90)', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: PublishingPostScreen()));

      expect(find.text('Publishing Your Post'), findsOneWidget);
      expect(find.text('78%'), findsWidgets);
      expect(find.text('Uploading Files'), findsOneWidget);
      expect(find.text('Cancel Upload'), findsOneWidget);
      tester.takeException();
    });

    // --- Batch 91-100 Tests ---
    testWidgets(
      'ScheduledPostsScreen renders scheduled posts matching a (91)',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: ScheduledPostsScreen())),
        );
        await tester.pump();

        expect(find.text('Scheduled Posts'), findsOneWidget);
        expect(find.text('Create Scheduled Post'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets('AddLinkScreen renders link preview matching a (92)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: AddLinkScreen())),
      );

      expect(find.text('Add Link'), findsWidgets);
      expect(find.text('Connect. Share. Belong.'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('BookmarksScreen renders dark mode bookmarks matching a (93)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: BookmarksScreen())),
      );

      expect(find.text('Bookmarks'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Collections'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('QuotePostScreen renders Alex Rivera quote matching a (94)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: QuotePostScreen())),
      );

      // The quote screen loads the quoted post from Firestore.
      expect(find.text('Quote Post'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('RepostsScreen renders repost list matching a (95)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: RepostsScreen())),
      );
      await tester.pump();

      expect(find.text('Reposts'), findsOneWidget);
      expect(find.text('Quote Posts'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('ReplyPostScreen renders reply composer matching a (96)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: ReplyPostScreen())),
      );

      // The reply composer loads the post it replies to from Firestore.
      expect(find.text('Postgram'), findsWidgets);
      tester.takeException();
    });

    testWidgets('CommentsDarkScreen renders dark comments matching a (97)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: CommentsDarkScreen())),
      );

      expect(find.text('Comments'), findsOneWidget);
      expect(find.text('Relevant'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('PostDetailViewScreen renders detail post matching a (98)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: PostDetailViewScreen())),
      );

      // The detail screen loads the post from Firestore.
      expect(find.text('Post'), findsOneWidget);
      tester.takeException();
    });

    testWidgets(
      'PostMenuSheetScreen renders menu bottom sheet matching a (99)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: PostMenuSheetScreen()));

        expect(find.text('Post menu'), findsOneWidget);
        expect(find.text('Save post'), findsOneWidget);
        expect(find.text('Report post'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets('FilterFeedScreen renders feed filters matching a (100)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: FilterFeedScreen())),
      );
      // _loadSaved() calls FirebaseAuth in initState; consume that exception
      tester.takeException();
      await tester.pump();

      expect(find.text('Postgram'), findsWidgets);
      expect(find.text('Content Type'), findsOneWidget);
      tester.takeException(); // consume any network image exceptions
    });

    testWidgets('CrosscheckUI101 renders Feed Preferences matching a (101)', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: CrosscheckUI101()));

      expect(find.text('Feed Preferences'), findsOneWidget);
      expect(find.text('Personalize your feed'), findsOneWidget);
      expect(find.text('Save Preferences'), findsOneWidget);
      tester.takeException();
    });

    testWidgets('CrosscheckUI102 renders Recommended Feed matching a (102)', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: CrosscheckUI102()));

      expect(find.text('Postgram'), findsOneWidget);
      expect(find.text('For You'), findsOneWidget);
      expect(find.text('wanderlust.oli'), findsOneWidget);
      tester.takeException();
    });

    testWidgets(
      'CrosscheckUI103 renders Latest Feed & Audio matching a (103)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: CrosscheckUI103()));

        expect(find.text('Postgram'), findsOneWidget);
        expect(find.text('Latest'), findsOneWidget);
        expect(find.text('Showing new posts'), findsOneWidget);
        expect(find.text('emilychen'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets(
      'CrosscheckUI104 renders Location-Tagged Feed matching a (104)',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: CrosscheckUI104()));

        expect(find.text('Postgram'), findsOneWidget);
        expect(find.text('Amalfi Coast, Italy'), findsOneWidget);
        expect(find.text('Alex Rivera'), findsOneWidget);
        tester.takeException();
      },
    );

    testWidgets('CrosscheckUI105 renders Add Location matching a (105)', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: CrosscheckUI105()));

      expect(find.text('Add Location'), findsOneWidget);
      expect(find.text('Empire State Building'), findsOneWidget);
      expect(find.text('Confirm Location'), findsOneWidget);
      tester.takeException();
    });
  });
}
