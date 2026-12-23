import React, { useState } from 'react';
import { Bookmark, Clapperboard, FolderPlus, Layers } from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { FeedPostCard } from '../components/feed/FeedPostCard';
import { Modal } from '../components/ui/Modal';

export const BookmarksPage: React.FC = () => {
  const { posts, reels, currentUser, collections, createCollection, navigate } = usePostgram();
  const [tab, setTab] = useState<'posts' | 'reels' | 'collections'>('posts');
  const [showNew, setShowNew] = useState(false);
  const [colName, setColName] = useState('');

  const savedPosts = posts.filter((p) => p.savedByUids.includes(currentUser.uid));
  const savedReels = reels.filter((r) => r.isSaved);

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!colName.trim()) return;
    createCollection(colName);
    setColName('');
    setShowNew(false);
  };

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Bookmarks</h1>
          <p className="font-mono-num text-xs text-[var(--pg-text-muted)]">
            {savedPosts.length} saved posts · {savedReels.length} reels
          </p>
        </div>
        <button
          type="button"
          onClick={() => setShowNew(true)}
          className="inline-flex items-center gap-1.5 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-3.5 py-2 text-xs font-semibold hover:bg-[var(--pg-hover)]"
        >
          <FolderPlus className="h-4 w-4 text-[var(--pg-brand)]" /> New Collection
        </button>
      </div>

      <div className="flex gap-1 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {[
          { id: 'posts' as const, label: 'Saved Posts', icon: Bookmark },
          { id: 'reels' as const, label: 'Saved Reels', icon: Clapperboard },
          { id: 'collections' as const, label: 'Collections', icon: Layers },
        ].map((item) => {
          const Icon = item.icon;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setTab(item.id)}
              className={`flex flex-1 items-center justify-center gap-1.5 rounded-lg py-2 text-xs font-semibold ${
                tab === item.id
                  ? 'bg-[var(--pg-brand)] text-white'
                  : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]'
              }`}
            >
              <Icon className="h-3.5 w-3.5" /> {item.label}
            </button>
          );
        })}
      </div>

      {tab === 'posts' &&
        (savedPosts.length === 0 ? (
          <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
            No bookmarked posts yet. Tap the bookmark icon on any post to save it here.
          </div>
        ) : (
          <div className="space-y-3.5">
            {savedPosts.map((p) => (
              <FeedPostCard key={p.id} post={p} />
            ))}
          </div>
        ))}

      {tab === 'reels' &&
        (savedReels.length === 0 ? (
          <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
            No saved reels yet.
          </div>
        ) : (
          <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
            {savedReels.map((r) => (
              <button
                key={r.id}
                type="button"
                onClick={() => navigate('reels')}
                className="relative aspect-[9/14] overflow-hidden rounded-xl border border-[var(--pg-border)] text-left text-white"
                style={{ background: r.bgGradient }}
              >
                {r.mediaUrl && (
                  <img src={r.mediaUrl} alt={r.caption} className="h-full w-full object-cover" />
                )}
                <div className="absolute inset-0 bg-gradient-to-t from-black/75 via-transparent to-transparent" />
                <div className="absolute bottom-2.5 left-2.5 right-2.5">
                  <div className="truncate text-xs font-bold">{r.creatorName}</div>
                  <div className="line-clamp-2 text-[11px] text-white/80">{r.caption}</div>
                </div>
              </button>
            ))}
          </div>
        ))}

      {tab === 'collections' && (
        <div className="grid gap-3 sm:grid-cols-2">
          {collections.map((col) => (
            <div
              key={col.id}
              className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4"
            >
              <div className="flex items-center justify-between">
                <h3 className="font-bold">{col.name}</h3>
                <span className="font-mono-num text-xs text-[var(--pg-text-muted)]">
                  {col.postIds.length} items
                </span>
              </div>
              <p className="mt-1 text-xs text-[var(--pg-text-secondary)]">
                Curated personal bookmark folder
              </p>
            </div>
          ))}
        </div>
      )}

      <Modal open={showNew} onClose={() => setShowNew(false)} title="New Collection" maxWidth="max-w-sm">
        <form onSubmit={handleCreate} className="space-y-4 p-5">
          <input
            type="text"
            value={colName}
            onChange={(e) => setColName(e.target.value)}
            placeholder="Collection name"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <button
            type="submit"
            disabled={!colName.trim()}
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            Create Collection
          </button>
        </form>
      </Modal>
    </div>
  );
};
