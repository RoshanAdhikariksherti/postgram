import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import {
  ACCENT_SWATCHES,
  INITIAL_CHANNELS,
  INITIAL_COLLECTIONS,
  INITIAL_COMMENTS,
  INITIAL_COMMUNITIES,
  INITIAL_CONVERSATIONS,
  INITIAL_FOLLOWING_UIDS,
  INITIAL_GROUPS,
  INITIAL_HIGHLIGHTS,
  INITIAL_LIVE_STREAMS,
  INITIAL_MESSAGES,
  INITIAL_NOTIFICATIONS,
  INITIAL_ORDERS,
  INITIAL_POSTS,
  INITIAL_PRODUCTS,
  INITIAL_REELS,
  INITIAL_SETTINGS,
  INITIAL_STORIES,
  INITIAL_TRENDING,
  INITIAL_USERS,
} from '../data/seed';
import { extractHashtags, extractMentions, uidGen } from '../lib/utils';
import type {
  AppSettings,
  BookmarkCollection,
  CartItem,
  ChannelModel,
  ChatMessage,
  CommunityModel,
  ConversationModel,
  GroupModel,
  HighlightItem,
  LiveGiftOption,
  LiveStreamCategory,
  LiveStreamModel,
  NavRoute,
  NotificationModel,
  PostComment,
  PostModel,
  ReelModel,
  ShopOrder,
  ShopProduct,
  StoryModel,
  ThemeMode,
  TrendingTopic,
  UserProfile,
} from '../types/postgram';

interface ToastItem {
  id: string;
  message: string;
}

interface PersistedState {
  isAuthenticated: boolean;
  users: UserProfile[];
  currentUserId: string;
  followingUids: string[];
  requestedFollowUids: string[];
  posts: PostModel[];
  comments: PostComment[];
  stories: StoryModel[];
  reels: ReelModel[];
  liveStreams: LiveStreamModel[];
  conversations: ConversationModel[];
  messages: Record<string, ChatMessage[]>;
  notifications: NotificationModel[];
  groups: GroupModel[];
  channels: ChannelModel[];
  communities: CommunityModel[];
  products: ShopProduct[];
  cart: CartItem[];
  orders: ShopOrder[];
  collections: BookmarkCollection[];
  highlights: HighlightItem[];
  recentSearches: string[];
  settings: AppSettings;
}

const STORAGE_KEY = 'postgram_web_state_v1';

const defaultPersistedState: PersistedState = {
  isAuthenticated: true,
  users: INITIAL_USERS,
  currentUserId: 'u_me',
  followingUids: INITIAL_FOLLOWING_UIDS,
  requestedFollowUids: [],
  posts: INITIAL_POSTS,
  comments: INITIAL_COMMENTS,
  stories: INITIAL_STORIES,
  reels: INITIAL_REELS,
  liveStreams: INITIAL_LIVE_STREAMS,
  conversations: INITIAL_CONVERSATIONS,
  messages: INITIAL_MESSAGES,
  notifications: INITIAL_NOTIFICATIONS,
  groups: INITIAL_GROUPS,
  channels: INITIAL_CHANNELS,
  communities: INITIAL_COMMUNITIES,
  products: INITIAL_PRODUCTS,
  cart: [],
  orders: INITIAL_ORDERS,
  collections: INITIAL_COLLECTIONS,
  highlights: INITIAL_HIGHLIGHTS,
  recentSearches: ['goldenhour', 'minimalism', 'Maya Lin'],
  settings: INITIAL_SETTINGS,
};

function loadInitialState(): PersistedState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return defaultPersistedState;
    const parsed = JSON.parse(raw) as Partial<PersistedState>;
    return {
      ...defaultPersistedState,
      ...parsed,
      settings: {
        ...INITIAL_SETTINGS,
        ...(parsed.settings ?? {}),
      },
    };
  } catch {
    return defaultPersistedState;
  }
}

interface PostgramContextValue extends PersistedState {
  currentUser: UserProfile;
  trending: TrendingTopic[];
  route: NavRoute;
  activeHashtag: string | null;
  activeProfileUid: string | null;
  activePostId: string | null;
  activeConversationId: string | null;
  activeLiveId: string | null;
  activeStoryId: string | null;
  showComposer: boolean;
  quotePostTarget: PostModel | null;
  toasts: ToastItem[];
  unreadNotificationsCount: number;
  unreadMessagesCount: number;
  cartCount: number;

  navigate: (route: NavRoute, opts?: { hashtag?: string | null; profileUid?: string | null; liveId?: string | null; conversationId?: string | null }) => void;
  setActivePostId: (id: string | null) => void;
  setActiveConversationId: (id: string | null) => void;
  setActiveLiveId: (id: string | null) => void;
  setActiveStoryId: (id: string | null) => void;
  openComposer: (quoteTarget?: PostModel | null) => void;
  closeComposer: () => void;
  toast: (message: string) => void;

  // Auth & Profile
  signIn: (email?: string) => void;
  signOut: () => void;
  updateProfile: (patch: Partial<Pick<UserProfile, 'displayName' | 'username' | 'bio' | 'location' | 'website' | 'isPrivate'>>) => void;
  toggleFollow: (targetUid: string) => void;
  toggleCloseFriend: (targetUid: string) => void;

  // Posts & Comments
  createPost: (input: {
    content: string;
    mediaUrls?: string[];
    location?: string;
    audience?: PostModel['audience'];
    pollQuestion?: string;
    pollOptions?: string[];
    isDraft?: boolean;
    scheduledFor?: string;
    originalPostId?: string;
    groupId?: string;
    communityId?: string;
  }) => void;
  publishDraft: (postId: string) => void;
  deletePost: (postId: string) => void;
  togglePinPost: (postId: string) => void;
  toggleLikePost: (postId: string) => void;
  toggleRepost: (postId: string) => void;
  toggleSavePost: (postId: string) => void;
  votePoll: (postId: string, optionId: string) => void;
  addComment: (postId: string, content: string, parentCommentId?: string) => void;
  toggleLikeComment: (commentId: string) => void;

  // Stories
  createStory: (caption: string, audience: 'everyone' | 'close_friends', bgGradient: string) => void;
  markStoryViewed: (storyId: string) => void;

  // Reels
  toggleLikeReel: (reelId: string) => void;
  toggleSaveReel: (reelId: string) => void;
  createReel: (caption: string, musicName: string, musicArtist: string, bgGradient: string) => void;

  // Live
  startLiveStream: (input: { title: string; description: string; category: LiveStreamCategory; allowGifts: boolean }) => LiveStreamModel;
  endLiveStream: (liveId: string) => void;
  sendLiveChat: (liveId: string, text: string) => void;
  sendLiveGift: (liveId: string, gift: LiveGiftOption) => void;
  setLiveEffect: (liveId: string, effect: LiveStreamModel['visualEffectId']) => void;

  // Messaging
  startConversation: (targetUid: string) => ConversationModel;
  markConversationRead: (conversationId: string) => void;
  sendMessage: (conversationId: string, content: string, type?: ChatMessage['type'], replyToText?: string, voiceDurationSec?: number) => void;
  reactMessage: (conversationId: string, messageId: string, emoji: string) => void;
  deleteMessage: (conversationId: string, messageId: string) => void;
  toggleDisappearing: (conversationId: string) => void;

  // Notifications
  markAllNotificationsRead: () => void;
  markNotificationRead: (id: string) => void;

  // Bookmarks / Collections
  createCollection: (name: string) => void;
  togglePostInCollection: (collectionId: string, postId: string) => void;

  // Groups / Channels / Communities
  toggleJoinGroup: (groupId: string) => void;
  createGroup: (name: string, description: string, category: string, privacy: 'Public' | 'Private', memberApproval: boolean) => void;
  toggleSubscribeChannel: (channelId: string) => void;
  createChannel: (name: string, channelUsername: string, description: string, category: string) => void;
  toggleJoinCommunity: (communityId: string) => void;
  createCommunity: (name: string, description: string, topics: string[]) => void;

  // Shop
  addToCart: (productId: string) => void;
  updateCartQty: (productId: string, delta: number) => void;
  checkoutCart: () => void;
  createProduct: (input: { title: string; description: string; category: string; price: number; shopType: 'digital' | 'physical' }) => void;

  // Search & Settings
  addRecentSearch: (query: string) => void;
  clearRecentSearches: () => void;
  updateSettings: (patch: Partial<AppSettings>) => void;
  cycleTheme: () => void;
  resetDemoData: () => void;
}

const PostgramContext = createContext<PostgramContextValue | null>(null);

export const PostgramProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [state, setState] = useState<PersistedState>(loadInitialState);
  const [route, setRoute] = useState<NavRoute>('home');
  const [activeHashtag, setActiveHashtag] = useState<string | null>(null);
  const [activeProfileUid, setActiveProfileUid] = useState<string | null>(null);
  const [activePostId, setActivePostId] = useState<string | null>(null);
  const [activeConversationId, setActiveConversationId] = useState<string | null>(null);
  const [activeLiveId, setActiveLiveId] = useState<string | null>(null);
  const [activeStoryId, setActiveStoryId] = useState<string | null>(null);
  const [showComposer, setShowComposer] = useState(false);
  const [quotePostTarget, setQuotePostTarget] = useState<PostModel | null>(null);
  const [toasts, setToasts] = useState<ToastItem[]>([]);

  // Persist state to localStorage (safely omitting bulky transient keys if needed)
  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch {
      // Ignore quota errors
    }
  }, [state]);

  // Apply Light / Dark / OLED class & accent variables to <html>
  useEffect(() => {
    const root = document.documentElement;
    root.classList.remove('dark', 'oled');
    if (state.settings.theme === 'dark') root.classList.add('dark');
    if (state.settings.theme === 'oled') root.classList.add('oled');

    const swatch = ACCENT_SWATCHES.find((s) => s.hex === state.settings.accentColor) ?? ACCENT_SWATCHES[0];
    root.style.setProperty('--pg-brand', swatch.hex);
    root.style.setProperty('--pg-brand-secondary', swatch.secondary);
    root.style.setProperty('--pg-brand-accent', swatch.accent);
  }, [state.settings.theme, state.settings.accentColor]);

  const toast = useCallback((message: string) => {
    const id = uidGen('toast');
    setToasts((prev) => [...prev.slice(-2), { id, message }]);
    window.setTimeout(() => {
      setToasts((prev) => prev.filter((t) => t.id !== id));
    }, 2800);
  }, []);

  const currentUser = useMemo(
    () => state.users.find((u) => u.uid === state.currentUserId) ?? state.users[0],
    [state.users, state.currentUserId]
  );

  const navigate: PostgramContextValue['navigate'] = useCallback((nextRoute, opts) => {
    setRoute(nextRoute);
    if (opts?.hashtag !== undefined) setActiveHashtag(opts.hashtag);
    else if (nextRoute !== 'trending') setActiveHashtag(null);

    if (opts?.profileUid !== undefined) setActiveProfileUid(opts.profileUid);
    else if (nextRoute !== 'profile') setActiveProfileUid(null);

    if (opts?.liveId !== undefined) setActiveLiveId(opts.liveId);
    if (opts?.conversationId !== undefined) setActiveConversationId(opts.conversationId);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }, []);

  const openComposer = useCallback((quoteTarget: PostModel | null = null) => {
    setQuotePostTarget(quoteTarget);
    setShowComposer(true);
  }, []);

  const closeComposer = useCallback(() => {
    setShowComposer(false);
    setQuotePostTarget(null);
  }, []);

  // Auth & Profile
  const signIn = useCallback((email?: string) => {
    setState((prev) => ({
      ...prev,
      isAuthenticated: true,
      users: email
        ? prev.users.map((u) => (u.uid === prev.currentUserId ? { ...u, email } : u))
        : prev.users,
    }));
    setRoute('home');
    toast('Signed in to Postgram');
  }, [toast]);

  const signOut = useCallback(() => {
    setState((prev) => ({ ...prev, isAuthenticated: false }));
  }, []);

  const updateProfile = useCallback(
    (patch: Partial<Pick<UserProfile, 'displayName' | 'username' | 'bio' | 'location' | 'website' | 'isPrivate'>>) => {
      setState((prev) => ({
        ...prev,
        users: prev.users.map((u) => (u.uid === prev.currentUserId ? { ...u, ...patch } : u)),
        posts: prev.posts.map((p) =>
          p.authorUid === prev.currentUserId
            ? {
                ...p,
                authorDisplayName: patch.displayName ?? p.authorDisplayName,
                authorUsername: patch.username ?? p.authorUsername,
              }
            : p
        ),
        settings:
          patch.isPrivate !== undefined
            ? { ...prev.settings, privateAccount: patch.isPrivate }
            : prev.settings,
      }));
      toast('Profile updated');
    },
    [toast]
  );

  const toggleFollow = useCallback(
    (targetUid: string) => {
      setState((prev) => {
        if (targetUid === prev.currentUserId) return prev;
        const target = prev.users.find((u) => u.uid === targetUid);
        const isFollowing = prev.followingUids.includes(targetUid);
        const isRequested = prev.requestedFollowUids.includes(targetUid);

        if (isRequested) {
          toast('Follow request cancelled');
          return {
            ...prev,
            requestedFollowUids: prev.requestedFollowUids.filter((id) => id !== targetUid),
          };
        }
        if (isFollowing) {
          toast(`Unfollowed @${target?.username ?? 'user'}`);
          return {
            ...prev,
            followingUids: prev.followingUids.filter((id) => id !== targetUid),
            users: prev.users.map((u) =>
              u.uid === targetUid
                ? { ...u, followersCount: Math.max(0, u.followersCount - 1) }
                : u.uid === prev.currentUserId
                ? { ...u, followingCount: Math.max(0, u.followingCount - 1) }
                : u
            ),
          };
        }
        if (target?.isPrivate) {
          toast('Follow request sent');
          return {
            ...prev,
            requestedFollowUids: [...prev.requestedFollowUids, targetUid],
          };
        }
        toast(`Following @${target?.username ?? 'user'}`);
        return {
          ...prev,
          followingUids: [...prev.followingUids, targetUid],
          users: prev.users.map((u) =>
            u.uid === targetUid
              ? { ...u, followersCount: u.followersCount + 1 }
              : u.uid === prev.currentUserId
              ? { ...u, followingCount: u.followingCount + 1 }
              : u
          ),
        };
      });
    },
    [toast]
  );

  const toggleCloseFriend = useCallback(
    (targetUid: string) => {
      setState((prev) => ({
        ...prev,
        users: prev.users.map((u) =>
          u.uid === targetUid ? { ...u, isCloseFriend: !u.isCloseFriend } : u
        ),
      }));
      toast('Updated Close Friends list');
    },
    [toast]
  );

  // Posts & Comments
  const createPost: PostgramContextValue['createPost'] = useCallback(
    (input) => {
      const id = uidGen('p');
      const now = new Date().toISOString();
      const pollOptionsClean = (input.pollOptions ?? []).map((o) => o.trim()).filter(Boolean);
      const poll =
        input.pollQuestion?.trim() && pollOptionsClean.length >= 2
          ? {
              id: uidGen('poll'),
              question: input.pollQuestion.trim(),
              endsAt: new Date(Date.now() + 48 * 3_600_000).toISOString(),
              options: pollOptionsClean.map((text, idx) => ({
                id: `opt_${idx}_${Date.now()}`,
                text,
                votes: 0,
                voterUids: [],
              })),
            }
          : undefined;

      setState((prev) => {
        const me = prev.users.find((u) => u.uid === prev.currentUserId) ?? prev.users[0];
        const newPost: PostModel = {
          id,
          authorUid: me.uid,
          authorUsername: me.username,
          authorDisplayName: me.displayName,
          authorAvatarColor: me.avatarColor,
          authorIsVerified: me.isVerified,
          content: input.content.trim(),
          mediaUrls: input.mediaUrls ?? [],
          poll,
          hashtags: extractHashtags(input.content),
          mentions: extractMentions(input.content),
          location: input.location?.trim() || undefined,
          isDraft: input.isDraft,
          scheduledFor: input.scheduledFor,
          audience: input.audience ?? 'public',
          originalPostId: input.originalPostId,
          groupId: input.groupId,
          communityId: input.communityId,
          likesCount: 0,
          commentsCount: 0,
          repostsCount: 0,
          viewsCount: 1,
          saveCount: 0,
          isPinned: false,
          likedByUids: [],
          repostedByUids: [],
          savedByUids: [],
          createdAt: now,
        };
        return {
          ...prev,
          posts: [newPost, ...prev.posts],
          users:
            input.isDraft || input.scheduledFor
              ? prev.users
              : prev.users.map((u) =>
                  u.uid === me.uid ? { ...u, postsCount: u.postsCount + 1 } : u
                ),
        };
      });

      if (input.isDraft) toast('Saved to Drafts');
      else if (input.scheduledFor) toast('Post scheduled');
      else toast('Post published');
    },
    [toast]
  );

  const publishDraft = useCallback(
    (postId: string) => {
      setState((prev) => ({
        ...prev,
        posts: prev.posts.map((p) =>
          p.id === postId
            ? { ...p, isDraft: false, scheduledFor: undefined, createdAt: new Date().toISOString() }
            : p
        ),
      }));
      toast('Draft published to feed');
    },
    [toast]
  );

  const deletePost = useCallback(
    (postId: string) => {
      setState((prev) => ({
        ...prev,
        posts: prev.posts.filter((p) => p.id !== postId),
      }));
      if (activePostId === postId) setActivePostId(null);
      toast('Post deleted');
    },
    [activePostId, toast]
  );

  const togglePinPost = useCallback(
    (postId: string) => {
      setState((prev) => ({
        ...prev,
        posts: prev.posts.map((p) => (p.id === postId ? { ...p, isPinned: !p.isPinned } : p)),
      }));
      toast('Updated pinned status');
    },
    [toast]
  );

  const toggleLikePost = useCallback((postId: string) => {
    setState((prev) => ({
      ...prev,
      posts: prev.posts.map((p) => {
        if (p.id !== postId) return p;
        const liked = p.likedByUids.includes(prev.currentUserId);
        return {
          ...p,
          likedByUids: liked
            ? p.likedByUids.filter((id) => id !== prev.currentUserId)
            : [...p.likedByUids, prev.currentUserId],
          likesCount: liked ? Math.max(0, p.likesCount - 1) : p.likesCount + 1,
        };
      }),
    }));
  }, []);

  const toggleRepost = useCallback(
    (postId: string) => {
      setState((prev) => ({
        ...prev,
        posts: prev.posts.map((p) => {
          if (p.id !== postId) return p;
          const reposted = p.repostedByUids.includes(prev.currentUserId);
          toast(reposted ? 'Repost removed' : 'Reposted to your profile');
          return {
            ...p,
            repostedByUids: reposted
              ? p.repostedByUids.filter((id) => id !== prev.currentUserId)
              : [...p.repostedByUids, prev.currentUserId],
            repostsCount: reposted ? Math.max(0, p.repostsCount - 1) : p.repostsCount + 1,
          };
        }),
      }));
    },
    [toast]
  );

  const toggleSavePost = useCallback(
    (postId: string) => {
      setState((prev) => ({
        ...prev,
        posts: prev.posts.map((p) => {
          if (p.id !== postId) return p;
          const saved = p.savedByUids.includes(prev.currentUserId);
          toast(saved ? 'Removed from Bookmarks' : 'Saved to Bookmarks');
          return {
            ...p,
            savedByUids: saved
              ? p.savedByUids.filter((id) => id !== prev.currentUserId)
              : [...p.savedByUids, prev.currentUserId],
            saveCount: saved ? Math.max(0, p.saveCount - 1) : p.saveCount + 1,
          };
        }),
      }));
    },
    [toast]
  );

  const votePoll = useCallback((postId: string, optionId: string) => {
    setState((prev) => ({
      ...prev,
      posts: prev.posts.map((p) => {
        if (p.id !== postId || !p.poll) return p;
        const alreadyOption = p.poll.options.find((o) => o.voterUids.includes(prev.currentUserId));
        if (alreadyOption?.id === optionId) return p;
        return {
          ...p,
          poll: {
            ...p.poll,
            options: p.poll.options.map((opt) => {
              let votes = opt.votes;
              let voterUids = opt.voterUids.filter((id) => id !== prev.currentUserId);
              if (alreadyOption?.id === opt.id) votes = Math.max(0, votes - 1);
              if (opt.id === optionId) {
                votes += 1;
                voterUids = [...voterUids, prev.currentUserId];
              }
              return { ...opt, votes, voterUids };
            }),
          },
        };
      }),
    }));
  }, []);

  const addComment = useCallback(
    (postId: string, content: string, parentCommentId?: string) => {
      if (!content.trim()) return;
      setState((prev) => {
        const me = prev.users.find((u) => u.uid === prev.currentUserId) ?? prev.users[0];
        const newComment: PostComment = {
          id: uidGen('c'),
          postId,
          authorUid: me.uid,
          authorName: me.displayName,
          authorUsername: me.username,
          authorAvatarColor: me.avatarColor,
          authorVerified: me.isVerified,
          content: content.trim(),
          likesCount: 0,
          likedByUids: [],
          parentCommentId,
          createdAt: new Date().toISOString(),
        };
        return {
          ...prev,
          comments: [...prev.comments, newComment],
          posts: prev.posts.map((p) =>
            p.id === postId ? { ...p, commentsCount: p.commentsCount + 1 } : p
          ),
        };
      });
      toast('Comment added');
    },
    [toast]
  );

  const toggleLikeComment = useCallback((commentId: string) => {
    setState((prev) => ({
      ...prev,
      comments: prev.comments.map((c) => {
        if (c.id !== commentId) return c;
        const liked = c.likedByUids.includes(prev.currentUserId);
        return {
          ...c,
          likedByUids: liked
            ? c.likedByUids.filter((id) => id !== prev.currentUserId)
            : [...c.likedByUids, prev.currentUserId],
          likesCount: liked ? Math.max(0, c.likesCount - 1) : c.likesCount + 1,
        };
      }),
    }));
  }, []);

  // Stories
  const createStory = useCallback(
    (caption: string, audience: 'everyone' | 'close_friends', bgGradient: string) => {
      setState((prev) => {
        const me = prev.users.find((u) => u.uid === prev.currentUserId) ?? prev.users[0];
        const newStory: StoryModel = {
          id: uidGen('st'),
          authorUid: me.uid,
          authorUsername: me.username,
          authorDisplayName: me.displayName,
          authorAvatarColor: me.avatarColor,
          bgGradient,
          caption: caption.trim(),
          audience,
          viewerUids: [],
          createdAt: new Date().toISOString(),
          expiresAt: new Date(Date.now() + 24 * 3_600_000).toISOString(),
        };
        return { ...prev, stories: [newStory, ...prev.stories] };
      });
      toast('Story shared for 24h');
    },
    [toast]
  );

  const markStoryViewed = useCallback((storyId: string) => {
    setState((prev) => ({
      ...prev,
      stories: prev.stories.map((s) =>
        s.id === storyId ? { ...s, isViewed: true } : s
      ),
    }));
  }, []);

  // Reels
  const toggleLikeReel = useCallback((reelId: string) => {
    setState((prev) => ({
      ...prev,
      reels: prev.reels.map((r) =>
        r.id === reelId
          ? { ...r, isLiked: !r.isLiked, likes: r.isLiked ? Math.max(0, r.likes - 1) : r.likes + 1 }
          : r
      ),
    }));
  }, []);

  const toggleSaveReel = useCallback(
    (reelId: string) => {
      setState((prev) => ({
        ...prev,
        reels: prev.reels.map((r) => {
          if (r.id !== reelId) return r;
          toast(r.isSaved ? 'Reel removed from Saved' : 'Reel saved');
          return { ...r, isSaved: !r.isSaved, saves: r.isSaved ? Math.max(0, r.saves - 1) : r.saves + 1 };
        }),
      }));
    },
    [toast]
  );

  const createReel = useCallback(
    (caption: string, musicName: string, musicArtist: string, bgGradient: string) => {
      setState((prev) => {
        const me = prev.users.find((u) => u.uid === prev.currentUserId) ?? prev.users[0];
        const reel: ReelModel = {
          id: uidGen('r'),
          creatorId: me.uid,
          creatorName: me.displayName,
          creatorUsername: me.username,
          creatorAvatarColor: me.avatarColor,
          creatorVerified: me.isVerified,
          bgGradient,
          caption: caption.trim(),
          hashtags: extractHashtags(caption),
          musicName: musicName.trim() || 'Original Audio',
          musicArtist: musicArtist.trim() || me.displayName,
          duration: 30,
          views: 1,
          likes: 0,
          comments: 0,
          shares: 0,
          saves: 0,
          isLiked: false,
          isSaved: false,
          createdAt: new Date().toISOString(),
        };
        return { ...prev, reels: [reel, ...prev.reels] };
      });
      toast('Reel published');
    },
    [toast]
  );

  // Live
  const startLiveStream: PostgramContextValue['startLiveStream'] = useCallback(
    (input) => {
      const stream: LiveStreamModel = {
        id: uidGen('live'),
        hostUid: currentUser.uid,
        hostUsername: currentUser.username,
        hostDisplayName: currentUser.displayName,
        hostAvatarColor: currentUser.avatarColor,
        title: input.title.trim(),
        description: input.description.trim(),
        category: input.category,
        bgGradient: 'linear-gradient(135deg, #2b0b6b 0%, #6425ed 55%, #151426 100%)',
        viewerCount: 1,
        peakViewers: 1,
        status: 'live',
        startedAt: new Date().toISOString(),
        allowGifts: input.allowGifts,
        allowComments: true,
        visualEffectId: 'original',
        messages: [
          {
            id: uidGen('lm'),
            senderName: 'Postgram',
            senderColor: '#6425ED',
            text: 'You are now live! Invite guests or respond to chat below.',
            timestamp: new Date().toISOString(),
          },
        ],
      };
      setState((prev) => ({
        ...prev,
        liveStreams: [stream, ...prev.liveStreams],
      }));
      setActiveLiveId(stream.id);
      toast('Broadcast started');
      return stream;
    },
    [currentUser, toast]
  );

  const endLiveStream = useCallback(
    (liveId: string) => {
      setState((prev) => ({
        ...prev,
        liveStreams: prev.liveStreams.map((s) =>
          s.id === liveId ? { ...s, status: 'ended', viewerCount: 0 } : s
        ),
      }));
      setActiveLiveId(null);
      toast('Live stream ended');
    },
    [toast]
  );

  const sendLiveChat = useCallback((liveId: string, text: string) => {
    if (!text.trim()) return;
    setState((prev) => {
      const me = prev.users.find((u) => u.uid === prev.currentUserId) ?? prev.users[0];
      return {
        ...prev,
        liveStreams: prev.liveStreams.map((s) =>
          s.id === liveId
            ? {
                ...s,
                messages: [
                  ...s.messages,
                  {
                    id: uidGen('lm'),
                    senderName: me.displayName,
                    senderColor: me.avatarColor,
                    text: text.trim(),
                    timestamp: new Date().toISOString(),
                  },
                ],
              }
            : s
        ),
      };
    });
  }, []);

  const sendLiveGift = useCallback((liveId: string, gift: LiveGiftOption) => {
    setState((prev) => {
      const me = prev.users.find((u) => u.uid === prev.currentUserId) ?? prev.users[0];
      return {
        ...prev,
        liveStreams: prev.liveStreams.map((s) =>
          s.id === liveId
            ? {
                ...s,
                messages: [
                  ...s.messages,
                  {
                    id: uidGen('lm'),
                    senderName: me.displayName,
                    senderColor: me.avatarColor,
                    text: `sent ${gift.name} (${gift.points} pts)`,
                    isGift: true,
                    giftEmoji: gift.emoji,
                    giftName: gift.name,
                    timestamp: new Date().toISOString(),
                  },
                ],
              }
            : s
        ),
      };
    });
  }, []);

  const setLiveEffect = useCallback((liveId: string, effect: LiveStreamModel['visualEffectId']) => {
    setState((prev) => ({
      ...prev,
      liveStreams: prev.liveStreams.map((s) =>
        s.id === liveId ? { ...s, visualEffectId: effect } : s
      ),
    }));
  }, []);

  // Messaging
  const startConversation = useCallback(
    (targetUid: string): ConversationModel => {
      const existing = state.conversations.find((c) => c.participantUid === targetUid);
      if (existing) {
        setActiveConversationId(existing.id);
        setRoute('messages');
        return existing;
      }
      const target = state.users.find((u) => u.uid === targetUid) ?? state.users[1];
      const newConv: ConversationModel = {
        id: uidGen('conv'),
        participantUid: target.uid,
        participantName: target.displayName,
        participantUsername: target.username,
        participantAvatarColor: target.avatarColor,
        participantVerified: target.isVerified,
        isOnline: true,
        lastMessage: 'Start a conversation',
        lastMessageTime: new Date().toISOString(),
        unreadCount: 0,
        disappearingTimer: 'off',
      };
      setState((prev) => ({
        ...prev,
        conversations: [newConv, ...prev.conversations],
        messages: { ...prev.messages, [newConv.id]: [] },
      }));
      setActiveConversationId(newConv.id);
      setRoute('messages');
      return newConv;
    },
    [state.conversations, state.users]
  );

  const markConversationRead = useCallback((conversationId: string) => {
    setState((prev) => ({
      ...prev,
      conversations: prev.conversations.map((c) =>
        c.id === conversationId ? { ...c, unreadCount: 0 } : c
      ),
    }));
  }, []);

  const sendMessage = useCallback(
    (
      conversationId: string,
      content: string,
      type: ChatMessage['type'] = 'text',
      replyToText?: string,
      voiceDurationSec?: number
    ) => {
      if (!content.trim() && type === 'text') return;
      const now = new Date().toISOString();
      setState((prev) => {
        const msg: ChatMessage = {
          id: uidGen('m'),
          conversationId,
          senderUid: prev.currentUserId,
          content: content.trim() || (type === 'audio' ? 'Voice note' : ''),
          type,
          voiceDurationSec,
          replyToText,
          reactions: {},
          readByUids: [prev.currentUserId],
          createdAt: now,
        };
        const preview = type === 'audio' ? `Voice note · 0:${String(voiceDurationSec ?? 12).padStart(2, '0')}` : msg.content;
        return {
          ...prev,
          messages: {
            ...prev.messages,
            [conversationId]: [...(prev.messages[conversationId] ?? []), msg],
          },
          conversations: prev.conversations.map((c) =>
            c.id === conversationId
              ? { ...c, lastMessage: preview, lastMessageTime: now, unreadCount: 0 }
              : c
          ),
        };
      });
    },
    []
  );

  const reactMessage = useCallback((conversationId: string, messageId: string, emoji: string) => {
    setState((prev) => ({
      ...prev,
      messages: {
        ...prev.messages,
        [conversationId]: (prev.messages[conversationId] ?? []).map((m) => {
          if (m.id !== messageId) return m;
          const next = { ...m.reactions };
          if (next[prev.currentUserId] === emoji) delete next[prev.currentUserId];
          else next[prev.currentUserId] = emoji;
          return { ...m, reactions: next };
        }),
      },
    }));
  }, []);

  const deleteMessage = useCallback((conversationId: string, messageId: string) => {
    setState((prev) => ({
      ...prev,
      messages: {
        ...prev.messages,
        [conversationId]: (prev.messages[conversationId] ?? []).map((m) =>
          m.id === messageId ? { ...m, isDeleted: true, content: 'This message was deleted' } : m
        ),
      },
    }));
  }, []);

  const toggleDisappearing = useCallback(
    (conversationId: string) => {
      const order: Array<'off' | '24h' | '7d'> = ['off', '24h', '7d'];
      setState((prev) => ({
        ...prev,
        conversations: prev.conversations.map((c) => {
          if (c.id !== conversationId) return c;
          const next = order[(order.indexOf(c.disappearingTimer ?? 'off') + 1) % order.length];
          toast(`Disappearing messages: ${next === 'off' ? 'Off' : next}`);
          return { ...c, disappearingTimer: next };
        }),
      }));
    },
    [toast]
  );

  // Notifications
  const markAllNotificationsRead = useCallback(() => {
    setState((prev) => ({
      ...prev,
      notifications: prev.notifications.map((n) => ({ ...n, isRead: true })),
    }));
    toast('All notifications marked read');
  }, [toast]);

  const markNotificationRead = useCallback((id: string) => {
    setState((prev) => ({
      ...prev,
      notifications: prev.notifications.map((n) => (n.id === id ? { ...n, isRead: true } : n)),
    }));
  }, []);

  // Bookmarks / Collections
  const createCollection = useCallback(
    (name: string) => {
      if (!name.trim()) return;
      setState((prev) => ({
        ...prev,
        collections: [...prev.collections, { id: uidGen('col'), name: name.trim(), postIds: [] }],
      }));
      toast(`Collection "${name.trim()}" created`);
    },
    [toast]
  );

  const togglePostInCollection = useCallback((collectionId: string, postId: string) => {
    setState((prev) => ({
      ...prev,
      collections: prev.collections.map((col) => {
        if (col.id !== collectionId) return col;
        const exists = col.postIds.includes(postId);
        return {
          ...col,
          postIds: exists ? col.postIds.filter((id) => id !== postId) : [...col.postIds, postId],
        };
      }),
    }));
  }, []);

  // Groups / Channels / Communities
  const toggleJoinGroup = useCallback(
    (groupId: string) => {
      setState((prev) => ({
        ...prev,
        groups: prev.groups.map((g) => {
          if (g.id !== groupId) return g;
          const isMember = g.memberUids.includes(prev.currentUserId);
          const isReq = g.requestedUids.includes(prev.currentUserId);
          if (isMember) {
            toast(`Left ${g.name}`);
            return { ...g, memberUids: g.memberUids.filter((id) => id !== prev.currentUserId) };
          }
          if (isReq) {
            toast('Join request cancelled');
            return { ...g, requestedUids: g.requestedUids.filter((id) => id !== prev.currentUserId) };
          }
          if (g.memberApproval || g.joinPolicy === 'closed') {
            toast(`Request sent to join ${g.name}`);
            return { ...g, requestedUids: [...g.requestedUids, prev.currentUserId] };
          }
          toast(`Joined ${g.name}`);
          return { ...g, memberUids: [...g.memberUids, prev.currentUserId] };
        }),
      }));
    },
    [toast]
  );

  const createGroup = useCallback(
    (name: string, description: string, category: string, privacy: 'Public' | 'Private', memberApproval: boolean) => {
      setState((prev) => ({
        ...prev,
        groups: [
          {
            id: uidGen('g'),
            name: name.trim(),
            description: description.trim(),
            category,
            privacy,
            joinPolicy: privacy === 'Private' ? 'closed' : 'open',
            memberApproval,
            ownerUid: prev.currentUserId,
            memberUids: [prev.currentUserId],
            requestedUids: [],
            lastMessage: 'Group created',
            accentColor: prev.settings.accentColor,
            createdAt: new Date().toISOString(),
          },
          ...prev.groups,
        ],
      }));
      toast(`Group "${name.trim()}" created`);
    },
    [toast]
  );

  const toggleSubscribeChannel = useCallback(
    (channelId: string) => {
      setState((prev) => ({
        ...prev,
        channels: prev.channels.map((ch) => {
          if (ch.id !== channelId) return ch;
          const next = !ch.isSubscribed;
          toast(next ? `Subscribed to ${ch.name}` : `Unsubscribed from ${ch.name}`);
          return {
            ...ch,
            isSubscribed: next,
            subscribersCount: next ? ch.subscribersCount + 1 : Math.max(0, ch.subscribersCount - 1),
          };
        }),
      }));
    },
    [toast]
  );

  const createChannel = useCallback(
    (name: string, channelUsername: string, description: string, category: string) => {
      setState((prev) => ({
        ...prev,
        channels: [
          {
            id: uidGen('ch'),
            name: name.trim(),
            channelUsername: channelUsername.trim().toLowerCase().replace(/^@/, '') || 'new_channel',
            description: description.trim(),
            category,
            ownerUid: prev.currentUserId,
            subscribersCount: 1,
            isSubscribed: true,
            isPrivate: false,
            accentColor: prev.settings.accentColor,
            latestBroadcast: 'Welcome to the channel!',
            createdAt: new Date().toISOString(),
          },
          ...prev.channels,
        ],
      }));
      toast(`Channel "${name.trim()}" created`);
    },
    [toast]
  );

  const toggleJoinCommunity = useCallback(
    (communityId: string) => {
      setState((prev) => ({
        ...prev,
        communities: prev.communities.map((c) => {
          if (c.id !== communityId) return c;
          const isMember = c.memberUids.includes(prev.currentUserId);
          toast(isMember ? `Left ${c.name}` : `Joined ${c.name}`);
          return {
            ...c,
            memberUids: isMember
              ? c.memberUids.filter((id) => id !== prev.currentUserId)
              : [...c.memberUids, prev.currentUserId],
          };
        }),
      }));
    },
    [toast]
  );

  const createCommunity = useCallback(
    (name: string, description: string, topics: string[]) => {
      setState((prev) => ({
        ...prev,
        communities: [
          {
            id: uidGen('com'),
            name: name.trim(),
            description: description.trim(),
            topics: topics.length ? topics : ['General'],
            isPrivate: false,
            ownerUid: prev.currentUserId,
            memberUids: [prev.currentUserId],
            rules: ['Be respectful and share constructive ideas.'],
            accentColor: prev.settings.accentColor,
            createdAt: new Date().toISOString(),
          },
          ...prev.communities,
        ],
      }));
      toast(`Community "${name.trim()}" created`);
    },
    [toast]
  );

  // Shop
  const addToCart = useCallback(
    (productId: string) => {
      setState((prev) => {
        const exists = prev.cart.find((i) => i.productId === productId);
        return {
          ...prev,
          cart: exists
            ? prev.cart.map((i) => (i.productId === productId ? { ...i, quantity: i.quantity + 1 } : i))
            : [...prev.cart, { productId, quantity: 1 }],
        };
      });
      toast('Added to cart');
    },
    [toast]
  );

  const updateCartQty = useCallback((productId: string, delta: number) => {
    setState((prev) => ({
      ...prev,
      cart: prev.cart
        .map((i) => (i.productId === productId ? { ...i, quantity: i.quantity + delta } : i))
        .filter((i) => i.quantity > 0),
    }));
  }, []);

  const checkoutCart = useCallback(() => {
    setState((prev) => {
      if (prev.cart.length === 0) return prev;
      const items = prev.cart
        .map((c) => {
          const p = prev.products.find((prod) => prod.id === c.productId);
          return p ? { title: p.title, price: p.price, quantity: c.quantity } : null;
        })
        .filter(Boolean) as { title: string; price: number; quantity: number }[];
      const total = items.reduce((sum, i) => sum + i.price * i.quantity, 0);
      const order: ShopOrder = {
        id: `ord_${Math.floor(1000 + Math.random() * 9000)}`,
        items,
        total,
        status: 'processing',
        createdAt: new Date().toISOString(),
      };
      return {
        ...prev,
        cart: [],
        orders: [order, ...prev.orders],
      };
    });
    toast('Order placed (demo checkout)');
  }, [toast]);

  const createProduct: PostgramContextValue['createProduct'] = useCallback(
    (input) => {
      setState((prev) => {
        const me = prev.users.find((u) => u.uid === prev.currentUserId) ?? prev.users[0];
        const prod: ShopProduct = {
          id: uidGen('prod'),
          shopId: `shop_${me.uid}`,
          shopName: `${me.displayName} Store`,
          shopHandle: `@${me.username}`,
          shopType: input.shopType,
          title: input.title.trim(),
          description: input.description.trim(),
          category: input.category,
          price: input.price,
          rating: 5.0,
          ratingCount: 1,
          bgGradient: 'linear-gradient(135deg, #2b0b6b, #6425ed)',
          inStock: true,
          createdAt: new Date().toISOString(),
        };
        return { ...prev, products: [prod, ...prev.products] };
      });
      toast('Product listing published');
    },
    [toast]
  );

  // Search & Settings
  const addRecentSearch = useCallback((query: string) => {
    const q = query.trim();
    if (!q) return;
    setState((prev) => ({
      ...prev,
      recentSearches: [q, ...prev.recentSearches.filter((r) => r.toLowerCase() !== q.toLowerCase())].slice(0, 8),
    }));
  }, []);

  const clearRecentSearches = useCallback(() => {
    setState((prev) => ({ ...prev, recentSearches: [] }));
  }, []);

  const updateSettings = useCallback((patch: Partial<AppSettings>) => {
    setState((prev) => ({
      ...prev,
      settings: { ...prev.settings, ...patch },
    }));
  }, []);

  const cycleTheme = useCallback(() => {
    const order: ThemeMode[] = ['light', 'dark', 'oled'];
    setState((prev) => {
      const next = order[(order.indexOf(prev.settings.theme) + 1) % order.length];
      toast(`Theme: ${next.toUpperCase()}`);
      return { ...prev, settings: { ...prev.settings, theme: next } };
    });
  }, [toast]);

  const resetDemoData = useCallback(() => {
    localStorage.removeItem(STORAGE_KEY);
    setState(defaultPersistedState);
    setRoute('home');
    toast('Demo data restored');
  }, [toast]);

  const unreadNotificationsCount = useMemo(
    () => state.notifications.filter((n) => !n.isRead).length,
    [state.notifications]
  );

  const unreadMessagesCount = useMemo(
    () => state.conversations.reduce((sum, c) => sum + c.unreadCount, 0),
    [state.conversations]
  );

  const cartCount = useMemo(
    () => state.cart.reduce((sum, i) => sum + i.quantity, 0),
    [state.cart]
  );

  const value: PostgramContextValue = {
    ...state,
    currentUser,
    trending: INITIAL_TRENDING,
    route,
    activeHashtag,
    activeProfileUid,
    activePostId,
    activeConversationId,
    activeLiveId,
    activeStoryId,
    showComposer,
    quotePostTarget,
    toasts,
    unreadNotificationsCount,
    unreadMessagesCount,
    cartCount,
    navigate,
    setActivePostId,
    setActiveConversationId,
    setActiveLiveId,
    setActiveStoryId,
    openComposer,
    closeComposer,
    toast,
    signIn,
    signOut,
    updateProfile,
    toggleFollow,
    toggleCloseFriend,
    createPost,
    publishDraft,
    deletePost,
    togglePinPost,
    toggleLikePost,
    toggleRepost,
    toggleSavePost,
    votePoll,
    addComment,
    toggleLikeComment,
    createStory,
    markStoryViewed,
    toggleLikeReel,
    toggleSaveReel,
    createReel,
    startLiveStream,
    endLiveStream,
    sendLiveChat,
    sendLiveGift,
    setLiveEffect,
    startConversation,
    markConversationRead,
    sendMessage,
    reactMessage,
    deleteMessage,
    toggleDisappearing,
    markAllNotificationsRead,
    markNotificationRead,
    createCollection,
    togglePostInCollection,
    toggleJoinGroup,
    createGroup,
    toggleSubscribeChannel,
    createChannel,
    toggleJoinCommunity,
    createCommunity,
    addToCart,
    updateCartQty,
    checkoutCart,
    createProduct,
    addRecentSearch,
    clearRecentSearches,
    updateSettings,
    cycleTheme,
    resetDemoData,
  };

  return <PostgramContext.Provider value={value}>{children}</PostgramContext.Provider>;
};

export function usePostgram() {
  const ctx = useContext(PostgramContext);
  if (!ctx) throw new Error('usePostgram must be used within PostgramProvider');
  return ctx;
}
