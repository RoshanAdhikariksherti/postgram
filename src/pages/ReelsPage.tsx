import React, { useState } from 'react';
import {
  Bookmark,
  ChevronDown,
  ChevronUp,
  Heart,
  MessageCircle,
  Music2,
  Pause,
  Play,
  Plus,
  Share2,
  Volume2,
  VolumeX,
} from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { Avatar } from '../components/ui/Avatar';
import { VerifiedBadge } from '../components/ui/VerifiedBadge';
import { Modal } from '../components/ui/Modal';
import { formatCount } from '../lib/utils';

const REEL_GRADIENTS = [
  'linear-gradient(180deg, #2b0b6b 0%, #6425ed 50%, #151426 100%)',
  'linear-gradient(180deg, #0f172a 0%, #1e40af 55%, #020617 100%)',
  'linear-gradient(180deg, #064e3b 0%, #059669 50%, #022c22 100%)',
];

export const ReelsPage: React.FC = () => {
  const {
    reels,
    followingUids,
    toggleFollow,
    toggleLikeReel,
    toggleSaveReel,
    createReel,
    navigate,
    toast,
  } = usePostgram();

  const [index, setIndex] = useState(0);
  const [playing, setPlaying] = useState(true);
  const [muted, setMuted] = useState(false);
  const [showCreate, setShowCreate] = useState(false);
  const [caption, setCaption] = useState('');
  const [musicName, setMusicName] = useState('');
  const [musicArtist, setMusicArtist] = useState('');
  const [gradient, setGradient] = useState(REEL_GRADIENTS[0]);

  const active = reels[index] ?? reels[0];

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!caption.trim()) return;
    createReel(caption, musicName, musicArtist, gradient);
    setCaption('');
    setMusicName('');
    setMusicArtist('');
    setShowCreate(false);
    setIndex(0);
  };

  if (!active) return null;

  const isFollowing = followingUids.includes(active.creatorId);

  return (
    <div className="flex flex-col items-center px-3 py-4 sm:px-0">
      <div className="mb-3 flex w-full max-w-[440px] items-center justify-between">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Reels</h1>
          <p className="text-xs text-[var(--pg-text-muted)]">
            {index + 1} / {reels.length} · Short vertical videos
          </p>
        </div>
        <button
          type="button"
          onClick={() => setShowCreate(true)}
          className="pg-gradient inline-flex items-center gap-1.5 rounded-xl px-3.5 py-2 text-xs font-semibold text-white"
        >
          <Plus className="h-4 w-4" /> Create Reel
        </button>
      </div>

      <div className="flex w-full max-w-[520px] items-center justify-center gap-3">
        {/* Vertical Reel Viewport */}
        <div
          className="relative flex h-[min(76vh,700px)] w-full max-w-[400px] flex-col overflow-hidden rounded-2xl border border-[var(--pg-border)] text-white shadow-2xl select-none"
          style={{ background: active.bgGradient }}
          onClick={() => setPlaying((p) => !p)}
        >
          {active.mediaUrl && (
            <img
              src={active.mediaUrl}
              alt={active.caption}
              className={`absolute inset-0 h-full w-full object-cover transition-transform duration-700 ${
                playing ? 'scale-105' : 'scale-100 brightness-90'
              }`}
            />
          )}
          <div className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/45 via-transparent to-black/80" />

          {/* Top Bar */}
          <div className="relative z-10 flex items-center justify-between p-4">
            <span className="text-xs font-semibold text-white/90">
              {active.isDuet ? 'Duet · ' : ''}
              {formatCount(active.views)} views
            </span>
            <button
              type="button"
              onClick={(e) => {
                e.stopPropagation();
                setMuted((m) => !m);
              }}
              className="flex h-9 w-9 items-center justify-center rounded-full bg-black/40 backdrop-blur-xs hover:bg-black/60"
              aria-label={muted ? 'Unmute' : 'Mute'}
            >
              {muted ? <VolumeX className="h-4 w-4" /> : <Volume2 className="h-4 w-4" />}
            </button>
          </div>

          {/* Center Play/Pause Overlay */}
          <div className="relative z-10 flex flex-1 items-center justify-center">
            {!playing && (
              <div className="flex h-16 w-16 items-center justify-center rounded-full bg-black/45 backdrop-blur-xs">
                <Play className="ml-1 h-7 w-7 fill-white text-white" />
              </div>
            )}
          </div>

          {/* Bottom Content + Right Rail */}
          <div className="relative z-10 flex items-end justify-between gap-3 p-4">
            <div className="min-w-0 flex-1 space-y-2.5">
              <div className="flex items-center gap-2">
                <Avatar
                  name={active.creatorName}
                  color={active.creatorAvatarColor}
                  size="sm"
                  onClick={() => navigate('profile', { profileUid: active.creatorId })}
                />
                <div className="min-w-0">
                  <div className="flex items-center gap-1">
                    <span className="truncate text-sm font-bold">{active.creatorName}</span>
                    {active.creatorVerified && <VerifiedBadge className="h-3.5 w-3.5" />}
                  </div>
                  <div className="truncate text-xs text-white/75">@{active.creatorUsername}</div>
                </div>
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation();
                    toggleFollow(active.creatorId);
                  }}
                  className={`ml-1 rounded-lg px-2.5 py-1 text-xs font-semibold ${
                    isFollowing
                      ? 'border border-white/50 bg-transparent text-white'
                      : 'bg-[var(--pg-brand)] text-white'
                  }`}
                >
                  {isFollowing ? 'Following' : 'Follow'}
                </button>
              </div>

              <p className="line-clamp-3 text-sm leading-snug text-white/95">{active.caption}</p>

              <div className="flex items-center gap-2 text-xs text-white/85">
                <Music2 className="h-3.5 w-3.5 shrink-0" />
                <span className="truncate">
                  {active.musicName} · {active.musicArtist}
                </span>
              </div>
            </div>

            {/* Action Rail */}
            <div
              className="flex flex-col items-center gap-4 pb-1"
              onClick={(e) => e.stopPropagation()}
            >
              <button
                type="button"
                onClick={() => toggleLikeReel(active.id)}
                className="flex flex-col items-center gap-1"
              >
                <div className="flex h-10 w-10 items-center justify-center rounded-full bg-black/35 backdrop-blur-xs hover:bg-black/55">
                  <Heart
                    className={`h-5 w-5 ${active.isLiked ? 'fill-[#E5484D] text-[#E5484D]' : 'text-white'}`}
                  />
                </div>
                <span className="font-mono-num text-[11px] font-semibold">
                  {formatCount(active.likes)}
                </span>
              </button>

              <button
                type="button"
                onClick={() => toast(`${active.comments} comments on this reel`)}
                className="flex flex-col items-center gap-1"
              >
                <div className="flex h-10 w-10 items-center justify-center rounded-full bg-black/35 backdrop-blur-xs hover:bg-black/55">
                  <MessageCircle className="h-5 w-5" />
                </div>
                <span className="font-mono-num text-[11px] font-semibold">
                  {formatCount(active.comments)}
                </span>
              </button>

              <button
                type="button"
                onClick={() => toggleSaveReel(active.id)}
                className="flex flex-col items-center gap-1"
              >
                <div className="flex h-10 w-10 items-center justify-center rounded-full bg-black/35 backdrop-blur-xs hover:bg-black/55">
                  <Bookmark
                    className={`h-5 w-5 ${
                      active.isSaved ? 'fill-[var(--pg-brand-accent)] text-[var(--pg-brand-accent)]' : 'text-white'
                    }`}
                  />
                </div>
                <span className="font-mono-num text-[11px] font-semibold">
                  {formatCount(active.saves)}
                </span>
              </button>

              <button
                type="button"
                onClick={() => toast('Reel link copied')}
                className="flex flex-col items-center gap-1"
              >
                <div className="flex h-10 w-10 items-center justify-center rounded-full bg-black/35 backdrop-blur-xs hover:bg-black/55">
                  <Share2 className="h-5 w-5" />
                </div>
                <span className="font-mono-num text-[11px] font-semibold">
                  {formatCount(active.shares)}
                </span>
              </button>

              <button
                type="button"
                onClick={() => setPlaying((p) => !p)}
                className="flex h-9 w-9 items-center justify-center rounded-full bg-black/35 backdrop-blur-xs"
                aria-label={playing ? 'Pause' : 'Play'}
              >
                {playing ? <Pause className="h-4 w-4" /> : <Play className="h-4 w-4" />}
              </button>
            </div>
          </div>

          {/* Progress Bar */}
          <div className="relative z-10 h-1 w-full bg-white/25">
            <div className={`h-full bg-[var(--pg-brand-accent)] ${playing ? 'w-2/5' : 'w-1/4'}`} />
          </div>
        </div>

        {/* Desktop Up/Down Navigation */}
        <div className="flex flex-col gap-2">
          <button
            type="button"
            disabled={index === 0}
            onClick={() => setIndex((i) => Math.max(0, i - 1))}
            className="flex h-10 w-10 items-center justify-center rounded-full border border-[var(--pg-border)] bg-[var(--pg-card)] hover:bg-[var(--pg-hover)] disabled:opacity-35"
            aria-label="Previous reel"
          >
            <ChevronUp className="h-5 w-5" />
          </button>
          <button
            type="button"
            disabled={index === reels.length - 1}
            onClick={() => setIndex((i) => Math.min(reels.length - 1, i + 1))}
            className="flex h-10 w-10 items-center justify-center rounded-full border border-[var(--pg-border)] bg-[var(--pg-card)] hover:bg-[var(--pg-hover)] disabled:opacity-35"
            aria-label="Next reel"
          >
            <ChevronDown className="h-5 w-5" />
          </button>
        </div>
      </div>

      {/* Create Reel Modal */}
      <Modal open={showCreate} onClose={() => setShowCreate(false)} title="Create Reel" maxWidth="max-w-md">
        <form onSubmit={handleCreate} className="space-y-4 p-5">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--pg-text-secondary)]">
              Caption
            </label>
            <textarea
              value={caption}
              onChange={(e) => setCaption(e.target.value)}
              rows={3}
              placeholder="Describe your reel and add #hashtags..."
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <input
              type="text"
              value={musicName}
              onChange={(e) => setMusicName(e.target.value)}
              placeholder="Track name"
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
            <input
              type="text"
              value={musicArtist}
              onChange={(e) => setMusicArtist(e.target.value)}
              placeholder="Artist"
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
          </div>
          <div className="flex items-center gap-2">
            {REEL_GRADIENTS.map((g) => (
              <button
                key={g}
                type="button"
                onClick={() => setGradient(g)}
                className={`h-8 w-8 rounded-full border-2 ${
                  gradient === g ? 'border-[var(--pg-text)]' : 'border-transparent'
                }`}
                style={{ background: g }}
              />
            ))}
          </div>
          <button
            type="submit"
            disabled={!caption.trim()}
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            Publish Reel
          </button>
        </form>
      </Modal>
    </div>
  );
};
