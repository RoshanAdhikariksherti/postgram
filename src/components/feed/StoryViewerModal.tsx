import React, { useEffect, useState } from 'react';
import { ChevronLeft, ChevronRight, Heart, Send, X } from 'lucide-react';
import { usePostgram } from '../../context/PostgramContext';
import { Avatar } from '../ui/Avatar';
import { formatRelativeTime } from '../../lib/utils';

export const StoryViewerModal: React.FC = () => {
  const { stories, activeStoryId, setActiveStoryId, markStoryViewed, toast } = usePostgram();
  const [reply, setReply] = useState('');
  const [liked, setLiked] = useState(false);

  const index = stories.findIndex((s) => s.id === activeStoryId);
  const story = index >= 0 ? stories[index] : null;

  useEffect(() => {
    setLiked(false);
    setReply('');
  }, [activeStoryId]);

  if (!story) return null;

  const goPrev = () => {
    if (index > 0) {
      const prev = stories[index - 1];
      markStoryViewed(prev.id);
      setActiveStoryId(prev.id);
    }
  };

  const goNext = () => {
    if (index < stories.length - 1) {
      const next = stories[index + 1];
      markStoryViewed(next.id);
      setActiveStoryId(next.id);
    } else {
      setActiveStoryId(null);
    }
  };

  const handleReply = (e: React.FormEvent) => {
    e.preventDefault();
    if (!reply.trim()) return;
    toast(`Replied to ${story.authorDisplayName}'s story`);
    setReply('');
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/90 p-4"
      onClick={() => setActiveStoryId(null)}
    >
      <button
        type="button"
        onClick={(e) => {
          e.stopPropagation();
          goPrev();
        }}
        disabled={index === 0}
        className="mr-4 hidden h-11 w-11 items-center justify-center rounded-full bg-white/15 text-white hover:bg-white/25 disabled:opacity-30 sm:flex"
      >
        <ChevronLeft className="h-6 w-6" />
      </button>

      <div
        className="relative flex h-[min(82vh,680px)] w-full max-w-[390px] flex-col overflow-hidden rounded-2xl text-white shadow-2xl"
        style={{ background: story.bgGradient }}
        onClick={(e) => e.stopPropagation()}
      >
        {story.mediaUrl && (
          <img
            src={story.mediaUrl}
            alt={story.caption ?? 'Story'}
            className="absolute inset-0 h-full w-full object-cover"
          />
        )}
        <div className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/60 via-transparent to-black/75" />

        {/* Progress Bars */}
        <div className="relative z-10 flex gap-1.5 px-3 pt-3">
          {stories.map((s, idx) => (
            <div key={s.id} className="h-1 flex-1 overflow-hidden rounded-full bg-white/30">
              <div
                className={`h-full rounded-full bg-white transition-all ${
                  idx <= index ? 'w-full' : 'w-0'
                }`}
              />
            </div>
          ))}
        </div>

        {/* Header */}
        <div className="relative z-10 flex items-center justify-between px-4 py-3">
          <div className="flex items-center gap-2.5">
            <Avatar name={story.authorDisplayName} color={story.authorAvatarColor} size="sm" />
            <div>
              <div className="text-sm font-bold">{story.authorDisplayName}</div>
              <div className="text-xs text-white/75">
                {formatRelativeTime(story.createdAt)}
                {story.audience === 'close_friends' ? ' · Close Friends' : ''}
              </div>
            </div>
          </div>
          <button
            type="button"
            onClick={() => setActiveStoryId(null)}
            className="flex h-8 w-8 items-center justify-center rounded-full bg-black/30 hover:bg-black/50"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Tap Zones */}
        <div className="relative z-10 flex flex-1 items-center justify-center px-6 text-center">
          <button
            type="button"
            onClick={goPrev}
            className="absolute inset-y-0 left-0 w-1/3"
            aria-label="Previous story"
          />
          <button
            type="button"
            onClick={goNext}
            className="absolute inset-y-0 right-0 w-1/3"
            aria-label="Next story"
          />
          {story.caption && (
            <p className="relative z-20 rounded-xl bg-black/35 px-4 py-3 text-base font-medium leading-relaxed backdrop-blur-xs">
              {story.caption}
            </p>
          )}
        </div>

        {/* Reply Bar */}
        <form onSubmit={handleReply} className="relative z-10 flex items-center gap-2 p-3.5">
          <input
            type="text"
            value={reply}
            onChange={(e) => setReply(e.target.value)}
            placeholder={`Reply to ${story.authorDisplayName.split(' ')[0]}...`}
            className="flex-1 rounded-full border border-white/30 bg-black/35 px-4 py-2 text-sm text-white placeholder:text-white/70 focus:border-white focus:outline-none"
          />
          <button
            type="button"
            onClick={() => setLiked((v) => !v)}
            className="flex h-10 w-10 items-center justify-center rounded-full bg-black/35 hover:bg-black/55"
            aria-label="Like story"
          >
            <Heart className={`h-5 w-5 ${liked ? 'fill-[#E5484D] text-[#E5484D]' : 'text-white'}`} />
          </button>
          <button
            type="submit"
            className="pg-gradient flex h-10 w-10 items-center justify-center rounded-full text-white"
            aria-label="Send reply"
          >
            <Send className="h-4.5 w-4.5" />
          </button>
        </form>
      </div>

      <button
        type="button"
        onClick={(e) => {
          e.stopPropagation();
          goNext();
        }}
        className="ml-4 hidden h-11 w-11 items-center justify-center rounded-full bg-white/15 text-white hover:bg-white/25 sm:flex"
      >
        <ChevronRight className="h-6 w-6" />
      </button>
    </div>
  );
};
