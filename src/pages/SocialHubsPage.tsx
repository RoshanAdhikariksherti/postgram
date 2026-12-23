import React, { useState } from 'react';
import { Globe, Lock, Plus, Podcast, Users } from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { CHANNEL_CATEGORIES } from '../data/seed';
import { Modal } from '../components/ui/Modal';
import { formatCount } from '../lib/utils';

export const GroupsPage: React.FC = () => {
  const { groups, currentUser, toggleJoinGroup, createGroup } = usePostgram();
  const [showCreate, setShowCreate] = useState(false);
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [category, setCategory] = useState('Photography');
  const [privacy, setPrivacy] = useState<'Public' | 'Private'>('Public');
  const [approval, setApproval] = useState(false);

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    createGroup(name, description, category, privacy, approval);
    setName('');
    setDescription('');
    setShowCreate(false);
  };

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Groups</h1>
          <p className="text-xs text-[var(--pg-text-muted)]">
            Topic-focused rooms with open or approval-gated joining
          </p>
        </div>
        <button
          type="button"
          onClick={() => setShowCreate(true)}
          className="pg-gradient inline-flex items-center gap-1.5 rounded-xl px-3.5 py-2 text-xs font-semibold text-white"
        >
          <Plus className="h-4 w-4" /> New Group
        </button>
      </div>

      <div className="space-y-3">
        {groups.map((g) => {
          const isMember = g.memberUids.includes(currentUser.uid);
          const isRequested = g.requestedUids.includes(currentUser.uid);
          return (
            <div
              key={g.id}
              className="flex items-start gap-3.5 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4"
            >
              <div
                className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl text-white"
                style={{ backgroundColor: g.accentColor }}
              >
                <Users className="h-6 w-6" />
              </div>
              <div className="min-w-0 flex-1">
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="flex items-center gap-1.5 font-bold">
                      <span>{g.name}</span>
                      {g.privacy === 'Private' && <Lock className="h-3.5 w-3.5 text-[var(--pg-text-muted)]" />}
                    </div>
                    <div className="text-xs text-[var(--pg-text-muted)]">
                      {g.category} · {g.privacy} ·{' '}
                      <span className="font-mono-num">{g.memberUids.length} members</span>
                      {g.memberApproval ? ' · Approval required' : ''}
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => toggleJoinGroup(g.id)}
                    className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold ${
                      isMember || isRequested
                        ? 'border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]'
                        : 'bg-[var(--pg-brand)] text-white hover:bg-[var(--pg-brand-hover)]'
                    }`}
                  >
                    {isMember ? 'Joined' : isRequested ? 'Requested' : g.memberApproval ? 'Request' : 'Join'}
                  </button>
                </div>
                <p className="mt-2 text-sm text-[var(--pg-text-secondary)]">{g.description}</p>
                <p className="mt-1.5 text-xs text-[var(--pg-text-muted)]">Latest: {g.lastMessage}</p>
              </div>
            </div>
          );
        })}
      </div>

      <Modal open={showCreate} onClose={() => setShowCreate(false)} title="Create Group" maxWidth="max-w-md">
        <form onSubmit={handleCreate} className="space-y-3.5 p-5">
          <input
            type="text"
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Group name"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <textarea
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            rows={2}
            placeholder="What is this group about?"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <div className="grid grid-cols-2 gap-3">
            <select
              value={category}
              onChange={(e) => setCategory(e.target.value)}
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm"
            >
              <option>Photography</option>
              <option>Music</option>
              <option>Design</option>
              <option>Technology</option>
              <option>General</option>
            </select>
            <select
              value={privacy}
              onChange={(e) => setPrivacy(e.target.value as 'Public' | 'Private')}
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm"
            >
              <option value="Public">Public</option>
              <option value="Private">Private</option>
            </select>
          </div>
          <label className="inline-flex cursor-pointer items-center gap-2 text-sm">
            <input
              type="checkbox"
              checked={approval}
              onChange={(e) => setApproval(e.target.checked)}
              className="h-4 w-4 accent-[var(--pg-brand)]"
            />
            Require admin approval to join
          </label>
          <button
            type="submit"
            disabled={!name.trim()}
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            Create Group
          </button>
        </form>
      </Modal>
    </div>
  );
};

export const ChannelsPage: React.FC = () => {
  const { channels, toggleSubscribeChannel, createChannel } = usePostgram();
  const [cat, setCat] = useState('All');
  const [showCreate, setShowCreate] = useState(false);
  const [name, setName] = useState('');
  const [username, setUsername] = useState('');
  const [description, setDescription] = useState('');
  const [category, setCategory] = useState('Technology');

  const visible = channels.filter((c) => cat === 'All' || c.category === cat);

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    createChannel(name, username, description, category);
    setName('');
    setUsername('');
    setDescription('');
    setShowCreate(false);
  };

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Channels</h1>
          <p className="text-xs text-[var(--pg-text-muted)]">
            One-to-many broadcast feeds from creators and teams
          </p>
        </div>
        <button
          type="button"
          onClick={() => setShowCreate(true)}
          className="pg-gradient inline-flex items-center gap-1.5 rounded-xl px-3.5 py-2 text-xs font-semibold text-white"
        >
          <Plus className="h-4 w-4" /> New Channel
        </button>
      </div>

      <div className="pg-scrollbar-hide flex gap-1.5 overflow-x-auto rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {['All', ...CHANNEL_CATEGORIES].slice(0, 7).map((c) => (
          <button
            key={c}
            type="button"
            onClick={() => setCat(c)}
            className={`shrink-0 rounded-lg px-3 py-1.5 text-xs font-semibold whitespace-nowrap ${
              cat === c ? 'bg-[var(--pg-brand)] text-white' : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]'
            }`}
          >
            {c}
          </button>
        ))}
      </div>

      <div className="space-y-3">
        {visible.map((ch) => (
          <div
            key={ch.id}
            className="flex items-start gap-3.5 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4"
          >
            <div
              className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl text-white"
              style={{ backgroundColor: ch.accentColor }}
            >
              <Podcast className="h-6 w-6" />
            </div>
            <div className="min-w-0 flex-1">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <div className="font-bold">{ch.name}</div>
                  <div className="text-xs text-[var(--pg-text-muted)]">
                    @{ch.channelUsername} · {ch.category} ·{' '}
                    <span className="font-mono-num">{formatCount(ch.subscribersCount)} subscribers</span>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => toggleSubscribeChannel(ch.id)}
                  className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold ${
                    ch.isSubscribed
                      ? 'border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]'
                      : 'bg-[var(--pg-brand)] text-white hover:bg-[var(--pg-brand-hover)]'
                  }`}
                >
                  {ch.isSubscribed ? 'Subscribed' : 'Subscribe'}
                </button>
              </div>
              <p className="mt-2 text-sm text-[var(--pg-text-secondary)]">{ch.description}</p>
              <p className="mt-2 rounded-lg bg-[var(--pg-surface-alt)] px-3 py-2 text-xs">
                <span className="font-semibold">Latest broadcast:</span> {ch.latestBroadcast}
              </p>
            </div>
          </div>
        ))}
      </div>

      <Modal open={showCreate} onClose={() => setShowCreate(false)} title="Create Channel" maxWidth="max-w-md">
        <form onSubmit={handleCreate} className="space-y-3.5 p-5">
          <input
            type="text"
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Channel name"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <input
            type="text"
            value={username}
            onChange={(e) => setUsername(e.target.value)}
            placeholder="@handle"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <textarea
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            rows={2}
            placeholder="Channel description"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <select
            value={category}
            onChange={(e) => setCategory(e.target.value)}
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm"
          >
            {CHANNEL_CATEGORIES.map((c) => (
              <option key={c}>{c}</option>
            ))}
          </select>
          <button
            type="submit"
            disabled={!name.trim()}
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            Create Channel
          </button>
        </form>
      </Modal>
    </div>
  );
};

export const CommunitiesPage: React.FC = () => {
  const { communities, currentUser, toggleJoinCommunity, createCommunity } = usePostgram();
  const [showCreate, setShowCreate] = useState(false);
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [topics, setTopics] = useState('');

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    createCommunity(
      name,
      description,
      topics.split(',').map((t) => t.trim()).filter(Boolean)
    );
    setName('');
    setDescription('');
    setTopics('');
    setShowCreate(false);
  };

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Communities</h1>
          <p className="text-xs text-[var(--pg-text-muted)]">
            Shared spaces organized by topics, roles, and rules
          </p>
        </div>
        <button
          type="button"
          onClick={() => setShowCreate(true)}
          className="pg-gradient inline-flex items-center gap-1.5 rounded-xl px-3.5 py-2 text-xs font-semibold text-white"
        >
          <Plus className="h-4 w-4" /> New Community
        </button>
      </div>

      <div className="space-y-3.5">
        {communities.map((com) => {
          const isMember = com.memberUids.includes(currentUser.uid);
          return (
            <div
              key={com.id}
              className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4.5"
            >
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <div
                    className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl text-white"
                    style={{ backgroundColor: com.accentColor }}
                  >
                    <Globe className="h-6 w-6" />
                  </div>
                  <div>
                    <h2 className="text-base font-bold">{com.name}</h2>
                    <div className="text-xs text-[var(--pg-text-muted)]">
                      {com.topics.join(' · ')} ·{' '}
                      <span className="font-mono-num">{com.memberUids.length} members</span>
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => toggleJoinCommunity(com.id)}
                  className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold ${
                    isMember
                      ? 'border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]'
                      : 'bg-[var(--pg-brand)] text-white'
                  }`}
                >
                  {isMember ? 'Joined' : 'Join'}
                </button>
              </div>
              <p className="mt-2.5 text-sm text-[var(--pg-text-secondary)]">{com.description}</p>
              {com.rules.length > 0 && (
                <div className="mt-3 border-t border-[var(--pg-border)] pt-2.5 text-xs text-[var(--pg-text-muted)]">
                  <strong className="text-[var(--pg-text)]">Rules:</strong> {com.rules.join(' · ')}
                </div>
              )}
            </div>
          );
        })}
      </div>

      <Modal open={showCreate} onClose={() => setShowCreate(false)} title="Create Community" maxWidth="max-w-md">
        <form onSubmit={handleCreate} className="space-y-3.5 p-5">
          <input
            type="text"
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Community name"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <textarea
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            rows={2}
            placeholder="Description"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <input
            type="text"
            value={topics}
            onChange={(e) => setTopics(e.target.value)}
            placeholder="Topics (comma separated, e.g. Design, Audio)"
            className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
          />
          <button
            type="submit"
            disabled={!name.trim()}
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white disabled:opacity-45"
          >
            Create Community
          </button>
        </form>
      </Modal>
    </div>
  );
};
