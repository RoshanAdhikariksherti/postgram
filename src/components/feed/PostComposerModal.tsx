import React, { useState } from 'react';
import { BarChart3, Calendar, Globe, ImagePlus, MapPin, Plus, X } from 'lucide-react';
import { usePostgram } from '../../context/PostgramContext';
import type { PostModel } from '../../types/postgram';
import { Avatar } from '../ui/Avatar';
import { Modal } from '../ui/Modal';

export const PostComposerModal: React.FC = () => {
  const { showComposer, closeComposer, quotePostTarget, currentUser, createPost } = usePostgram();

  const [content, setContent] = useState('');
  const [location, setLocation] = useState('');
  const [audience, setAudience] = useState<PostModel['audience']>('public');
  const [showPoll, setShowPoll] = useState(false);
  const [pollQuestion, setPollQuestion] = useState('');
  const [pollOptions, setPollOptions] = useState(['', '']);
  const [showMedia, setShowMedia] = useState(false);
  const [mediaUrl, setMediaUrl] = useState('');
  const [showSchedule, setShowSchedule] = useState(false);
  const [scheduledFor, setScheduledFor] = useState('');

  const reset = () => {
    setContent('');
    setLocation('');
    setAudience('public');
    setShowPoll(false);
    setPollQuestion('');
    setPollOptions(['', '']);
    setShowMedia(false);
    setMediaUrl('');
    setShowSchedule(false);
    setScheduledFor('');
  };

  const handleSubmit = (isDraft = false) => {
    if (!content.trim() && !quotePostTarget) return;
    createPost({
      content,
      mediaUrls: mediaUrl.trim() ? [mediaUrl.trim()] : [],
      location,
      audience,
      pollQuestion: showPoll ? pollQuestion : undefined,
      pollOptions: showPoll ? pollOptions : undefined,
      isDraft,
      scheduledFor: showSchedule && scheduledFor ? new Date(scheduledFor).toISOString() : undefined,
      originalPostId: quotePostTarget?.id,
    });
    reset();
    closeComposer();
  };

  return (
    <Modal
      open={showComposer}
      onClose={closeComposer}
      title={quotePostTarget ? 'Quote Post' : 'Create Post'}
      maxWidth="max-w-xl"
    >
      <div className="space-y-4 p-5">
        <div className="flex gap-3">
          <Avatar name={currentUser.displayName} color={currentUser.avatarColor} size="md" />
          <div className="min-w-0 flex-1">
            <div className="mb-1.5 flex items-center gap-2">
              <span className="text-sm font-bold">{currentUser.displayName}</span>
              <select
                value={audience}
                onChange={(e) => setAudience(e.target.value as PostModel['audience'])}
                className="rounded-md border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-2 py-0.5 text-xs font-medium"
              >
                <option value="public">Public</option>
                <option value="followers">Followers</option>
                <option value="close_friends">Close Friends</option>
                <option value="private">Private</option>
              </select>
            </div>
            <textarea
              value={content}
              onChange={(e) => setContent(e.target.value)}
              placeholder="Share what's happening... use #hashtags and @mentions"
              rows={4}
              autoFocus
              className="w-full resize-none bg-transparent text-[15px] leading-relaxed text-[var(--pg-text)] placeholder:text-[var(--pg-text-muted)] focus:outline-none"
            />
          </div>
        </div>

        {quotePostTarget && (
          <div className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] p-3 text-sm">
            <div className="mb-1 font-bold">
              {quotePostTarget.authorDisplayName}{' '}
              <span className="font-normal text-[var(--pg-text-muted)]">
                @{quotePostTarget.authorUsername}
              </span>
            </div>
            <p className="line-clamp-2 text-[var(--pg-text-secondary)]">{quotePostTarget.content}</p>
          </div>
        )}

        {showMedia && (
          <div className="flex items-center gap-2 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2">
            <ImagePlus className="h-4 w-4 text-[var(--pg-text-muted)]" />
            <input
              type="url"
              value={mediaUrl}
              onChange={(e) => setMediaUrl(e.target.value)}
              placeholder="Paste image URL (https://...)"
              className="flex-1 bg-transparent text-sm focus:outline-none"
            />
            <button type="button" onClick={() => setShowMedia(false)}>
              <X className="h-4 w-4 text-[var(--pg-text-muted)]" />
            </button>
          </div>
        )}

        {showPoll && (
          <div className="space-y-2 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] p-3.5">
            <div className="flex items-center justify-between">
              <span className="text-xs font-bold text-[var(--pg-text-secondary)]">Attach Poll</span>
              <button type="button" onClick={() => setShowPoll(false)}>
                <X className="h-4 w-4 text-[var(--pg-text-muted)]" />
              </button>
            </div>
            <input
              type="text"
              value={pollQuestion}
              onChange={(e) => setPollQuestion(e.target.value)}
              placeholder="Ask a question..."
              className="w-full rounded-lg border border-[var(--pg-border)] bg-[var(--pg-card)] px-3 py-2 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
            {pollOptions.map((opt, idx) => (
              <input
                key={idx}
                type="text"
                value={opt}
                onChange={(e) =>
                  setPollOptions((prev) => prev.map((v, i) => (i === idx ? e.target.value : v)))
                }
                placeholder={`Option ${idx + 1}`}
                className="w-full rounded-lg border border-[var(--pg-border)] bg-[var(--pg-card)] px-3 py-1.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
              />
            ))}
            {pollOptions.length < 4 && (
              <button
                type="button"
                onClick={() => setPollOptions((prev) => [...prev, ''])}
                className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--pg-brand)]"
              >
                <Plus className="h-3.5 w-3.5" /> Add option
              </button>
            )}
          </div>
        )}

        {showSchedule && (
          <div className="flex items-center gap-2 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2">
            <Calendar className="h-4 w-4 text-[var(--pg-text-muted)]" />
            <input
              type="datetime-local"
              value={scheduledFor}
              onChange={(e) => setScheduledFor(e.target.value)}
              className="flex-1 bg-transparent text-sm focus:outline-none"
            />
            <button type="button" onClick={() => setShowSchedule(false)}>
              <X className="h-4 w-4 text-[var(--pg-text-muted)]" />
            </button>
          </div>
        )}

        <div className="flex items-center gap-2 rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2">
          <MapPin className="h-4 w-4 text-[var(--pg-text-muted)]" />
          <input
            type="text"
            value={location}
            onChange={(e) => setLocation(e.target.value)}
            placeholder="Add location (optional)"
            className="flex-1 bg-transparent text-sm focus:outline-none"
          />
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-[var(--pg-border)] pt-3">
          <div className="flex items-center gap-1">
            <button
              type="button"
              onClick={() => setShowMedia((v) => !v)}
              className="flex h-9 w-9 items-center justify-center rounded-lg text-[var(--pg-brand)] hover:bg-[var(--pg-brand-soft)]"
              title="Add image URL"
            >
              <ImagePlus className="h-4.5 w-4.5" />
            </button>
            <button
              type="button"
              onClick={() => setShowPoll((v) => !v)}
              className="flex h-9 w-9 items-center justify-center rounded-lg text-[var(--pg-brand)] hover:bg-[var(--pg-brand-soft)]"
              title="Create poll"
            >
              <BarChart3 className="h-4.5 w-4.5" />
            </button>
            <button
              type="button"
              onClick={() => setShowSchedule((v) => !v)}
              className="flex h-9 w-9 items-center justify-center rounded-lg text-[var(--pg-brand)] hover:bg-[var(--pg-brand-soft)]"
              title="Schedule post"
            >
              <Calendar className="h-4.5 w-4.5" />
            </button>
            <span className="ml-2 inline-flex items-center gap-1 text-xs text-[var(--pg-text-muted)]">
              <Globe className="h-3.5 w-3.5" /> {content.length}/500
            </span>
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => handleSubmit(true)}
              disabled={!content.trim()}
              className="rounded-xl border border-[var(--pg-border)] px-3.5 py-2 text-xs font-semibold hover:bg-[var(--pg-hover)] disabled:opacity-40"
            >
              Save Draft
            </button>
            <button
              type="button"
              onClick={() => handleSubmit(false)}
              disabled={!content.trim() && !quotePostTarget}
              className="pg-gradient rounded-xl px-5 py-2 text-sm font-semibold text-white disabled:opacity-45"
            >
              {showSchedule && scheduledFor ? 'Schedule' : 'Publish'}
            </button>
          </div>
        </div>
      </div>
    </Modal>
  );
};
