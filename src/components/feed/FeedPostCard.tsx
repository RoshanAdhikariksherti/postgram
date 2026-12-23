import React, { useState } from 'react';
import {
  Bookmark,
  Heart,
  MapPin,
  MessageCircle,
  MoreHorizontal,
  Pin,
  Quote,
  Repeat2,
  Share2,
  Trash2,
} from 'lucide-react';
import type { PostModel } from '../../types/postgram';
import { usePostgram } from '../../context/PostgramContext';
import { Avatar } from '../ui/Avatar';
import { VerifiedBadge } from '../ui/VerifiedBadge';
import { RichText } from '../ui/RichText';
import { formatCount, formatRelativeTime } from '../../lib/utils';

interface FeedPostCardProps {
  post: PostModel;
}

export const FeedPostCard: React.FC<FeedPostCardProps> = ({ post }) => {
  const {
    currentUser,
    posts,
    toggleLikePost,
    toggleRepost,
    toggleSavePost,
    togglePinPost,
    deletePost,
    votePoll,
    openComposer,
    setActivePostId,
    navigate,
    toast,
  } = usePostgram();

  const [menuOpen, setMenuOpen] = useState(false);
  const [burst, setBurst] = useState(false);

  const isLiked = post.likedByUids.includes(currentUser.uid);
  const isReposted = post.repostedByUids.includes(currentUser.uid);
  const isSaved = post.savedByUids.includes(currentUser.uid);
  const isOwn = post.authorUid === currentUser.uid;
  const quotedPost = post.originalPostId ? posts.find((p) => p.id === post.originalPostId) : undefined;

  const handleDoubleTap = () => {
    if (!isLiked) toggleLikePost(post.id);
    setBurst(true);
    window.setTimeout(() => setBurst(false), 680);
  };

  const totalVotes = post.poll?.options.reduce((sum, o) => sum + o.votes, 0) ?? 0;
  const userVotedId = post.poll?.options.find((o) => o.voterUids.includes(currentUser.uid))?.id;

  return (
    <article
      className="relative rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4 transition-colors sm:p-4.5"
    >
      {post.isPinned && (
        <div className="mb-2 flex items-center gap-1.5 text-xs font-medium text-[var(--pg-text-muted)]">
          <Pin className="h-3.5 w-3.5 text-[var(--pg-brand)]" />
          <span>Pinned post</span>
        </div>
      )}

      {/* Header */}
      <div className="flex items-start gap-3">
        <Avatar
          name={post.authorDisplayName}
          color={post.authorAvatarColor}
          size="md"
          onClick={() => navigate('profile', { profileUid: post.authorUid })}
        />
        <div className="min-w-0 flex-1">
          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => navigate('profile', { profileUid: post.authorUid })}
              className="truncate text-[15px] font-bold hover:underline"
            >
              {post.authorDisplayName}
            </button>
            {post.authorIsVerified && <VerifiedBadge className="h-3.5 w-3.5" />}
            <span className="truncate text-xs text-[var(--pg-text-muted)]">
              @{post.authorUsername}
            </span>
            <span className="text-xs text-[var(--pg-text-muted)]">·</span>
            <span className="shrink-0 text-xs text-[var(--pg-text-muted)]">
              {formatRelativeTime(post.createdAt)}
            </span>
          </div>
          {(post.location || post.audience !== 'public') && (
            <div className="mt-0.5 flex items-center gap-1.5 text-xs text-[var(--pg-text-muted)]">
              {post.location && (
                <span className="inline-flex items-center gap-0.5 truncate">
                  <MapPin className="h-3 w-3" />
                  {post.location}
                </span>
              )}
              {post.location && post.audience !== 'public' && <span>·</span>}
              {post.audience !== 'public' && (
                <span className="capitalize">{post.audience.replace('_', ' ')}</span>
              )}
            </div>
          )}
        </div>

        <div className="relative">
          <button
            type="button"
            onClick={() => setMenuOpen((v) => !v)}
            className="flex h-8 w-8 items-center justify-center rounded-full text-[var(--pg-text-muted)] hover:bg-[var(--pg-hover)] hover:text-[var(--pg-text)]"
            aria-label="Post options"
          >
            <MoreHorizontal className="h-4.5 w-4.5" />
          </button>
          {menuOpen && (
            <div
              className="absolute right-0 top-9 z-20 w-44 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-elevated)] py-1.5 shadow-xl"
              onMouseLeave={() => setMenuOpen(false)}
            >
              <button
                type="button"
                onClick={() => {
                  setMenuOpen(false);
                  openComposer(post);
                }}
                className="flex w-full items-center gap-2.5 px-3.5 py-2 text-left text-sm hover:bg-[var(--pg-hover)]"
              >
                <Quote className="h-4 w-4" />
                <span>Quote post</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setMenuOpen(false);
                  togglePinPost(post.id);
                }}
                className="flex w-full items-center gap-2.5 px-3.5 py-2 text-left text-sm hover:bg-[var(--pg-hover)]"
              >
                <Pin className="h-4 w-4" />
                <span>{post.isPinned ? 'Unpin post' : 'Pin post'}</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setMenuOpen(false);
                  toast('Post link copied');
                }}
                className="flex w-full items-center gap-2.5 px-3.5 py-2 text-left text-sm hover:bg-[var(--pg-hover)]"
              >
                <Share2 className="h-4 w-4" />
                <span>Copy link</span>
              </button>
              {isOwn && (
                <button
                  type="button"
                  onClick={() => {
                    setMenuOpen(false);
                    deletePost(post.id);
                  }}
                  className="flex w-full items-center gap-2.5 px-3.5 py-2 text-left text-sm text-[#E5484D] hover:bg-[var(--pg-hover)]"
                >
                  <Trash2 className="h-4 w-4" />
                  <span>Delete post</span>
                </button>
              )}
            </div>
          )}
        </div>
      </div>

      {/* Caption */}
      {post.content && (
        <div
          className="mt-2.5 cursor-pointer text-[14.5px] text-[var(--pg-text)]"
          onClick={() => setActivePostId(post.id)}
        >
          <RichText text={post.content} />
        </div>
      )}

      {/* Quoted Post */}
      {quotedPost && (
        <div
          onClick={() => setActivePostId(quotedPost.id)}
          className="mt-3 cursor-pointer rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] p-3"
        >
          <div className="mb-1 flex items-center gap-1.5 text-xs">
            <Avatar name={quotedPost.authorDisplayName} color={quotedPost.authorAvatarColor} size="xs" />
            <span className="font-bold">{quotedPost.authorDisplayName}</span>
            <span className="text-[var(--pg-text-muted)]">@{quotedPost.authorUsername}</span>
          </div>
          <p className="line-clamp-3 text-sm text-[var(--pg-text-secondary)]">{quotedPost.content}</p>
        </div>
      )}

      {/* Poll */}
      {post.poll && (
        <div className="mt-3 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] p-3.5">
          <div className="mb-2.5 text-sm font-bold">{post.poll.question}</div>
          <div className="space-y-2">
            {post.poll.options.map((opt) => {
              const pct = totalVotes > 0 ? Math.round((opt.votes / totalVotes) * 100) : 0;
              const selected = userVotedId === opt.id;
              return (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => votePoll(post.id, opt.id)}
                  className={`relative flex w-full items-center justify-between overflow-hidden rounded-lg border px-3 py-2 text-left text-sm transition-colors ${
                    selected
                      ? 'border-[var(--pg-brand)] font-semibold'
                      : 'border-[var(--pg-border)] hover:border-[var(--pg-border-strong)]'
                  }`}
                >
                  {userVotedId && (
                    <span
                      className="pointer-events-none absolute inset-y-0 left-0 bg-[var(--pg-brand)]/15 transition-all"
                      style={{ width: `${pct}%` }}
                    />
                  )}
                  <span className="relative z-10">{opt.text}</span>
                  {userVotedId && (
                    <span className="font-mono-num relative z-10 text-xs font-semibold text-[var(--pg-text-secondary)]">
                      {pct}%
                    </span>
                  )}
                </button>
              );
            })}
          </div>
          <div className="font-mono-num mt-2 text-xs text-[var(--pg-text-muted)]">
            {formatCount(totalVotes)} votes · Click an option to vote
          </div>
        </div>
      )}

      {/* Media */}
      {post.mediaUrls.length > 0 && (
        <div
          onDoubleClick={handleDoubleTap}
          className="relative mt-3 overflow-hidden rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)]"
        >
          <img
            src={post.mediaUrls[0]}
            alt={post.content.slice(0, 80) || 'Post media'}
            referrerPolicy="no-referrer"
            className="max-h-[460px] w-full cursor-pointer object-cover"
            onClick={() => setActivePostId(post.id)}
          />
          {burst && (
            <div className="pointer-events-none absolute inset-0 flex items-center justify-center">
              <Heart className="animate-heart-burst h-20 w-20 fill-white text-white drop-shadow-xl" />
            </div>
          )}
        </div>
      )}

      {/* Action Bar */}
      <div className="mt-3 flex items-center justify-between border-t border-[var(--pg-border)] pt-2.5 text-[var(--pg-text-secondary)]">
        <div className="flex items-center gap-1 sm:gap-2">
          <button
            type="button"
            onClick={() => toggleLikePost(post.id)}
            className={`flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-xs font-semibold transition-colors hover:bg-[var(--pg-hover)] ${
              isLiked ? 'text-[#E5484D]' : ''
            }`}
          >
            <Heart className={`h-4.5 w-4.5 ${isLiked ? 'fill-[#E5484D]' : ''}`} />
            <span className="font-mono-num">{formatCount(post.likesCount)}</span>
          </button>

          <button
            type="button"
            onClick={() => setActivePostId(post.id)}
            className="flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-xs font-semibold transition-colors hover:bg-[var(--pg-hover)]"
          >
            <MessageCircle className="h-4.5 w-4.5" />
            <span className="font-mono-num">{formatCount(post.commentsCount)}</span>
          </button>

          <button
            type="button"
            onClick={() => toggleRepost(post.id)}
            className={`flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-xs font-semibold transition-colors hover:bg-[var(--pg-hover)] ${
              isReposted ? 'text-[#2FBF71]' : ''
            }`}
          >
            <Repeat2 className="h-4.5 w-4.5" />
            <span className="font-mono-num">{formatCount(post.repostsCount)}</span>
          </button>
        </div>

        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={() => toggleSavePost(post.id)}
            className={`flex h-8 w-8 items-center justify-center rounded-lg transition-colors hover:bg-[var(--pg-hover)] ${
              isSaved ? 'text-[var(--pg-brand)] dark:text-[var(--pg-brand-accent)]' : ''
            }`}
            aria-label={isSaved ? 'Remove bookmark' : 'Bookmark post'}
          >
            <Bookmark className={`h-4.5 w-4.5 ${isSaved ? 'fill-current' : ''}`} />
          </button>
          <button
            type="button"
            onClick={() => toast('Share link copied')}
            className="flex h-8 w-8 items-center justify-center rounded-lg transition-colors hover:bg-[var(--pg-hover)]"
            aria-label="Share post"
          >
            <Share2 className="h-4.5 w-4.5" />
          </button>
        </div>
      </div>
    </article>
  );
};
