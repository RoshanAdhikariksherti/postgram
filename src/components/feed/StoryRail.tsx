import React, { useState } from 'react';
import { Plus } from 'lucide-react';
import { usePostgram } from '../../context/PostgramContext';
import { Avatar } from '../ui/Avatar';
import { Modal } from '../ui/Modal';

const STORY_GRADIENTS = [
  'linear-gradient(135deg, #2b0b6b, #6425ed)',
  'linear-gradient(135deg, #0f172a, #3b5bdb)',
  'linear-gradient(135deg, #064e3b, #0ca678)',
  'linear-gradient(135deg, #831843, #e11d48)',
];

export const StoryRail: React.FC = () => {
  const { stories, currentUser, setActiveStoryId, markStoryViewed, createStory } = usePostgram();
  const [addOpen, setAddOpen] = useState(false);
  const [caption, setCaption] = useState('');
  const [audience, setAudience] = useState<'everyone' | 'close_friends'>('everyone');
  const [gradient, setGradient] = useState(STORY_GRADIENTS[0]);

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!caption.trim()) return;
    createStory(caption, audience, gradient);
    setCaption('');
    setAddOpen(false);
  };

  return (
    <>
      <div className="pg-scrollbar-hide flex items-center gap-3.5 overflow-x-auto rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-4 py-3.5">
        {/* Add Story */}
        <button
          type="button"
          onClick={() => setAddOpen(true)}
          className="flex w-[64px] shrink-0 flex-col items-center gap-1.5 text-center"
        >
          <div className="relative">
            <Avatar name={currentUser.displayName} color={currentUser.avatarColor} size="lg" />
            <span className="pg-gradient absolute bottom-0 right-0 flex h-5 w-5 items-center justify-center rounded-full border-2 border-[var(--pg-card)] text-white">
              <Plus className="h-3 w-3 stroke-[3]" />
            </span>
          </div>
          <span className="w-full truncate text-[11px] font-medium text-[var(--pg-text-secondary)]">
            Your Story
          </span>
        </button>

        {stories.map((story) => (
          <button
            key={story.id}
            type="button"
            onClick={() => {
              markStoryViewed(story.id);
              setActiveStoryId(story.id);
            }}
            className="flex w-[68px] shrink-0 flex-col items-center gap-1.5 text-center"
          >
            <Avatar
              name={story.authorDisplayName}
              color={story.authorAvatarColor}
              size="lg"
              ring
              viewed={story.isViewed}
            />
            <span className="w-full truncate text-[11px] font-medium text-[var(--pg-text)]">
              {story.authorDisplayName.split(' ')[0]}
            </span>
          </button>
        ))}
      </div>

      <Modal open={addOpen} onClose={() => setAddOpen(false)} title="Create Story" maxWidth="max-w-md">
        <form onSubmit={handleCreate} className="space-y-4 p-5">
          <div
            className="flex h-48 items-center justify-center rounded-xl p-6 text-center text-white"
            style={{ background: gradient }}
          >
            <textarea
              value={caption}
              onChange={(e) => setCaption(e.target.value)}
              placeholder="Write something for your 24h story..."
              rows={3}
              className="w-full resize-none bg-transparent text-center text-lg font-semibold text-white placeholder:text-white/65 focus:outline-none"
            />
          </div>

          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2">
              {STORY_GRADIENTS.map((g) => (
                <button
                  key={g}
                  type="button"
                  onClick={() => setGradient(g)}
                  className={`h-7 w-7 rounded-full border-2 ${
                    gradient === g ? 'border-[var(--pg-text)] scale-110' : 'border-transparent'
                  }`}
                  style={{ background: g }}
                />
              ))}
            </div>
            <select
              value={audience}
              onChange={(e) => setAudience(e.target.value as 'everyone' | 'close_friends')}
              className="rounded-lg border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-2.5 py-1.5 text-xs font-medium"
            >
              <option value="everyone">Everyone</option>
              <option value="close_friends">Close Friends</option>
            </select>
          </div>

          <button
            type="submit"
            disabled={!caption.trim()}
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            Share Story
          </button>
        </form>
      </Modal>
    </>
  );
};
