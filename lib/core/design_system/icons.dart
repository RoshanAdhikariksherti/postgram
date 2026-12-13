import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';

/// ============================================================================
/// POSTGRAM ICON SYSTEM
/// ============================================================================
///
/// Consistent icon usage across the app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Icons
///
/// Design Principles:
/// - Use consistent icon family (Material Icons or custom)
/// - Maintain consistent size across similar elements
/// - Use brand colors for active states
/// - Subtle colors for inactive states
///
/// ============================================================================

/// Icon system for Postgram
abstract final class PostgramIcons {
  // ==========================================================================
  // ICON SIZES
  // ==========================================================================

  /// Extra small icons (16px) - For dense lists
  static const double xs = 16.0;

  /// Small icons (20px) - For buttons and cards
  static const double sm = 20.0;

  /// Standard icons (24px) - Most common
  static const double md = 24.0;

  /// Large icons (28px) - For prominent actions
  static const double lg = 28.0;

  /// Extra large icons (32px) - For main actions
  static const double xl = 32.0;

  /// Huge icons (40px) - For special emphasis
  static const double xxl = 40.0;

  // ==========================================================================
  // ICON COLORS
  // ==========================================================================

  /// Get icon color based on theme and state
  static Color getIconColor(BuildContext context,
      {IconState state = IconState.standard, bool isActive = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    switch (state) {
      case IconState.primary:
        return PostgramColors.primaryViolet;
      case IconState.secondary:
        return PostgramColors.secondaryViolet;
      case IconState.accent:
        return PostgramColors.accentPurple;
      case IconState.success:
        return PostgramColors.success;
      case IconState.warning:
        return PostgramColors.warning;
      case IconState.error:
        return PostgramColors.error;
      case IconState.info:
        return PostgramColors.info;
      case IconState.standard:
      default:
        if (isActive) {
          return PostgramColors.primaryViolet;
        }
        return isDark
            ? PostgramColors.textSecondaryDark
            : PostgramColors.textMutedLight;
    }
  }

  // ==========================================================================
  // ICON OPACITY
  // ==========================================================================

  /// Active icon opacity
  static const double opacityActive = 1.0;

  /// Inactive icon opacity
  static const double opacityInactive = 0.6;

  /// Disabled icon opacity
  static const double opacityDisabled = 0.4;

  // ==========================================================================
  // BOTTOM NAVIGATION ICONS
  // ==========================================================================

  /// Home icon
  static const IconData home = Icons.home_rounded;
  static const IconData homeOutline = Icons.home_outlined;

  /// Explore/Discover icon
  static const IconData explore = Icons.search_rounded;
  static const IconData exploreOutline = Icons.search_outlined;

  /// Create icon - MUST be emphasized with brand color
  static const IconData create = Icons.add_circle_rounded;
  static const IconData createOutline = Icons.add_circle_outline_rounded;

  /// Messages icon
  static const IconData messages = Icons.chat_bubble_rounded;
  static const IconData messagesOutline = Icons.chat_bubble_outline_rounded;

  /// Profile icon
  static const IconData profile = Icons.person_rounded;
  static const IconData profileOutline = Icons.person_outline_rounded;

  // ==========================================================================
  // APP BAR ICONS
  // ==========================================================================

  /// Back icon
  static const IconData back = Icons.arrow_back_rounded;

  /// Close icon
  static const IconData close = Icons.close_rounded;

  /// Menu icon
  static const IconData menu = Icons.menu_rounded;

  /// More options icon
  static const IconData more = Icons.more_vert_rounded;

  /// More horizontally icon
  static const IconData moreHorizontal = Icons.more_horiz_rounded;

  // ==========================================================================
  // ACTION ICONS
  // ==========================================================================

  /// Like/Heart icon
  static const IconData like = Icons.favorite_rounded;
  static const IconData likeOutline = Icons.favorite_border_rounded;

  /// Comment icon
  static const IconData comment = Icons.comment_rounded;
  static const IconData commentOutline = Icons.comment_outlined;

  /// Share icon
  static const IconData share = Icons.share_rounded;

  /// Save/Bookmark icon
  static const IconData save = Icons.bookmark_rounded;
  static const IconData saveOutline = Icons.bookmark_border_rounded;

  /// Link icon
  static const IconData link = Icons.link_rounded;

  /// Send icon
  static const IconData send = Icons.send_rounded;

  /// Attach icon
  static const IconData attach = Icons.attach_file_rounded;

  /// Download icon
  static const IconData download = Icons.download_rounded;

  /// Upload icon
  static const IconData upload = Icons.upload_rounded;

  // ==========================================================================
  // MEDIA ICONS
  // ==========================================================================

  /// Photo icon
  static const IconData photo = Icons.photo_library_rounded;

  /// Camera icon
  static const IconData camera = Icons.camera_alt_rounded;

  /// Video icon
  static const IconData video = Icons.videocam_rounded;

  /// Gallery icon
  static const IconData gallery = Icons.collections_rounded;

  /// Play icon
  static const IconData play = Icons.play_arrow_rounded;

  /// Pause icon
  static const IconData pause = Icons.pause_rounded;

  /// Stop icon
  static const IconData stop = Icons.stop_rounded;

  /// Volume on icon
  static const IconData volumeOn = Icons.volume_up_rounded;

  /// Volume off icon
  static const IconData volumeOff = Icons.volume_off_rounded;

  // ==========================================================================
  // SOCIAL ICONS
  // ==========================================================================

  /// Follow icon
  static const IconData follow = Icons.person_add_rounded;
  static const IconData followOutline = Icons.person_add_outlined;

  /// Unfollow icon
  static const IconData unfollow = Icons.person_remove_rounded;

  /// Friends icon
  static const IconData friends = Icons.group_rounded;

  /// Group icon
  static const IconData group = Icons.groups_rounded;

  /// Verified badge icon
  static const IconData verified = Icons.verified_rounded;

  /// Mention icon
  static const IconData mention = Icons.alternate_email_rounded;

  // ==========================================================================
  // COMMUNICATION ICONS
  // ==========================================================================

  /// Call icon
  static const IconData call = Icons.call_rounded;

  /// Video call icon
  static const IconData videoCall = Icons.videocam_rounded;

  /// Voice call icon
  static const IconData voiceCall = Icons.phone_rounded;

  /// Message icon
  static const IconData message = Icons.message_rounded;

  /// Email icon
  static const IconData email = Icons.email_rounded;

  /// Notification icon
  static const IconData notification = Icons.notifications_rounded;
  static const IconData notificationOutline = Icons.notifications_outlined;

  // ==========================================================================
  // SETTINGS ICONS
  // ==========================================================================

  /// Settings icon
  static const IconData settings = Icons.settings_rounded;

  /// Account icon
  static const IconData account = Icons.account_circle_rounded;

  /// Privacy icon
  static const IconData privacy = Icons.lock_rounded;

  /// Security icon
  static const IconData security = Icons.security_rounded;

  /// Help icon
  static const IconData help = Icons.help_outline_rounded;

  /// Info icon
  static const IconData info = Icons.info_outline_rounded;

  /// Logout icon
  static const IconData logout = Icons.logout_rounded;

  // ==========================================================================
  // STATUS ICONS
  // ==========================================================================

  /// Online icon
  static const IconData online = Icons.circle;

  /// Offline icon
  static const IconData offline = Icons.circle_outlined;

  /// Typing icon
  static const IconData typing = Icons.more_horiz_rounded;

  /// Read receipt icon
  static const IconData read = Icons.done_all_rounded;

  /// Delivered icon
  static const IconData delivered = Icons.done_rounded;

  /// Sent icon
  static const IconData sent = Icons.done_rounded;

  // ==========================================================================
  // SEARCH ICONS
  // ==========================================================================

  /// Search icon
  static const IconData search = Icons.search_rounded;

  /// Filter icon
  static const IconData filter = Icons.filter_alt_rounded;

  /// Sort icon
  static const IconData sort = Icons.sort_rounded;
}

/// Icon state enum
enum IconState {
  standard,
  primary,
  secondary,
  accent,
  success,
  warning,
  error,
  info,
}

/// Icon size enum
enum PostgramIconSize {
  xs,
  sm,
  md,
  lg,
  xl,
  xxl,
}

/// Legacy compatibility
abstract final class PI {
  static const IconData home = PostgramIcons.home;
  static const IconData search = PostgramIcons.search;
  static const IconData add = PostgramIcons.create;
  static const IconData chat = PostgramIcons.messages;
  static const IconData profile = PostgramIcons.profile;
  static const IconData like = PostgramIcons.like;
  static const IconData back = PostgramIcons.back;
  static const IconData close = PostgramIcons.close;
}
