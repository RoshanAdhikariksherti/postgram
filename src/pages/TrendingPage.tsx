import React from 'react';
import { ArrowLeft, Hash, TrendingUp } from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { FeedPostCard } from '../components/feed/FeedPostCard';
import { formatCount } from '../lib/utils';

export const TrendingPage: React.FC = () => {
  const { trending, posts, activeHashtag, navigate } = usePostgram();

  if (activeHashtag) {
    const tagLower = activeHashtag.toLowerCase();
    const matched = posts.filter(
      (p) =>
        !p.isDraft &&
        !p.scheduledFor &&
        (p.hashtags.includes(tagLower) || p.content.toLowerCase().includes(`#${tagLower}`))
    );

    return (
      <div className="space-y-4 px-3 py-4 sm:px-0">
        <button
          type="button"
          onClick={() => navigate('trending', { hashtag: null })}
          className="inline-flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-sm font-semibold hover:bg-[var(--pg-hover)]"
        >
          <ArrowLeft className="h-4 w-4" /> All Trending
        </button>

        <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-5">
          <div className="flex items-center gap-3">
            <div className="pg-gradient flex h-12 w-12 items-center justify-center rounded-xl text-white">
              <Hash className="h-6 w-6" />
            </div>
            <div>
              <h1 className="text-xl font-extrabold">#{activeHashtag}</h1>
              <p className="font-mono-num text-xs text-[var(--pg-text-muted)]">
                {matched.length} recent {matched.length === 1 ? 'post' : 'posts'}
              </p>
            </div>
          </div>
        </div>

        {matched.length === 0 ? (
          <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
            No posts tagged #{activeHashtag} yet.
          </div>
        ) : (
          <div className="space-y-3.5">
            {matched.map((p) => (
              <FeedPostCard key={p.id} post={p} />
            ))}
          </div>
        )}
      </div>
    );
  }

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      <div>
        <h1 className="text-xl font-extrabold tracking-tight">Trending</h1>
        <p className="text-xs text-[var(--pg-text-muted)]">
          Topics and hashtags gaining momentum right now
        </p>
      </div>

      <div className="divide-y divide-[var(--pg-border)] overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)]">
        {trending.map((t, idx) => (
          <button
            key={t.id}
            type="button"
            onClick={() => navigate('trending', { hashtag: t.tag })}
            className="flex w-full items-center justify-between gap-4 p-4 text-left transition-colors hover:bg-[var(--pg-hover)]"
          >
            <div className="flex min-w-0 items-start gap-3.5">
              <span className="font-mono-num w-6 shrink-0 pt-0.5 text-sm font-bold text-[var(--pg-text-muted)]">
                {idx + 1}
              </span>
              <div className="min-w-0">
                <div className="text-xs text-[var(--pg-text-muted)]">
                  {t.category} · <span className="font-mono-num">{formatCount(t.postsCount)} posts</span>
                </div>
                <div className="text-base font-extrabold">#{t.tag}</div>
                <div className="mt-0.5 text-xs text-[var(--pg-text-secondary)]">{t.description}</div>
              </div>
            </div>
            <TrendingUp className="h-5 w-5 shrink-0 text-[var(--pg-brand)]" />
          </button>
        ))}
      </div>
    </div>
  );
};
