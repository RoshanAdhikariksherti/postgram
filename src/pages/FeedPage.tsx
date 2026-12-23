import React, { useMemo, useState } from 'react';
import { BarChart3, ImagePlus, Podcast, Users } from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import type { FeedTab } from '../types/postgram';
import { Avatar } from '../components/ui/Avatar';
import { FeedPostCard } from '../components/feed/FeedPostCard';
import { StoryRail } from '../components/feed/StoryRail';
import { formatCount } from '../lib/utils';

const FEED_TABS: Array<{ id: FeedTab; label: string }> = [
  { id: 'forYou', label: 'For You' },
  { id: 'following', label: 'Following' },
  { id: 'trending', label: 'Trending' },
  { id: 'polls', label: 'Polls' },
  { id: 'channels', label: 'Channels' },
  { id: 'latest', label: 'Latest' },
];

export const FeedPage: React.FC = () => {
  const {
    posts,
    followingUids,
    currentUser,
    channels,
    toggleSubscribeChannel,
    openComposer,
  } = usePostgram();

  const [tab, setTab] = useState<FeedTab>('forYou');

  const visiblePosts = useMemo(() => {
    const published = posts.filter((p) => !p.isDraft && !p.scheduledFor);
    if (tab === 'following') {
      return published.filter(
        (p) => followingUids.includes(p.authorUid) || p.authorUid === currentUser.uid
      );
    }
    if (tab === 'trending') {
      return [...published].sort(
        (a, b) => b.likesCount + b.repostsCount * 2 - (a.likesCount + a.repostsCount * 2)
      );
    }
    if (tab === 'polls') {
      return published.filter((p) => Boolean(p.poll));
    }
    if (tab === 'latest') {
      return [...published].sort(
        (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
      );
    }
    return published;
  }, [posts, tab, followingUids, currentUser.uid]);

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      {/* Desktop Page Title */}
      <div className="hidden items-center justify-between sm:flex">
        <h1 className="text-xl font-extrabold tracking-tight">Home</h1>
        <span className="font-mono-num text-xs text-[var(--pg-text-muted)]">
          {visiblePosts.length} posts
        </span>
      </div>

      {/* Story Rail */}
      <StoryRail />

      {/* Feed Tabs */}
      <div className="pg-scrollbar-hide flex items-center gap-1 overflow-x-auto rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {FEED_TABS.map((item) => {
          const active = tab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setTab(item.id)}
              className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold transition-colors whitespace-nowrap ${
                active
                  ? 'bg-[var(--pg-brand)] text-white shadow-sm'
                  : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)] hover:text-[var(--pg-text)]'
              }`}
            >
              {item.label}
            </button>
          );
        })}
      </div>

      {/* Quick Inline Composer Prompt */}
      {tab !== 'channels' && (
        <div className="flex items-center gap-3 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-4 py-3">
          <Avatar name={currentUser.displayName} color={currentUser.avatarColor} size="sm" />
          <button
            type="button"
            onClick={() => openComposer(null)}
            className="flex-1 rounded-full bg-[var(--pg-surface-alt)] px-4 py-2 text-left text-sm text-[var(--pg-text-muted)] transition-colors hover:bg-[var(--pg-hover)]"
          >
            What's on your mind, {currentUser.displayName.split(' ')[0]}?
          </button>
          <button
            type="button"
            onClick={() => openComposer(null)}
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg text-[var(--pg-brand)] hover:bg-[var(--pg-brand-soft)]"
            aria-label="Add image"
          >
            <ImagePlus className="h-4.5 w-4.5" />
          </button>
          <button
            type="button"
            onClick={() => openComposer(null)}
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg text-[var(--pg-brand)] hover:bg-[var(--pg-brand-soft)]"
            aria-label="Add poll"
          >
            <BarChart3 className="h-4.5 w-4.5" />
          </button>
        </div>
      )}

      {/* Content */}
      {tab === 'channels' ? (
        <div className="space-y-3">
          {channels.map((ch) => (
            <div
              key={ch.id}
              className="flex items-start gap-3.5 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4"
            >
              <div
                className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl text-white"
                style={{ backgroundColor: ch.accentColor }}
              >
                <Podcast className="h-6 w-6" />
              </div>
              <div className="min-w-0 flex-1">
                <div className="flex items-center justify-between gap-2">
                  <div>
                    <div className="font-bold">{ch.name}</div>
                    <div className="text-xs text-[var(--pg-text-muted)]">
                      @{ch.channelUsername} · {ch.category} ·{' '}
                      <span className="font-mono-num">
                        {formatCount(ch.subscribersCount)} subscribers
                      </span>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => toggleSubscribeChannel(ch.id)}
                    className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold ${
                      ch.isSubscribed
                        ? 'border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]'
                        : 'bg-[var(--pg-brand)] text-white hover:bg-[var(--pg-brand-hover)]'
                    }`}
                  >
                    {ch.isSubscribed ? 'Subscribed' : 'Subscribe'}
                  </button>
                </div>
                <p className="mt-2 text-sm text-[var(--pg-text-secondary)]">{ch.latestBroadcast}</p>
              </div>
            </div>
          ))}
        </div>
      ) : visiblePosts.length === 0 ? (
        <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-6 py-12 text-center">
          <Users className="mx-auto mb-3 h-8 w-8 text-[var(--pg-text-muted)]" />
          <p className="font-bold">No posts in this feed yet</p>
          <p className="mt-1 text-sm text-[var(--pg-text-secondary)]">
            Follow more creators or publish a new post to fill your timeline.
          </p>
        </div>
      ) : (
        <div className="space-y-3.5">
          {visiblePosts.map((post) => (
            <FeedPostCard key={post.id} post={post} />
          ))}
        </div>
      )}
    </div>
  );
};
