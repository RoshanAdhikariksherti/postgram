import React, { useState } from 'react';
import {
  ArrowLeft,
  Calendar,
  Eye,
  Gift,
  Heart,
  Radio,
  Send,
  Sparkles,
  X,
} from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { LIVE_GIFT_CATALOG } from '../data/seed';
import type { LiveGiftOption, LiveStreamCategory, LiveStreamModel } from '../types/postgram';
import { Avatar } from '../components/ui/Avatar';
import { Modal } from '../components/ui/Modal';
import { formatCount } from '../lib/utils';

const CATEGORIES: Array<{ id: LiveStreamCategory; label: string }> = [
  { id: 'forYou', label: 'For You' },
  { id: 'music', label: 'Music' },
  { id: 'education', label: 'Education' },
  { id: 'lifestyle', label: 'Lifestyle' },
  { id: 'gaming', label: 'Gaming' },
  { id: 'sports', label: 'Sports' },
];

const VISUAL_EFFECTS: Array<{ id: LiveStreamModel['visualEffectId']; label: string; filter: string }> = [
  { id: 'original', label: 'Original', filter: 'none' },
  { id: 'warm', label: 'Warm', filter: 'sepia(0.22) saturate(1.25)' },
  { id: 'violet', label: 'Violet', filter: 'hue-rotate(15deg) saturate(1.3)' },
  { id: 'noir', label: 'Noir', filter: 'grayscale(1) contrast(1.15)' },
  { id: 'vivid', label: 'Vivid', filter: 'contrast(1.18) saturate(1.4)' },
];

export const LivePage: React.FC = () => {
  const {
    liveStreams,
    activeLiveId,
    setActiveLiveId,
    currentUser,
    startLiveStream,
    endLiveStream,
    sendLiveChat,
    sendLiveGift,
    setLiveEffect,
    toast,
  } = usePostgram();

  const [category, setCategory] = useState<LiveStreamCategory>('forYou');
  const [showGoLive, setShowGoLive] = useState(false);
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [streamCat, setStreamCat] = useState<LiveStreamCategory>('music');
  const [allowGifts, setAllowGifts] = useState(true);

  const [chatText, setChatText] = useState('');
  const [showGifts, setShowGifts] = useState(false);
  const [showEffects, setShowEffects] = useState(false);
  const [giftBanner, setGiftBanner] = useState<LiveGiftOption | null>(null);
  const [floatingHearts, setFloatingHearts] = useState<number[]>([]);

  const activeStream = liveStreams.find((s) => s.id === activeLiveId);

  const handleGoLive = (e: React.FormEvent) => {
    e.preventDefault();
    if (!title.trim()) return;
    startLiveStream({ title, description, category: streamCat, allowGifts });
    setTitle('');
    setDescription('');
    setShowGoLive(false);
  };

  const triggerHeart = () => {
    const id = Date.now() + Math.random();
    setFloatingHearts((prev) => [...prev.slice(-8), id]);
    window.setTimeout(() => {
      setFloatingHearts((prev) => prev.filter((x) => x !== id));
    }, 2200);
  };

  const handleSendGift = (gift: LiveGiftOption) => {
    if (!activeStream) return;
    sendLiveGift(activeStream.id, gift);
    setGiftBanner(gift);
    setShowGifts(false);
    window.setTimeout(() => setGiftBanner(null), 3000);
  };

  // Interactive Live Viewer Mode
  if (activeStream) {
    const effect = VISUAL_EFFECTS.find((e) => e.id === activeStream.visualEffectId) ?? VISUAL_EFFECTS[0];
    const isHost = activeStream.hostUid === currentUser.uid;

    return (
      <div className="px-3 py-4 sm:px-0">
        <div className="mb-3 flex items-center justify-between">
          <button
            type="button"
            onClick={() => setActiveLiveId(null)}
            className="inline-flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-sm font-semibold hover:bg-[var(--pg-hover)]"
          >
            <ArrowLeft className="h-4 w-4" /> Back to Live
          </button>
          {isHost && (
            <button
              type="button"
              onClick={() => endLiveStream(activeStream.id)}
              className="rounded-lg bg-[#E5484D] px-3.5 py-1.5 text-xs font-semibold text-white hover:opacity-90"
            >
              End Broadcast
            </button>
          )}
        </div>

        <div className="grid gap-4 lg:grid-cols-[1fr_340px]">
          {/* Stage */}
          <div
            className="relative flex aspect-video min-h-[340px] flex-col justify-between overflow-hidden rounded-2xl border border-[var(--pg-border)] text-white shadow-xl"
            style={{ background: activeStream.bgGradient }}
          >
            {activeStream.thumbnailUrl && (
              <img
                src={activeStream.thumbnailUrl}
                alt={activeStream.title}
                style={{ filter: effect.filter }}
                className="absolute inset-0 h-full w-full object-cover transition-all duration-300"
              />
            )}
            <div className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/55 via-transparent to-black/75" />

            {/* Top Bar */}
            <div className="relative z-10 flex items-center justify-between p-4">
              <div className="flex items-center gap-2.5">
                <Avatar
                  name={activeStream.hostDisplayName}
                  color={activeStream.hostAvatarColor}
                  size="sm"
                />
                <div>
                  <div className="flex items-center gap-2">
                    <span className="text-sm font-bold">{activeStream.hostDisplayName}</span>
                    <span className="rounded bg-[#E5484D] px-1.5 py-0.5 text-[10px] font-bold uppercase tracking-wider text-white">
                      Live
                    </span>
                  </div>
                  <div className="text-xs text-white/80">@{activeStream.hostUsername}</div>
                </div>
              </div>
              <div className="flex items-center gap-2">
                <span className="font-mono-num inline-flex items-center gap-1 rounded-full bg-black/50 px-3 py-1 text-xs font-semibold backdrop-blur-xs">
                  <Eye className="h-3.5 w-3.5" /> {formatCount(activeStream.viewerCount)}
                </span>
                <button
                  type="button"
                  onClick={() => setShowEffects((v) => !v)}
                  className="flex h-8 w-8 items-center justify-center rounded-full bg-black/50 backdrop-blur-xs hover:bg-black/70"
                  title="Visual effects"
                >
                  <Sparkles className="h-4 w-4" />
                </button>
              </div>
            </div>

            {/* Gift Burst Banner */}
            {giftBanner && (
              <div className="animate-gift-pop relative z-20 mx-4 flex w-fit items-center gap-2.5 rounded-full border border-white/25 bg-black/65 px-4 py-2 backdrop-blur-md">
                <span className="text-2xl">{giftBanner.emoji}</span>
                <div>
                  <div className="text-xs font-bold">{currentUser.displayName} sent {giftBanner.name}</div>
                  <div className="font-mono-num text-[11px] text-white/75">{giftBanner.points} pts</div>
                </div>
              </div>
            )}

            {/* Effects Bar */}
            {showEffects && (
              <div className="relative z-20 mx-4 flex flex-wrap gap-1.5 rounded-xl bg-black/65 p-2 backdrop-blur-md">
                {VISUAL_EFFECTS.map((ef) => (
                  <button
                    key={ef.id}
                    type="button"
                    onClick={() => setLiveEffect(activeStream.id, ef.id)}
                    className={`rounded-lg px-2.5 py-1 text-xs font-semibold ${
                      activeStream.visualEffectId === ef.id
                        ? 'bg-[var(--pg-brand)] text-white'
                        : 'text-white/80 hover:bg-white/15'
                    }`}
                  >
                    {ef.label}
                  </button>
                ))}
              </div>
            )}

            {/* Floating Hearts */}
            <div className="pointer-events-none absolute bottom-16 right-6 z-20">
              {floatingHearts.map((id) => (
                <Heart
                  key={id}
                  className="animate-float-up absolute bottom-0 right-0 h-7 w-7 fill-[#E5484D] text-[#E5484D]"
                />
              ))}
            </div>

            {/* Bottom Stream Info */}
            <div className="relative z-10 flex items-end justify-between gap-3 p-4">
              <div className="min-w-0">
                <h2 className="truncate text-lg font-bold">{activeStream.title}</h2>
                <p className="line-clamp-1 text-xs text-white/80">{activeStream.description}</p>
              </div>
              <div className="flex shrink-0 items-center gap-2">
                {activeStream.allowGifts && (
                  <button
                    type="button"
                    onClick={() => setShowGifts(true)}
                    className="pg-gradient inline-flex items-center gap-1.5 rounded-full px-3.5 py-2 text-xs font-semibold text-white"
                  >
                    <Gift className="h-4 w-4" /> Send Gift
                  </button>
                )}
                <button
                  type="button"
                  onClick={triggerHeart}
                  className="flex h-9 w-9 items-center justify-center rounded-full bg-white/20 backdrop-blur-xs hover:bg-white/30"
                  aria-label="Send heart"
                >
                  <Heart className="h-4.5 w-4.5 fill-[#E5484D] text-[#E5484D]" />
                </button>
              </div>
            </div>
          </div>

          {/* Live Chat Panel */}
          <div className="flex h-[440px] flex-col overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] lg:h-auto">
            <div className="border-b border-[var(--pg-border)] px-4 py-3 text-sm font-bold">
              Live Chat
            </div>
            <div className="flex-1 space-y-2.5 overflow-y-auto p-4">
              {activeStream.messages.map((m) => (
                <div
                  key={m.id}
                  className={`rounded-xl px-3 py-2 text-sm ${
                    m.isGift
                      ? 'border border-[var(--pg-brand)]/35 bg-[var(--pg-brand-soft)]'
                      : 'bg-[var(--pg-surface-alt)]'
                  }`}
                >
                  <span className="font-bold" style={{ color: m.senderColor }}>
                    {m.senderName}{' '}
                  </span>
                  <span className="text-[var(--pg-text)]">
                    {m.isGift && m.giftEmoji ? `${m.giftEmoji} ` : ''}
                    {m.text}
                  </span>
                </div>
              ))}
            </div>
            <form
              onSubmit={(e) => {
                e.preventDefault();
                if (!chatText.trim()) return;
                sendLiveChat(activeStream.id, chatText);
                setChatText('');
              }}
              className="flex items-center gap-2 border-t border-[var(--pg-border)] p-3"
            >
              <input
                type="text"
                value={chatText}
                onChange={(e) => setChatText(e.target.value)}
                placeholder="Say something..."
                className="flex-1 rounded-full border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
              />
              <button
                type="submit"
                disabled={!chatText.trim()}
                className="pg-gradient flex h-9 w-9 items-center justify-center rounded-full text-white disabled:opacity-40"
              >
                <Send className="h-4 w-4" />
              </button>
            </form>
          </div>
        </div>

        {/* Gift Catalog Modal (exact 16 items from live_gift_catalog.dart) */}
        <Modal open={showGifts} onClose={() => setShowGifts(false)} title="Send a Gift" maxWidth="max-w-lg">
          <div className="p-5">
            <p className="mb-4 text-xs text-[var(--pg-text-secondary)]">
              Choose a virtual gift to animate it live for everyone watching.
            </p>
            <div className="grid grid-cols-3 gap-2.5 sm:grid-cols-4">
              {LIVE_GIFT_CATALOG.map((gift) => (
                <button
                  key={gift.id}
                  type="button"
                  onClick={() => handleSendGift(gift)}
                  className="flex flex-col items-center rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] p-3 text-center transition-colors hover:border-[var(--pg-brand)]"
                >
                  <span className="text-3xl">{gift.emoji}</span>
                  <span className="mt-1 truncate text-xs font-bold">{gift.name}</span>
                  <span className="font-mono-num text-[11px] text-[var(--pg-text-muted)]">
                    {gift.points} pts
                  </span>
                </button>
              ))}
            </div>
          </div>
        </Modal>
      </div>
    );
  }

  // Directory View
  const filtered = liveStreams.filter((s) => {
    if (s.status === 'ended') return false;
    if (category === 'forYou') return true;
    return s.category === category;
  });
  const liveNow = filtered.filter((s) => s.status === 'live');
  const scheduled = filtered.filter((s) => s.status === 'scheduled');

  return (
    <div className="space-y-5 px-3 py-4 sm:px-0">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Live Streams</h1>
          <p className="text-xs text-[var(--pg-text-muted)]">
            {liveNow.length} live now · {scheduled.length} upcoming
          </p>
        </div>
        <button
          type="button"
          onClick={() => setShowGoLive(true)}
          className="pg-gradient inline-flex items-center gap-2 rounded-xl px-4 py-2.5 text-sm font-semibold text-white"
        >
          <Radio className="h-4 w-4" /> Go Live
        </button>
      </div>

      {/* Category Filter */}
      <div className="pg-scrollbar-hide flex gap-1.5 overflow-x-auto rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {CATEGORIES.map((c) => (
          <button
            key={c.id}
            type="button"
            onClick={() => setCategory(c.id)}
            className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold whitespace-nowrap ${
              category === c.id
                ? 'bg-[var(--pg-brand)] text-white'
                : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]'
            }`}
          >
            {c.label}
          </button>
        ))}
      </div>

      {/* Live Now Grid */}
      {liveNow.length > 0 && (
        <section className="space-y-3">
          <h2 className="text-sm font-bold text-[var(--pg-text-secondary)]">Live Now</h2>
          <div className="grid gap-4 sm:grid-cols-2">
            {liveNow.map((stream) => (
              <button
                key={stream.id}
                type="button"
                onClick={() => setActiveLiveId(stream.id)}
                className="group overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] text-left transition-colors hover:border-[var(--pg-brand)]"
              >
                <div
                  className="relative aspect-video w-full overflow-hidden"
                  style={{ background: stream.bgGradient }}
                >
                  {stream.thumbnailUrl && (
                    <img
                      src={stream.thumbnailUrl}
                      alt={stream.title}
                      className="h-full w-full object-cover transition-transform duration-300 group-hover:scale-105"
                    />
                  )}
                  <div className="absolute inset-0 bg-gradient-to-t from-black/70 via-transparent to-transparent" />
                  <div className="absolute left-3 top-3 flex items-center gap-2">
                    <span className="rounded bg-[#E5484D] px-2 py-0.5 text-[10px] font-bold uppercase tracking-wider text-white">
                      Live
                    </span>
                    <span className="font-mono-num rounded bg-black/55 px-2 py-0.5 text-[11px] font-semibold text-white">
                      {formatCount(stream.viewerCount)} watching
                    </span>
                  </div>
                </div>
                <div className="flex items-start gap-3 p-3.5">
                  <Avatar name={stream.hostDisplayName} color={stream.hostAvatarColor} size="sm" />
                  <div className="min-w-0 flex-1">
                    <div className="truncate font-bold">{stream.title}</div>
                    <div className="truncate text-xs text-[var(--pg-text-muted)]">
                      {stream.hostDisplayName} · {stream.category}
                    </div>
                  </div>
                </div>
              </button>
            ))}
          </div>
        </section>
      )}

      {/* Scheduled Grid */}
      {scheduled.length > 0 && (
        <section className="space-y-3">
          <h2 className="text-sm font-bold text-[var(--pg-text-secondary)]">Scheduled Streams</h2>
          <div className="grid gap-4 sm:grid-cols-2">
            {scheduled.map((stream) => (
              <div
                key={stream.id}
                className="flex flex-col overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)]"
              >
                <div
                  className="relative aspect-video w-full overflow-hidden"
                  style={{ background: stream.bgGradient }}
                >
                  {stream.thumbnailUrl && (
                    <img
                      src={stream.thumbnailUrl}
                      alt={stream.title}
                      className="h-full w-full object-cover opacity-90"
                    />
                  )}
                  <div className="absolute inset-0 bg-black/25" />
                  <div className="absolute left-3 top-3 inline-flex items-center gap-1 rounded bg-black/65 px-2 py-1 text-[11px] font-semibold text-white">
                    <Calendar className="h-3 w-3" /> Upcoming
                  </div>
                </div>
                <div className="flex items-center justify-between gap-3 p-3.5">
                  <div className="min-w-0">
                    <div className="truncate font-bold">{stream.title}</div>
                    <div className="truncate text-xs text-[var(--pg-text-muted)]">
                      {stream.hostDisplayName} · {stream.category}
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => toast(`Reminder set for "${stream.title}"`)}
                    className="shrink-0 rounded-lg border border-[var(--pg-border)] px-3 py-1.5 text-xs font-semibold hover:bg-[var(--pg-hover)]"
                  >
                    Remind Me
                  </button>
                </div>
              </div>
            ))}
          </div>
        </section>
      )}

      {/* Go Live Studio Modal */}
      <Modal open={showGoLive} onClose={() => setShowGoLive(false)} title="Go Live Studio" maxWidth="max-w-md">
        <form onSubmit={handleGoLive} className="space-y-4 p-5">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--pg-text-secondary)]">
              Stream Title
            </label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              placeholder="e.g. Evening Q&A & Live Editing"
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--pg-text-secondary)]">
              Description
            </label>
            <textarea
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              rows={2}
              placeholder="Let viewers know what you're streaming..."
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
          </div>
          <div className="flex items-center justify-between gap-3">
            <select
              value={streamCat}
              onChange={(e) => setStreamCat(e.target.value as LiveStreamCategory)}
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm"
            >
              {CATEGORIES.filter((c) => c.id !== 'forYou').map((c) => (
                <option key={c.id} value={c.id}>{c.label}</option>
              ))}
            </select>
            <label className="inline-flex cursor-pointer items-center gap-2 text-sm font-medium">
              <input
                type="checkbox"
                checked={allowGifts}
                onChange={(e) => setAllowGifts(e.target.checked)}
                className="h-4 w-4 accent-[var(--pg-brand)]"
              />
              Allow Gifts
            </label>
          </div>
          <button
            type="submit"
            disabled={!title.trim()}
            className="pg-gradient flex w-full items-center justify-center gap-2 rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            <Radio className="h-4 w-4" /> Start Live Stream
          </button>
        </form>
      </Modal>
    </div>
  );
};
