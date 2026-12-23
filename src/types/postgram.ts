export type ThemeMode = 'light' | 'dark' | 'oled';

export type NavRoute =
  | 'home'
  | 'trending'
  | 'reels'
  | 'live'
  | 'notifications'
  | 'messages'
  | 'bookmarks'
  | 'groups'
  | 'channels'
  | 'communities'
  | 'shop'
  | 'market'
  | 'profile'
  | 'settings'
  | 'search';

export type FeedTab = 'forYou' | 'following' | 'trending' | 'polls' | 'channels' | 'latest';

export interface UserProfile {
  uid: string;
  email: string;
  username: string;
  displayName: string;
  photoUrl?: string;
  coverGradient?: string;
  avatarColor: string;
  bio?: string;
  location?: string;
  website?: string;
  isVerified: boolean;
  isPrivate: boolean;
  followersCount: number;
  followingCount: number;
  postsCount: number;
  isCloseFriend?: boolean;
  createdAt: string;
}

export interface PollOption {
  id: string;
  text: string;
  votes: number;
  voterUids: string[];
}

export interface PostPoll {
  id: string;
  question: string;
  options: PollOption[];
  endsAt: string;
}

export interface PostComment {
  id: string;
  postId: string;
  authorUid: string;
  authorName: string;
  authorUsername: string;
  authorAvatarColor: string;
  authorVerified?: boolean;
  content: string;
  likesCount: number;
  likedByUids: string[];
  parentCommentId?: string;
  createdAt: string;
}

export interface PostModel {
  id: string;
  authorUid: string;
  authorUsername: string;
  authorDisplayName: string;
  authorAvatarColor: string;
  authorPhotoUrl?: string;
  authorIsVerified: boolean;
  content: string;
  mediaUrls: string[];
  poll?: PostPoll;
  hashtags: string[];
  mentions: string[];
  location?: string;
  isDraft?: boolean;
  scheduledFor?: string;
  audience: 'public' | 'followers' | 'close_friends' | 'private';
  originalPostId?: string;
  groupId?: string;
  channelId?: string;
  communityId?: string;
  likesCount: number;
  commentsCount: number;
  repostsCount: number;
  viewsCount: number;
  saveCount: number;
  isPinned: boolean;
  likedByUids: string[];
  repostedByUids: string[];
  savedByUids: string[];
  createdAt: string;
}

export interface StoryModel {
  id: string;
  authorUid: string;
  authorUsername: string;
  authorDisplayName: string;
  authorAvatarColor: string;
  mediaUrl?: string;
  bgGradient: string;
  caption?: string;
  audience: 'everyone' | 'close_friends';
  viewerUids: string[];
  isViewed?: boolean;
  createdAt: string;
  expiresAt: string;
}

export interface ReelModel {
  id: string;
  creatorId: string;
  creatorName: string;
  creatorUsername: string;
  creatorAvatarColor: string;
  creatorVerified: boolean;
  mediaUrl?: string;
  bgGradient: string;
  caption: string;
  hashtags: string[];
  musicName: string;
  musicArtist: string;
  duration: number;
  views: number;
  likes: number;
  comments: number;
  shares: number;
  saves: number;
  isLiked: boolean;
  isSaved: boolean;
  isDuet?: boolean;
  createdAt: string;
}

export type LiveStreamCategory = 'forYou' | 'gaming' | 'music' | 'lifestyle' | 'sports' | 'education';

export interface LiveChatMessage {
  id: string;
  senderName: string;
  senderColor: string;
  text: string;
  isGift?: boolean;
  giftEmoji?: string;
  giftName?: string;
  timestamp: string;
}

export interface LiveStreamModel {
  id: string;
  hostUid: string;
  hostUsername: string;
  hostDisplayName: string;
  hostAvatarColor: string;
  title: string;
  description: string;
  category: LiveStreamCategory;
  thumbnailUrl?: string;
  bgGradient: string;
  viewerCount: number;
  peakViewers: number;
  status: 'live' | 'scheduled' | 'ended';
  startedAt: string;
  scheduledStart?: string;
  allowGifts: boolean;
  allowComments: boolean;
  visualEffectId: 'original' | 'warm' | 'violet' | 'noir' | 'vivid';
  messages: LiveChatMessage[];
}

export interface LiveGiftOption {
  id: string;
  name: string;
  emoji: string;
  points: number;
  color: string;
}

export interface ChatMessage {
  id: string;
  conversationId: string;
  senderUid: string;
  content: string;
  type: 'text' | 'image' | 'audio';
  voiceDurationSec?: number;
  replyToText?: string;
  reactions: Record<string, string>;
  readByUids: string[];
  isEdited?: boolean;
  isDeleted?: boolean;
  isPinned?: boolean;
  createdAt: string;
}

export interface ConversationModel {
  id: string;
  participantUid: string;
  participantName: string;
  participantUsername: string;
  participantAvatarColor: string;
  participantVerified?: boolean;
  isOnline: boolean;
  lastMessage: string;
  lastMessageTime: string;
  unreadCount: number;
  isPinned?: boolean;
  disappearingTimer?: 'off' | '24h' | '7d';
}

export type NotificationType = 'follow' | 'like' | 'comment' | 'repost' | 'mention' | 'call' | 'live' | 'system';

export interface NotificationModel {
  id: string;
  actorUid: string;
  actorUsername: string;
  actorDisplayName: string;
  actorAvatarColor: string;
  type: NotificationType;
  previewText: string;
  targetRoute: NavRoute;
  targetId?: string;
  isRead: boolean;
  createdAt: string;
}

export interface GroupModel {
  id: string;
  name: string;
  description: string;
  category: string;
  privacy: 'Public' | 'Private';
  joinPolicy: 'open' | 'closed';
  memberApproval: boolean;
  ownerUid: string;
  memberUids: string[];
  requestedUids: string[];
  lastMessage: string;
  accentColor: string;
  createdAt: string;
}

export interface ChannelModel {
  id: string;
  name: string;
  channelUsername: string;
  description: string;
  category: string;
  ownerUid: string;
  subscribersCount: number;
  isSubscribed: boolean;
  isPrivate: boolean;
  accentColor: string;
  latestBroadcast: string;
  createdAt: string;
}

export interface CommunityModel {
  id: string;
  name: string;
  description: string;
  topics: string[];
  isPrivate: boolean;
  ownerUid: string;
  memberUids: string[];
  rules: string[];
  accentColor: string;
  createdAt: string;
}

export interface ShopProduct {
  id: string;
  shopId: string;
  shopName: string;
  shopHandle: string;
  shopType: 'digital' | 'physical';
  title: string;
  description: string;
  category: string;
  price: number;
  rating: number;
  ratingCount: number;
  imageUrl?: string;
  bgGradient: string;
  inStock: boolean;
  isBoosted?: boolean;
  createdAt: string;
}

export interface CartItem {
  productId: string;
  quantity: number;
}

export interface ShopOrder {
  id: string;
  items: { title: string; price: number; quantity: number }[];
  total: number;
  status: 'processing' | 'shipped' | 'delivered';
  createdAt: string;
}

export interface TrendingTopic {
  id: string;
  tag: string;
  category: string;
  description: string;
  postsCount: number;
}

export interface BookmarkCollection {
  id: string;
  name: string;
  postIds: string[];
}

export interface HighlightItem {
  id: string;
  title: string;
  color: string;
  count: number;
}

export interface AppSettings {
  theme: ThemeMode;
  accentColor: string;
  privateAccount: boolean;
  twoFactorEnabled: boolean;
  pushNotifications: boolean;
  liveNotifications: boolean;
  messagePreviews: boolean;
  autoPlayReels: boolean;
  language: string;
  reduceMotion: boolean;
}
