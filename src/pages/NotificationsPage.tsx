import React, { useState } from 'react';
import {
  AtSign,
  Bell,
  CheckCheck,
  Heart,
  MessageCircle,
  Radio,
  UserPlus,
} from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import type { NotificationType } from '../types/postgram';
import { Avatar } from '../components/ui/Avatar';
import { formatRelativeTime } from '../lib/utils';

const FILTERS: Array<{ id: 'all' | 'unread' | NotificationType; label: string }> = [
  { id: 'all', label: 'All' },
  { id: 'unread', label: 'Unread' },
  { id: 'mention', label: 'Mentions' },
  { id: 'like', label: 'Likes' },
  { id: 'comment', label: 'Comments' },
  { id: 'follow', label: 'Follows' },
  { id: 'live', label: 'Live' },
];

export const NotificationsPage: React.FC = () => {
  const {
    notifications,
    unreadNotificationsCount,
    markAllNotificationsRead,
    markNotificationRead,
    navigate,
    setActivePostId,
    setActiveLiveId,
  } = usePostgram();

  const [filter, setFilter] = useState<'all' | 'unread' | NotificationType>('all');

  const items = notifications.filter((n) => {
    if (filter === 'all') return true;
    if (filter === 'unread') return !n.isRead;
    return n.type === filter;
  });

  const renderIcon = (type: NotificationType) => {
    switch (type) {
      case 'like':
        return <Heart className="h-4 w-4 fill-[#E5484D] text-[#E5484D]" />;
      case 'comment':
        return <MessageCircle className="h-4 w-4 text-[#3E9BFF]" />;
      case 'follow':
        return <UserPlus className="h-4 w-4 text-[#2FBF71]" />;
      case 'mention':
        return <AtSign className="h-4 w-4 text-[var(--pg-brand)]" />;
      case 'live':
        return <Radio className="h-4 w-4 text-[#E5484D]" />;
      default:
        return <Bell className="h-4 w-4 text-[var(--pg-brand)]" />;
    }
  };

  return (
    <div className="space-y-4 px-3 py-4 sm:px-0">
      <div className="flex items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold tracking-tight">Notifications</h1>
          <p className="font-mono-num text-xs text-[var(--pg-text-muted)]">
            {unreadNotificationsCount} unread
          </p>
        </div>
        {unreadNotificationsCount > 0 && (
          <button
            type="button"
            onClick={markAllNotificationsRead}
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--pg-border)] px-3 py-1.5 text-xs font-semibold hover:bg-[var(--pg-hover)]"
          >
            <CheckCheck className="h-4 w-4" /> Mark all read
          </button>
        )}
      </div>

      <div className="pg-scrollbar-hide flex gap-1 overflow-x-auto rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface)] p-1">
        {FILTERS.map((f) => (
          <button
            key={f.id}
            type="button"
            onClick={() => setFilter(f.id)}
            className={`shrink-0 rounded-lg px-3 py-1.5 text-xs font-semibold whitespace-nowrap ${
              filter === f.id
                ? 'bg-[var(--pg-brand)] text-white'
                : 'text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]'
            }`}
          >
            {f.label}
          </button>
        ))}
      </div>

      <div className="divide-y divide-[var(--pg-border)] overflow-hidden rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)]">
        {items.length === 0 ? (
          <div className="p-10 text-center text-sm text-[var(--pg-text-muted)]">
            No notifications in this filter.
          </div>
        ) : (
          items.map((n) => (
            <button
              key={n.id}
              type="button"
              onClick={() => {
                markNotificationRead(n.id);
                if (n.targetRoute === 'live' && n.targetId) {
                  setActiveLiveId(n.targetId);
                  navigate('live');
                } else if (n.targetRoute === 'home' && n.targetId) {
                  navigate('home');
                  setActivePostId(n.targetId);
                } else {
                  navigate(n.targetRoute, { profileUid: n.targetId });
                }
              }}
              className={`flex w-full items-start gap-3 p-4 text-left transition-colors hover:bg-[var(--pg-hover)] ${
                !n.isRead ? 'bg-[var(--pg-brand-soft)]/50' : ''
              }`}
            >
              <div className="relative">
                <Avatar name={n.actorDisplayName} color={n.actorAvatarColor} size="md" />
                <span className="absolute -bottom-0.5 -right-0.5 flex h-5 w-5 items-center justify-center rounded-full border-2 border-[var(--pg-card)] bg-[var(--pg-surface)]">
                  {renderIcon(n.type)}
                </span>
              </div>
              <div className="min-w-0 flex-1">
                <p className="text-sm leading-snug">
                  <span className="font-bold">{n.actorDisplayName}</span>{' '}
                  <span className="text-[var(--pg-text-secondary)]">{n.previewText}</span>
                </p>
                <span className="mt-1 block text-xs text-[var(--pg-text-muted)]">
                  {formatRelativeTime(n.createdAt)}
                </span>
              </div>
              {!n.isRead && (
                <span className="mt-2 h-2.5 w-2.5 shrink-0 rounded-full bg-[var(--pg-brand)]" />
              )}
            </button>
          ))
        )}
      </div>
    </div>
  );
};
