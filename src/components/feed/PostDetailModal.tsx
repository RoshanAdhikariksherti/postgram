import React, { useState } from 'react';
import { Heart, Send } from 'lucide-react';
import { usePostgram } from '../../context/PostgramContext';
import { Avatar } from '../ui/Avatar';
import { VerifiedBadge } from '../ui/VerifiedBadge';
import { RichText } from '../ui/RichText';
import { Modal } from '../ui/Modal';
import { formatCount, formatRelativeTime } from '../../lib/utils';

export const PostDetailModal: React.FC = () => {
  const {
    posts,
    comments,
    activePostId,
    setActivePostId,
    currentUser,
    addComment,
    toggleLikeComment,
    toggleLikePost,
  } = usePostgram();

  const [text, setText] = useState('');
  const post = posts.find((p) => p.id === activePostId);
  if (!post) return null;

  const postComments = comments.filter((c) => c.postId === post.id);
  const isLiked = post.likedByUids.includes(currentUser.uid);

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!text.trim()) return;
    addComment(post.id, text);
    setText('');
  };

  return (
    <Modal open={Boolean(post)} onClose={() => setActivePostId(null)} title="Post & Comments" maxWidth="max-w-xl">
      <div className="p-5">
        <div className="flex items-start gap-3">
          <Avatar name={post.authorDisplayName} color={post.authorAvatarColor} size="md" />
          <div className="min-w-0 flex-1">
            <div className="flex items-center gap-1.5">
              <span className="font-bold">{post.authorDisplayName}</span>
              {post.authorIsVerified && <VerifiedBadge className="h-3.5 w-3.5" />}
              <span className="text-xs text-[var(--pg-text-muted)]">
                @{post.authorUsername} · {formatRelativeTime(post.createdAt)}
              </span>
            </div>
            <RichText text={post.content} className="mt-1.5 text-[15px]" />
          </div>
        </div>

        {post.mediaUrls[0] && (
          <img
            src={post.mediaUrls[0]}
            alt="Post"
            className="mt-3 max-h-80 w-full rounded-xl border border-[var(--pg-border)] object-cover"
          />
        )}

        <div className="mt-3 flex items-center gap-5 border-y border-[var(--pg-border)] py-2.5 text-xs font-semibold text-[var(--pg-text-secondary)]">
          <button
            type="button"
            onClick={() => toggleLikePost(post.id)}
            className={`inline-flex items-center gap-1.5 ${isLiked ? 'text-[#E5484D]' : ''}`}
          >
            <Heart className={`h-4 w-4 ${isLiked ? 'fill-[#E5484D]' : ''}`} />
            <span className="font-mono-num">{formatCount(post.likesCount)} likes</span>
          </button>
          <span className="font-mono-num">{formatCount(postComments.length)} comments</span>
          <span className="font-mono-num">{formatCount(post.viewsCount)} views</span>
        </div>

        {/* Comments List */}
        <div className="mt-4 max-h-72 space-y-3 overflow-y-auto pr-1">
          {postComments.length === 0 ? (
            <p className="py-6 text-center text-sm text-[var(--pg-text-muted)]">
              No comments yet. Start the conversation below.
            </p>
          ) : (
            postComments.map((c) => {
              const likedC = c.likedByUids.includes(currentUser.uid);
              return (
                <div key={c.id} className="flex gap-2.5">
                  <Avatar name={c.authorName} color={c.authorAvatarColor} size="sm" />
                  <div className="min-w-0 flex-1 rounded-xl bg-[var(--pg-surface-alt)] px-3.5 py-2.5">
                    <div className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-1.5 text-xs">
                        <span className="font-bold">{c.authorName}</span>
                        {c.authorVerified && <VerifiedBadge className="h-3 w-3" />}
                        <span className="text-[var(--pg-text-muted)]">
                          {formatRelativeTime(c.createdAt)}
                        </span>
                      </div>
                      <button
                        type="button"
                        onClick={() => toggleLikeComment(c.id)}
                        className={`inline-flex items-center gap-1 text-xs ${
                          likedC ? 'text-[#E5484D]' : 'text-[var(--pg-text-muted)]'
                        }`}
                      >
                        <Heart className={`h-3.5 w-3.5 ${likedC ? 'fill-[#E5484D]' : ''}`} />
                        <span className="font-mono-num">{c.likesCount}</span>
                      </button>
                    </div>
                    <p className="mt-1 text-sm">{c.content}</p>
                  </div>
                </div>
              );
            })
          )}
        </div>

        {/* Add Comment */}
        <form onSubmit={handleSubmit} className="mt-4 flex items-center gap-2 border-t border-[var(--pg-border)] pt-3">
          <Avatar name={currentUser.displayName} color={currentUser.avatarColor} size="sm" />
          <input
            type="text"
            value={text}
            onChange={(e) => setText(e.target.value)}
            placeholder="Write a comment..."
            className="flex-1 rounded-full border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-4 py-2 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <button
            type="submit"
            disabled={!text.trim()}
            className="pg-gradient flex h-9 w-9 items-center justify-center rounded-full text-white disabled:opacity-40"
            aria-label="Send comment"
          >
            <Send className="h-4 w-4" />
          </button>
        </form>
      </div>
    </Modal>
  );
};
