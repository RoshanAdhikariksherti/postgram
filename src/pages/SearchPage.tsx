import React, { useMemo, useState } from 'react';
import { Clock, Hash, Search, Trash2 } from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { Avatar } from '../components/ui/Avatar';
import { VerifiedBadge } from '../components/ui/VerifiedBadge';
import { FeedPostCard } from '../components/feed/FeedPostCard';

type SearchTab = 'all' | 'people' | 'posts' | 'hashtags';

export const SearchPage: React.FC = () => {
  const {
    users,
    posts,
    trending,
    followingUids,
    toggleFollow,
    recentSearches,
    addRecentSearch,
    clearRecentSearches,
    navigate,
  } = usePostgram();

  const [query, setQuery] = useState('');
  const [tab, setTab] = useState<SearchTab>('all');

  const q = query.trim().toLowerCase();

  const matchedUsers = useMemo(
    () =>
      users.filter(
        (u) =>
          !q ||
          u.displayName.toLowerCase().includes(q) ||
          u.username.toLowerCase().includes(q) ||
          (u.bio ?? '').toLowerCase().includes(q)
      ),
    [users, q]
  );

  const matchedPosts = useMemo(
    () =>
      posts.filter(
        (p) =>
          !p.isDraft &&
          !p.scheduledFor &&
          (!q ||
            p.content.toLowerCase().includes(q) ||
            p.authorDisplayName.toLowerCase().includes(q) ||
            p.hashtags.some((h) => h.includes(q.replace(/^#/, ''))))
      ),
    [posts, q]
  );

  const matchedTags = useMemo(
    () => trending.filter((t) => !q || t.tag.includes(q.replace(/^#/, '')) || t.description.toLowerCase().includes(q)),
    [trending, q]
  );

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (query.trim()) addRecentSearch(query);
  };

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      <h1 className="text-xl font-extrabold tracking-tight">Search</h1>

      <form onSubmit={handleSubmit} className="relative">
        <Search className="pointer-events-none absolute left-4 top-1/2 h-4.5 w-4.5 -translate-y-1/2 text-[var(--pg-text-muted)]" />
        <input
          type="text"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          placeholder="Search people, posts, #hashtags..."
          autoFocus
          className="w-full rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] py-3 pl-11 pr-4 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
        />
      </form>

      {/* Tabs */}
      <div className="flex gap-1 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {(['all', 'people', 'posts', 'hashtags'] as SearchTab[]).map((t) => (
          <button
            key={t}
            type="button"
            onClick={() => setTab(t)}
            className={`flex-1 rounded-lg py-1.5 text-xs font-semibold capitalize ${
              tab === t
                ? 'bg-[var(--pg-brand)] text-white'
                : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]'
            }`}
          >
            {t}
          </button>
        ))}
      </div>

      {/* Recent Searches */}
      {!q && recentSearches.length > 0 && (
        <section className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4">
          <div className="mb-2.5 flex items-center justify-between">
            <h2 className="text-xs font-bold text-[var(--pg-text-secondary)]">Recent Searches</h2>
            <button
              type="button"
              onClick={clearRecentSearches}
              className="inline-flex items-center gap-1 text-xs font-medium text-[var(--pg-text-muted)] hover:text-[#E5484D]"
            >
              <Trash2 className="h-3 w-3" /> Clear
            </button>
          </div>
          <div className="flex flex-wrap gap-2">
            {recentSearches.map((item) => (
              <button
                key={item}
                type="button"
                onClick={() => setQuery(item)}
                className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-1.5 text-xs font-medium hover:border-[var(--pg-brand)]"
              >
                <Clock className="h-3 w-3 text-[var(--pg-text-muted)]" /> {item}
              </button>
            ))}
          </div>
        </section>
      )}

      {/* People */}
      {(tab === 'all' || tab === 'people') && matchedUsers.length > 0 && (
        <section className="overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)]">
          <div className="border-b border-[var(--pg-border)] px-4 py-2.5 text-xs font-bold text-[var(--pg-text-secondary)]">
            People
          </div>
          <div className="divide-y divide-[var(--pg-border)]">
            {matchedUsers.slice(0, tab === 'all' ? 3 : 20).map((u) => {
              const isFollowing = followingUids.includes(u.uid);
              return (
                <div key={u.uid} className="flex items-center gap-3 p-3.5">
                  <Avatar
                    name={u.displayName}
                    color={u.avatarColor}
                    size="md"
                    onClick={() => navigate('profile', { profileUid: u.uid })}
                  />
                  <button
                    type="button"
                    onClick={() => navigate('profile', { profileUid: u.uid })}
                    className="min-w-0 flex-1 text-left"
                  >
                    <div className="flex items-center gap-1 font-bold text-sm">
                      <span className="truncate">{u.displayName}</span>
                      {u.isVerified && <VerifiedBadge className="h-3.5 w-3.5" />}
                    </div>
                    <div className="truncate text-xs text-[var(--pg-text-muted)]">@{u.username}</div>
                  </button>
                  <button
                    type="button"
                    onClick={() => toggleFollow(u.uid)}
                    className={`rounded-lg px-3 py-1.5 text-xs font-semibold ${
                      isFollowing
                        ? 'border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]'
                        : 'bg-[var(--pg-brand)] text-white'
                    }`}
                  >
                    {isFollowing ? 'Following' : 'Follow'}
                  </button>
                </div>
              );
            })}
          </div>
        </section>
      )}

      {/* Hashtags */}
      {(tab === 'all' || tab === 'hashtags') && matchedTags.length > 0 && (
        <section className="overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)]">
          <div className="border-b border-[var(--pg-border)] px-4 py-2.5 text-xs font-bold text-[var(--pg-text-secondary)]">
            Hashtags
          </div>
          <div className="divide-y divide-[var(--pg-border)]">
            {matchedTags.map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => navigate('trending', { hashtag: t.tag })}
                className="flex w-full items-center gap-3 p-3.5 text-left hover:bg-[var(--pg-hover)]"
              >
                <div className="flex h-9 w-9 items-center justify-center rounded-lg bg-[var(--pg-brand-soft)] text-[var(--pg-brand)]">
                  <Hash className="h-4 w-4" />
                </div>
                <div>
                  <div className="text-sm font-bold">#{t.tag}</div>
                  <div className="text-xs text-[var(--pg-text-muted)]">{t.description}</div>
                </div>
              </button>
            ))}
          </div>
        </section>
      )}

      {/* Posts */}
      {(tab === 'all' || tab === 'posts') && matchedPosts.length > 0 && (
        <div className="space-y-3.5">
          {matchedPosts.map((p) => (
            <FeedPostCard key={p.id} post={p} />
          ))}
        </div>
      )}
    </div>
  );
};
