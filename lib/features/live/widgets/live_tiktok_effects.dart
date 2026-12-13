import 'package:flutter/material.dart';
import 'package:postgram/features/live/widgets/live_effects.dart';

/// TikTok / Bigo Live style visual effects for live streaming
enum LiveTikTokEffect {
  // Camera & Beauty
  original(
    'Original',
    Icons.videocam_outlined,
    category: 'Camera & Beauty',
    description: 'No effect',
  ),
  beauty(
    'Beauty',
    Icons.face_retouching_natural_rounded,
    category: 'Camera & Beauty',
    description: 'Smooth skin & enhance features',
  ),
  makeup(
    'Makeup',
    Icons.brush_rounded,
    category: 'Camera & Beauty',
    description: 'Virtual makeup styles',
  ),
  arFilters(
    'AR Filters',
    Icons.auto_awesome_rounded,
    category: 'Camera & Beauty',
    description: 'Fun AR face filters',
  ),
  blur(
    'Background Blur',
    Icons.blur_on_rounded,
    category: 'Camera & Beauty',
    description: 'Blur background',
  ),
  greenScreen(
    'Green Screen',
    Icons.filter_vintage_rounded,
    category: 'Camera & Beauty',
    description: 'Chroma key background',
  ),
  backgroundReplace(
    'Background',
    Icons.image_rounded,
    category: 'Camera & Beauty',
    description: 'Replace background',
  ),

  // Live Interaction
  floatingHearts(
    'Floating Hearts',
    Icons.favorite_rounded,
    category: 'Live Interaction',
    description: 'Hearts floating up',
  ),
  gifts(
    'Gifts',
    Icons.card_giftcard_rounded,
    category: 'Live Interaction',
    description: 'Animated gift effects',
  ),
  emojiRain(
    'Emoji Rain',
    Icons.emoji_emotions_rounded,
    category: 'Live Interaction',
    description: 'Emojis falling down',
  ),
  comments(
    'Comments',
    Icons.chat_bubble_rounded,
    category: 'Live Interaction',
    description: 'Live comment bubbles',
  ),
  followAlerts(
    'Follow Alerts',
    Icons.person_add_alt_1_rounded,
    category: 'Live Interaction',
    description: 'New follower notification',
  ),
  viewerCounter(
    'Viewer Counter',
    Icons.visibility_rounded,
    category: 'Live Interaction',
    description: 'Live viewer count',
  ),

  // Video Effects
  glow(
    'Glow',
    Icons.brightness_high_rounded,
    category: 'Video Effects',
    description: 'Soft glow effect',
  ),
  neon(
    'Neon',
    Icons.auto_awesome_rounded,
    category: 'Video Effects',
    description: 'Neon outline effect',
  ),
  glitch(
    'Glitch',
    Icons.signal_wifi_statusbar_4_bar_rounded,
    category: 'Video Effects',
    description: 'Digital glitch effect',
  ),
  blurEffect(
    'Blur',
    Icons.blur_linear_rounded,
    category: 'Video Effects',
    description: 'Motion blur effect',
  ),
  colorGrading(
    'Color Grading',
    Icons.palette_rounded,
    category: 'Video Effects',
    description: 'Cinematic color grades',
  ),
  particles(
    'Particles',
    Icons.scatter_plot_rounded,
    category: 'Video Effects',
    description: 'Floating particles',
  ),

  // Stream Overlays
  webcamFrame(
    'Webcam Frame',
    Icons.crop_free_rounded,
    category: 'Stream Overlays',
    description: 'Camera frame overlay',
  ),
  animatedBorder(
    'Animated Border',
    Icons.border_color_rounded,
    category: 'Stream Overlays',
    description: 'Animated border',
  ),
  neonFrame(
    'Neon Frame',
    Icons.crop_rounded,
    category: 'Stream Overlays',
    description: 'Neon camera frame',
  ),
  lowerThird(
    'Lower Third',
    Icons.text_fields_rounded,
    category: 'Stream Overlays',
    description: 'Name/title overlay',
  ),
  liveBadge(
    'Live Badge',
    Icons.fiber_manual_record_rounded,
    category: 'Stream Overlays',
    description: 'Pulsing LIVE indicator',
  ),
  streamStarting(
    'Starting Soon',
    Icons.schedule_rounded,
    category: 'Stream Overlays',
    description: 'Countdown to start',
  ),
  streamEnding(
    'Ending Screen',
    Icons.stop_circle_rounded,
    category: 'Stream Overlays',
    description: 'Stream end animation',
  ),
  countdownTimer(
    'Countdown',
    Icons.timer_rounded,
    category: 'Stream Overlays',
    description: 'Timer overlay',
  ),
  subscriberGoal(
    'Sub Goal',
    Icons.workspace_premium_rounded,
    category: 'Stream Overlays',
    description: 'Subscriber goal bar',
  ),
  donationGoal(
    'Donation Goal',
    Icons.attach_money_rounded,
    category: 'Stream Overlays',
    description: 'Donation progress bar',
  ),
  viewerCounterOverlay(
    'Viewer Count',
    Icons.groups_rounded,
    category: 'Stream Overlays',
    description: 'Animated viewer counter',
  ),
  animatedNameTag(
    'Name Tag',
    Icons.badge_rounded,
    category: 'Stream Overlays',
    description: 'Animated username tag',
  ),
  socialHandle(
    'Social Handle',
    Icons.link_rounded,
    category: 'Stream Overlays',
    description: 'Social media overlay',
  ),
  screenShare(
    'Screen Share',
    Icons.screen_share_rounded,
    category: 'Stream Overlays',
    description: 'Screen share layout',
  ),
  pip(
    'Picture-in-Picture',
    Icons.picture_in_picture_rounded,
    category: 'Stream Overlays',
    description: 'PiP camera view',
  ),
  multiCam(
    'Multi-Camera',
    Icons.cameraswitch_rounded,
    category: 'Stream Overlays',
    description: 'Multi-cam layout',
  ),
  splitScreen(
    'Split Screen',
    Icons.view_column_rounded,
    category: 'Stream Overlays',
    description: 'Split screen view',
  ),
  animatedBg(
    'Animated Background',
    Icons.animation_rounded,
    category: 'Stream Overlays',
    description: 'Dynamic background',
  ),

  // Celebration Effects
  confetti(
    'Confetti',
    Icons.celebration_rounded,
    category: 'Celebration',
    description: 'Confetti burst',
  ),
  fireworks(
    'Fireworks',
    Icons.celebration_outlined,
    category: 'Celebration',
    description: 'Fireworks display',
  ),
  roseShower(
    'Rose Shower',
    Icons.local_florist_rounded,
    category: 'Celebration',
    description: 'Falling roses',
  ),
  coinBurst(
    'Coin Burst',
    Icons.monetization_on_rounded,
    category: 'Celebration',
    description: 'Coins explosion',
  ),
  crown(
    'Crown',
    Icons.workspace_premium_rounded,
    category: 'Celebration',
    description: 'VIP crown animation',
  ),
  leaderboard(
    'Leaderboard',
    Icons.leaderboard_rounded,
    category: 'Celebration',
    description: 'Top supporters',
  );

  const LiveTikTokEffect(
    this.label,
    this.icon, {
    required this.category,
    required this.description,
  });

  final String label;
  final IconData icon;
  final String category;
  final String description;

  String get id => name;

  static const List<LiveTikTokEffect> all = [
    // Camera & Beauty
    original,
    beauty,
    makeup,
    arFilters,
    blur,
    greenScreen,
    backgroundReplace,
    // Live Interaction
    floatingHearts,
    gifts,
    emojiRain,
    comments,
    followAlerts,
    viewerCounter,
    // Video Effects
    glow,
    neon,
    glitch,
    blurEffect,
    colorGrading,
    particles,
    // Stream Overlays
    webcamFrame,
    animatedBorder,
    neonFrame,
    lowerThird,
    liveBadge,
    streamStarting,
    streamEnding,
    countdownTimer,
    subscriberGoal,
    donationGoal,
    viewerCounterOverlay,
    animatedNameTag,
    socialHandle,
    screenShare,
    pip,
    multiCam,
    splitScreen,
    animatedBg,
    // Celebration
    confetti,
    fireworks,
    roseShower,
    coinBurst,
    crown,
    leaderboard,
  ];

  static const List<String> categories = [
    'Camera & Beauty',
    'Live Interaction',
    'Video Effects',
    'Stream Overlays',
    'Celebration',
  ];

  static List<LiveTikTokEffect> getByCategory(String category) {
    return all.where((e) => e.category == category).toList();
  }

  /// Maps picker choices to a transparent camera treatment. Face/camera pixels
  /// remain the base layer; none of these choices may replace the video.
  LiveVisualEffect get cameraEffect => switch (this) {
    original ||
    viewerCounter ||
    lowerThird ||
    liveBadge ||
    streamStarting ||
    streamEnding ||
    countdownTimer ||
    subscriberGoal ||
    donationGoal ||
    viewerCounterOverlay ||
    animatedNameTag ||
    socialHandle ||
    screenShare ||
    pip ||
    multiCam ||
    splitScreen ||
    blur ||
    greenScreen ||
    backgroundReplace => LiveVisualEffect.original,
    beauty || makeup || blurEffect => LiveVisualEffect.beauty,
    arFilters || glow || colorGrading => LiveVisualEffect.aurora,
    floatingHearts => LiveVisualEffect.floatingHearts,
    gifts => LiveVisualEffect.giftShower,
    emojiRain => LiveVisualEffect.emojiRain,
    comments => LiveVisualEffect.chatBubbles,
    followAlerts => LiveVisualEffect.followAlert,
    neon || neonFrame => LiveVisualEffect.neonFrame,
    glitch => LiveVisualEffect.glitch,
    particles || animatedBg => LiveVisualEffect.bubbles,
    webcamFrame => LiveVisualEffect.webcamFrame,
    animatedBorder => LiveVisualEffect.animatedBorder,
    confetti => LiveVisualEffect.confetti,
    fireworks => LiveVisualEffect.fireworks,
    roseShower => LiveVisualEffect.roseShower,
    coinBurst => LiveVisualEffect.coinBurst,
    crown => LiveVisualEffect.crown,
    leaderboard => LiveVisualEffect.leaderboard,
  };

  Color get categoryColor {
    switch (category) {
      case 'Camera & Beauty':
        return const Color(0xFFEC4899); // Pink
      case 'Live Interaction':
        return const Color(0xFF38BDF8); // Sky
      case 'Video Effects':
        return const Color(0xFFA855F7); // Purple
      case 'Stream Overlays':
        return const Color(0xFFF59E0B); // Amber
      case 'Celebration':
        return const Color(0xFF22C55E); // Green
      default:
        return const Color(0xFF7C3AED);
    }
  }

  IconData get categoryIcon {
    switch (category) {
      case 'Camera & Beauty':
        return Icons.face_retouching_natural_rounded;
      case 'Live Interaction':
        return Icons.favorite_rounded;
      case 'Video Effects':
        return Icons.auto_awesome_rounded;
      case 'Stream Overlays':
        return Icons.layers_rounded;
      case 'Celebration':
        return Icons.celebration_rounded;
      default:
        return Icons.star_rounded;
    }
  }
}

/// Particle effect types for video overlays
enum ParticleEffect {
  hearts('Hearts', '💖'),
  sparkles('Sparkles', '✨'),
  stars('Stars', '⭐'),
  bubbles('Bubbles', '🫧'),
  snow('Snow', '❄️'),
  confetti('Confetti', '🎉'),
  fire('Fire', '🔥'),
  roses('Roses', '🌹'),
  coins('Coins', '🪙'),
  emojis('Emojis', '😍'),
  crowns('Crowns', '👑'),
  music('Music', '🎵');

  const ParticleEffect(this.label, this.emoji);
  final String label;
  final String emoji;
}

/// Beauty filter intensity
enum BeautyLevel {
  off('Off', 0.0),
  natural('Natural', 0.3),
  smooth('Smooth', 0.5),
  flawless('Flawless', 0.7),
  glamour('Glamour', 1.0);

  const BeautyLevel(this.label, this.intensity);
  final String label;
  final double intensity;
}

/// AR Filter types
enum ArFilterType {
  none('None', ''),
  cat('Cat Ears', 'cat_ears'),
  dog('Dog Face', 'dog_face'),
  bunny('Bunny', 'bunny_ears'),
  glasses('Cool Glasses', 'glasses'),
  mustache('Mustache', 'mustache'),
  flower('Flower Crown', 'flower_crown'),
  butterfly('Butterfly', 'butterfly'),
  angel('Angel Halo', 'angel_halo'),
  devil('Devil Horns', 'devil_horns');

  const ArFilterType(this.label, this.assetName);
  final String label;
  final String assetName;
}

/// Background replacement options
enum BackgroundType {
  none('None', null),
  blur('Blur', 'blur'),
  classroom('Classroom', 'bg_classroom'),
  studio('Studio', 'bg_studio'),
  nature('Nature', 'bg_nature'),
  city('City', 'bg_city'),
  space('Space', 'bg_space'),
  abstract('Abstract', 'bg_abstract'),
  gradient('Gradient', 'gradient'),
  custom('Custom Image', 'custom');

  const BackgroundType(this.label, this.assetName);
  final String label;
  final String? assetName;
}

/// Color grading presets (TikTok style)
enum ColorGrade {
  none('Original', null),
  cinematic('Cinematic', 'cinematic'),
  vintage('Vintage', 'vintage'),
  warm('Warm', 'warm'),
  cool('Cool', 'cool'),
  moody('Moody', 'moody'),
  vibrant('Vibrant', 'vibrant'),
  bw('Black & White', 'bw'),
  film('Film', 'film'),
  pastel('Pastel', 'pastel'),
  neon('Neon', 'neon'),
  cyberpunk('Cyberpunk', 'cyberpunk');

  const ColorGrade(this.label, this.presetName);
  final String label;
  final String? presetName;
}

/// Gift animation styles
enum GiftAnimationStyle {
  pop('Pop', 'pop'),
  float('Float Up', 'float'),
  rain('Rain Down', 'rain'),
  explode('Explode', 'explode'),
  spiral('Spiral', 'spiral'),
  bounce('Bounce', 'bounce');

  const GiftAnimationStyle(this.label, this.style);
  final String label;
  final String style;
}

/// Extended gift catalog with TikTok/Bigo style gifts
class TikTokGiftOption {
  const TikTokGiftOption({
    required this.id,
    required this.name,
    required this.emoji,
    required this.points,
    required this.color,
    required this.animationStyle,
    this.isPremium = false,
    this.category = 'Standard',
  });

  final String id;
  final String name;
  final String emoji;
  final int points;
  final Color color;
  final GiftAnimationStyle animationStyle;
  final bool isPremium;
  final String category;
}

const List<TikTokGiftOption> tiktokGiftCatalog = [
  // Standard gifts (1-100 points)
  TikTokGiftOption(
    id: 'rose',
    name: 'Rose',
    emoji: '🌹',
    points: 1,
    color: Color(0xFFFF6B9A),
    animationStyle: GiftAnimationStyle.float,
    category: 'Flowers',
  ),
  TikTokGiftOption(
    id: 'heart',
    name: 'Heart',
    emoji: '💖',
    points: 5,
    color: Color(0xFFFF4F81),
    animationStyle: GiftAnimationStyle.pop,
    category: 'Love',
  ),
  TikTokGiftOption(
    id: 'coffee',
    name: 'Coffee',
    emoji: '☕',
    points: 10,
    color: Color(0xFFC88A5B),
    animationStyle: GiftAnimationStyle.bounce,
    category: 'Food',
  ),
  TikTokGiftOption(
    id: 'clap',
    name: 'Clap',
    emoji: '👏',
    points: 20,
    color: Color(0xFFFFBD4A),
    animationStyle: GiftAnimationStyle.pop,
    category: 'Support',
  ),
  TikTokGiftOption(
    id: 'love',
    name: 'Love Letter',
    emoji: '💝',
    points: 30,
    color: Color(0xFFFF5AA5),
    animationStyle: GiftAnimationStyle.float,
    category: 'Love',
  ),
  TikTokGiftOption(
    id: 'fire',
    name: 'Fire',
    emoji: '🔥',
    points: 50,
    color: Color(0xFFFF7547),
    animationStyle: GiftAnimationStyle.explode,
    category: 'Hype',
  ),
  TikTokGiftOption(
    id: 'music',
    name: 'Music',
    emoji: '🎵',
    points: 80,
    color: Color(0xFF9E87FF),
    animationStyle: GiftAnimationStyle.spiral,
    category: 'Fun',
  ),
  TikTokGiftOption(
    id: 'confetti',
    name: 'Confetti',
    emoji: '🎉',
    points: 100,
    color: Color(0xFFFFC857),
    animationStyle: GiftAnimationStyle.rain,
    category: 'Celebration',
  ),

  // Premium gifts (150-1000 points)
  TikTokGiftOption(
    id: 'trophy',
    name: 'Trophy',
    emoji: '🏆',
    points: 150,
    color: Color(0xFFFFD166),
    animationStyle: GiftAnimationStyle.explode,
    isPremium: true,
    category: 'Achievement',
  ),
  TikTokGiftOption(
    id: 'crown',
    name: 'Crown',
    emoji: '👑',
    points: 300,
    color: Color(0xFFFFD54F),
    animationStyle: GiftAnimationStyle.float,
    isPremium: true,
    category: 'VIP',
  ),
  TikTokGiftOption(
    id: 'rocket',
    name: 'Rocket',
    emoji: '🚀',
    points: 500,
    color: Color(0xFF76D7FF),
    animationStyle: GiftAnimationStyle.explode,
    isPremium: true,
    category: 'Hype',
  ),
  TikTokGiftOption(
    id: 'diamond',
    name: 'Diamond',
    emoji: '💎',
    points: 1000,
    color: Color(0xFF69D9FF),
    animationStyle: GiftAnimationStyle.spiral,
    isPremium: true,
    category: 'VIP',
  ),

  // Super gifts (2000+ points) - TikTok style
  TikTokGiftOption(
    id: 'unicorn',
    name: 'Unicorn',
    emoji: '🦄',
    points: 2000,
    color: Color(0xFFEF89FF),
    animationStyle: GiftAnimationStyle.explode,
    isPremium: true,
    category: 'Legendary',
  ),
  TikTokGiftOption(
    id: 'castle',
    name: 'Castle',
    emoji: '🏰',
    points: 5000,
    color: Color(0xFFB99AFF),
    animationStyle: GiftAnimationStyle.explode,
    isPremium: true,
    category: 'Legendary',
  ),
  TikTokGiftOption(
    id: 'lion',
    name: 'Lion',
    emoji: '🦁',
    points: 10000,
    color: Color(0xFFFF9B54),
    animationStyle: GiftAnimationStyle.explode,
    isPremium: true,
    category: 'Legendary',
  ),
  TikTokGiftOption(
    id: 'star_shower',
    name: 'Star Shower',
    emoji: '🌟',
    points: 25000,
    color: Color(0xFFFFDF70),
    animationStyle: GiftAnimationStyle.rain,
    isPremium: true,
    category: 'Legendary',
  ),
  TikTokGiftOption(
    id: 'galaxy',
    name: 'Galaxy',
    emoji: '🌌',
    points: 50000,
    color: Color(0xFF8B5CF6),
    animationStyle: GiftAnimationStyle.spiral,
    isPremium: true,
    category: 'Mythic',
  ),
  TikTokGiftOption(
    id: 'dragon',
    name: 'Dragon',
    emoji: '🐉',
    points: 100000,
    color: Color(0xFFEF4444),
    animationStyle: GiftAnimationStyle.explode,
    isPremium: true,
    category: 'Mythic',
  ),
];

/// Get gifts by category
List<TikTokGiftOption> getGiftsByCategory(String category) {
  if (category == 'All') return tiktokGiftCatalog;
  return tiktokGiftCatalog.where((g) => g.category == category).toList();
}

/// Get all gift categories
List<String> getGiftCategories() {
  final categories = tiktokGiftCatalog.map((g) => g.category).toSet().toList();
  categories.sort();
  return ['All', ...categories];
}

/// Live stream overlay data models
class StreamOverlay {
  const StreamOverlay({
    required this.id,
    required this.type,
    required this.position,
    this.data = const {},
    this.enabled = true,
  });

  final String id;
  final String type;
  final OverlayPosition position;
  final Map<String, dynamic> data;
  final bool enabled;
}

enum OverlayPosition {
  topLeft,
  topCenter,
  topRight,
  centerLeft,
  center,
  centerRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
}

class LowerThirdData {
  const LowerThirdData({
    this.name = '',
    this.displayName = '',
    this.title = '',
    this.socialHandle = '',
    this.showSocial = false,
    this.verified = false,
    this.vipLevel = 0,
  });
  final String name;
  final String displayName;
  final String title;
  final String socialHandle;
  final bool showSocial;
  final bool verified;
  final int vipLevel;

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'displayName': displayName,
      'title': title,
      'socialHandle': socialHandle,
      'showSocial': showSocial,
      'verified': verified,
      'vipLevel': vipLevel,
    };
  }
}

class GoalBarData {
  const GoalBarData({
    this.current = 0,
    this.target = 1000,
    this.label = 'Goal',
    this.icon = Icons.star,
  });
  final int current;
  final int target;
  final String label;
  final IconData icon;

  double get progress => target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;

  Map<String, dynamic> toMap() {
    return {
      'current': current,
      'target': target,
      'label': label,
      'iconCodePoint': icon.codePoint,
    };
  }
}

class CountdownData {
  const CountdownData({
    this.duration = const Duration(minutes: 5),
    this.label = 'Starting in',
    this.autoStart = false,
  });
  final Duration duration;
  final String label;
  final bool autoStart;

  Map<String, dynamic> toMap() {
    return {
      'durationSeconds': duration.inSeconds,
      'label': label,
      'autoStart': autoStart,
    };
  }
}

class ViewerCounterData {
  const ViewerCounterData({
    this.count = 0,
    this.showPeak = true,
    this.animated = true,
  });
  final int count;
  final bool showPeak;
  final bool animated;

  Map<String, dynamic> toMap() {
    return {'count': count, 'showPeak': showPeak, 'animated': animated};
  }
}

class NameTagData {
  const NameTagData({
    this.username = '',
    this.displayName = '',
    this.verified = false,
    this.vipLevel = 0,
  });
  final String username;
  final String displayName;
  final bool verified;
  final int vipLevel;

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'displayName': displayName,
      'verified': verified,
      'vipLevel': vipLevel,
    };
  }
}

class SocialHandleData {
  const SocialHandleData({
    this.platform = 'instagram',
    this.handle = '',
    this.showIcon = true,
  });
  final String platform;
  final String handle;
  final bool showIcon;

  Map<String, dynamic> toMap() {
    return {'platform': platform, 'handle': handle, 'showIcon': showIcon};
  }
}
