import React, { useState } from 'react';
import {
  Calendar,
  FileEdit,
  Globe,
  Link as LinkIcon,
  MapPin,
  MessageSquare,
  Settings,
} from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { Avatar } from '../components/ui/Avatar';
import { VerifiedBadge } from '../components/ui/VerifiedBadge';
import { FeedPostCard } from '../components/feed/FeedPostCard';
import { Modal } from '../components/ui/Modal';
import { formatCount } from '../lib/utils';

type ProfileTab = 'posts' | 'media' | 'saved' | 'drafts' | 'scheduled';

export const ProfilePage: React.FC = () => {
  const {
    users,
    currentUser,
    activeProfileUid,
    posts,
    highlights,
    followingUids,
    toggleFollow,
    updateProfile,
    publishDraft,
    startConversation,
    navigate,
  } = usePostgram();

  const targetUid = activeProfileUid ?? currentUser.uid;
  const profile = users.find((u) => u.uid === targetUid) ?? currentUser;
  const isOwn = profile.uid === currentUser.uid;
  const isFollowing = followingUids.includes(profile.uid);

  const [tab, setTab] = useState<ProfileTab>('posts');
  const [showEdit, setShowEdit] = useState(false);
  const [displayName, setDisplayName] = useState(profile.displayName);
  const [bio, setBio] = useState(profile.bio ?? '');
  const [location, setLocation] = useState(profile.location ?? '');
  const [website, setWebsite] = useState(profile.website ?? '');

  const userPosts = posts.filter((p) => p.authorUid === profile.uid && !p.isDraft && !p.scheduledFor);
  const mediaPosts = userPosts.filter((p) => p.mediaUrls.length > 0);
  const savedPosts = posts.filter((p) => p.savedByUids.includes(currentUser.uid));
  const drafts = posts.filter((p) => p.authorUid === currentUser.uid && p.isDraft);
  const scheduled = posts.filter((p) => p.authorUid === currentUser.uid && p.scheduledFor);

  const openEdit = () => {
    setDisplayName(profile.displayName);
    setBio(profile.bio ?? '');
    setLocation(profile.location ?? '');
    setWebsite(profile.website ?? '');
    setShowEdit(true);
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    updateProfile({ displayName, bio, location, website });
    setShowEdit(false);
  };

  const tabs: Array<{ id: ProfileTab; label: string }> = isOwn
    ? [
        { id: 'posts', label: 'Posts' },
        { id: 'media', label: 'Media' },
        { id: 'saved', label: 'Saved' },
        { id: 'drafts', label: `Drafts (${drafts.length})` },
        { id: 'scheduled', label: `Scheduled (${scheduled.length})` },
      ]
    : [
        { id: 'posts', label: 'Posts' },
        { id: 'media', label: 'Media' },
      ];

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      {/* Header Card */}
      <div className="overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)]">
        <div
          className="h-32 w-full sm:h-40"
          style={{
            background:
              profile.coverGradient ??
              'linear-gradient(135deg, #2b0b6b 0%, #6425ed 60%, #8e54ff 100%)',
          }}
        />
        <div className="px-5 pb-5">
          <div className="-mt-10 flex items-end justify-between gap-3">
            <div className="rounded-full border-4 border-[var(--pg-card)]">
              <Avatar name={profile.displayName} color={profile.avatarColor} size="xl" />
            </div>
            <div className="flex items-center gap-2 pb-1">
              {isOwn ? (
                <>
                  <button
                    type="button"
                    onClick={openEdit}
                    className="rounded-xl border border-[var(--pg-border)] px-4 py-2 text-xs font-semibold hover:bg-[var(--pg-hover)]"
                  >
                    Edit Profile
                  </button>
                  <button
                    type="button"
                    onClick={() => navigate('settings')}
                    className="flex h-9 w-9 items-center justify-center rounded-xl border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]"
                    aria-label="Settings"
                  >
                    <Settings className="h-4 w-4" />
                  </button>
                </>
              ) : (
                <>
                  <button
                    type="button"
                    onClick={() => startConversation(profile.uid)}
                    className="flex h-9 w-9 items-center justify-center rounded-xl border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]"
                    aria-label="Message"
                  >
                    <MessageSquare className="h-4 w-4" />
                  </button>
                  <button
                    type="button"
                    onClick={() => toggleFollow(profile.uid)}
                    className={`rounded-xl px-4 py-2 text-xs font-semibold ${
                      isFollowing
                        ? 'border border-[var(--pg-border)] hover:bg-[var(--pg-hover)]'
                        : 'bg-[var(--pg-brand)] text-white hover:bg-[var(--pg-brand-hover)]'
                    }`}
                  >
                    {isFollowing ? 'Following' : 'Follow'}
                  </button>
                </>
              )}
            </div>
          </div>

          <div className="mt-3">
            <div className="flex items-center gap-1.5">
              <h1 className="text-xl font-extrabold">{profile.displayName}</h1>
              {profile.isVerified && <VerifiedBadge className="h-4.5 w-4.5" />}
            </div>
            <div className="text-sm text-[var(--pg-text-muted)]">@{profile.username}</div>
            {profile.bio && (
              <p className="mt-2.5 max-w-xl text-sm leading-relaxed">{profile.bio}</p>
            )}
            <div className="mt-2.5 flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-[var(--pg-text-muted)]">
              {profile.location && (
                <span className="inline-flex items-center gap-1">
                  <MapPin className="h-3.5 w-3.5" /> {profile.location}
                </span>
              )}
              {profile.website && (
                <span className="inline-flex items-center gap-1 text-[var(--pg-brand)]">
                  <LinkIcon className="h-3.5 w-3.5" /> {profile.website.replace(/^https?:\/\//, '')}
                </span>
              )}
              {profile.isPrivate && (
                <span className="inline-flex items-center gap-1">
                  <Globe className="h-3.5 w-3.5" /> Private account
                </span>
              )}
            </div>

            <div className="mt-4 flex items-center gap-5 text-sm">
              <span>
                <strong className="font-mono-num font-bold">{formatCount(userPosts.length)}</strong>{' '}
                <span className="text-[var(--pg-text-muted)]">Posts</span>
              </span>
              <span>
                <strong className="font-mono-num font-bold">
                  {formatCount(profile.followersCount)}
                </strong>{' '}
                <span className="text-[var(--pg-text-muted)]">Followers</span>
              </span>
              <span>
                <strong className="font-mono-num font-bold">
                  {formatCount(profile.followingCount)}
                </strong>{' '}
                <span className="text-[var(--pg-text-muted)]">Following</span>
              </span>
            </div>
          </div>

          {/* Story Highlights */}
          {isOwn && (
            <div className="pg-scrollbar-hide mt-5 flex gap-4 overflow-x-auto border-t border-[var(--pg-border)] pt-4">
              {highlights.map((hl) => (
                <div key={hl.id} className="flex shrink-0 flex-col items-center gap-1.5">
                  <div
                    className="flex h-12 w-12 items-center justify-center rounded-full border-2 border-[var(--pg-border)] text-xs font-bold text-white"
                    style={{ backgroundColor: hl.color }}
                  >
                    {hl.count}
                  </div>
                  <span className="text-[11px] font-medium text-[var(--pg-text-secondary)]">
                    {hl.title}
                  </span>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Tabs */}
      <div className="pg-scrollbar-hide flex gap-1 overflow-x-auto rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {tabs.map((item) => (
          <button
            key={item.id}
            type="button"
            onClick={() => setTab(item.id)}
            className={`shrink-0 rounded-lg px-3.5 py-1.5 text-xs font-semibold whitespace-nowrap ${
              tab === item.id
                ? 'bg-[var(--pg-brand)] text-white'
                : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]'
            }`}
          >
            {item.label}
          </button>
        ))}
      </div>

      {/* Tab Content */}
      {tab === 'posts' && (
        <div className="space-y-3.5">
          {userPosts.length === 0 ? (
            <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
              No published posts yet.
            </div>
          ) : (
            userPosts.map((p) => <FeedPostCard key={p.id} post={p} />)
          )}
        </div>
      )}

      {tab === 'media' &&
        (mediaPosts.length === 0 ? (
          <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
            No media posts yet.
          </div>
        ) : (
          <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-3">
            {mediaPosts.map((p) => (
              <img
                key={p.id}
                src={p.mediaUrls[0]}
                alt={p.content}
                className="aspect-square w-full rounded-xl border border-[var(--pg-border)] object-cover"
              />
            ))}
          </div>
        ))}

      {tab === 'saved' && (
        <div className="space-y-3.5">
          {savedPosts.length === 0 ? (
            <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
              No saved posts.
            </div>
          ) : (
            savedPosts.map((p) => <FeedPostCard key={p.id} post={p} />)
          )}
        </div>
      )}

      {tab === 'drafts' && (
        <div className="space-y-3">
          {drafts.length === 0 ? (
            <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
              No drafts saved.
            </div>
          ) : (
            drafts.map((d) => (
              <div
                key={d.id}
                className="flex items-start justify-between gap-4 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4"
              >
                <div className="min-w-0">
                  <div className="mb-1 inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--pg-text-muted)]">
                    <FileEdit className="h-3.5 w-3.5" /> Draft
                  </div>
                  <p className="text-sm">{d.content}</p>
                </div>
                <button
                  type="button"
                  onClick={() => publishDraft(d.id)}
                  className="shrink-0 rounded-lg bg-[var(--pg-brand)] px-3.5 py-1.5 text-xs font-semibold text-white"
                >
                  Publish
                </button>
              </div>
            ))
          )}
        </div>
      )}

      {tab === 'scheduled' && (
        <div className="space-y-3">
          {scheduled.length === 0 ? (
            <div className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-10 text-center text-sm text-[var(--pg-text-muted)]">
              No scheduled posts.
            </div>
          ) : (
            scheduled.map((s) => (
              <div
                key={s.id}
                className="flex items-start justify-between gap-4 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4"
              >
                <div>
                  <div className="mb-1 inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--pg-brand)]">
                    <Calendar className="h-3.5 w-3.5" /> Scheduled for{' '}
                    {s.scheduledFor ? new Date(s.scheduledFor).toLocaleString() : 'later'}
                  </div>
                  <p className="text-sm">{s.content}</p>
                </div>
                <button
                  type="button"
                  onClick={() => publishDraft(s.id)}
                  className="shrink-0 rounded-lg border border-[var(--pg-border)] px-3 py-1.5 text-xs font-semibold hover:bg-[var(--pg-hover)]"
                >
                  Post Now
                </button>
              </div>
            ))
          )}
        </div>
      )}

      {/* Edit Profile Modal */}
      <Modal open={showEdit} onClose={() => setShowEdit(false)} title="Edit Profile" maxWidth="max-w-md">
        <form onSubmit={handleSave} className="space-y-3.5 p-5">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--pg-text-secondary)]">
              Display Name
            </label>
            <input
              type="text"
              value={displayName}
              onChange={(e) => setDisplayName(e.target.value)}
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--pg-text-secondary)]">
              Bio
            </label>
            <textarea
              value={bio}
              onChange={(e) => setBio(e.target.value)}
              rows={3}
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3.5 py-2.5 text-sm"
            />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <input
              type="text"
              value={location}
              onChange={(e) => setLocation(e.target.value)}
              placeholder="Location"
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm"
            />
            <input
              type="text"
              value={website}
              onChange={(e) => setWebsite(e.target.value)}
              placeholder="Website"
              className="rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-3 py-2 text-sm"
            />
          </div>
          <button
            type="submit"
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white"
          >
            Save Changes
          </button>
        </form>
      </Modal>
    </div>
  );
};
