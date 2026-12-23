import React, { useState } from 'react';
import {
  Bell,
  Bookmark,
  Clapperboard,
  Home,
  Mail,
  Moon,
  PenSquare,
  Radio,
  RefreshCw,
  Search,
  Send,
  Settings,
  ShoppingBag,
  Store,
  Sun,
  TrendingUp,
  User,
  Users,
  Podcast,
  Globe,
  Monitor,
  Menu,
  X,
} from 'lucide-react';
import { usePostgram } from '../../context/PostgramContext';
import type { NavRoute } from '../../types/postgram';
import { Avatar } from '../ui/Avatar';
import { VerifiedBadge } from '../ui/VerifiedBadge';
import { formatCount } from '../../lib/utils';

const FULL_WIDTH_ROUTES: NavRoute[] = ['reels', 'messages', 'live', 'shop', 'market'];

export const AppShell: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const {
    route,
    navigate,
    currentUser,
    users,
    followingUids,
    requestedFollowUids,
    toggleFollow,
    trending,
    unreadNotificationsCount,
    unreadMessagesCount,
    openComposer,
    cycleTheme,
    settings,
    cartCount,
    toast,
  } = usePostgram();

  const [quickSearch, setQuickSearch] = useState('');
  const [mobileDrawerOpen, setMobileDrawerOpen] = useState(false);

  const isWide = FULL_WIDTH_ROUTES.includes(route);
  const suggestions = users.filter((u) => u.uid !== currentUser.uid).slice(0, 3);

  const coreNav: Array<{ id: NavRoute; label: string; icon: React.ElementType; badge?: number }> = [
    { id: 'home', label: 'Home', icon: Home },
    { id: 'trending', label: 'Trending', icon: TrendingUp },
    { id: 'reels', label: 'Reels', icon: Clapperboard },
    { id: 'live', label: 'Live', icon: Radio },
    { id: 'notifications', label: 'Notifications', icon: Bell, badge: unreadNotificationsCount },
    { id: 'messages', label: 'Messages', icon: Mail, badge: unreadMessagesCount },
    { id: 'bookmarks', label: 'Bookmarks', icon: Bookmark },
    { id: 'groups', label: 'Groups', icon: Users },
    { id: 'channels', label: 'Channels', icon: Podcast },
  ];

  const businessNav: Array<{ id: NavRoute; label: string; icon: React.ElementType; badge?: number }> = [
    { id: 'shop', label: 'Shop', icon: ShoppingBag, badge: cartCount },
    { id: 'market', label: 'Market', icon: Store },
    { id: 'communities', label: 'Communities', icon: Globe },
  ];

  const accountNav: Array<{ id: NavRoute; label: string; icon: React.ElementType }> = [
    { id: 'profile', label: 'Profile', icon: User },
    { id: 'settings', label: 'Settings', icon: Settings },
  ];

  const ThemeIcon = settings.theme === 'light' ? Sun : settings.theme === 'dark' ? Moon : Monitor;

  const handleNavClick = (id: NavRoute) => {
    navigate(id);
    setMobileDrawerOpen(false);
  };

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    navigate('search');
  };

  const renderNavItem = (
    item: { id: NavRoute; label: string; icon: React.ElementType; badge?: number },
    compact = false
  ) => {
    const Icon = item.icon;
    const active = route === item.id;
    return (
      <button
        key={item.id}
        type="button"
        onClick={() => handleNavClick(item.id)}
        title={compact ? item.label : undefined}
        className={`group flex w-full items-center gap-3.5 rounded-full px-3.5 py-2.5 text-left transition-colors ${
          active
            ? 'bg-[var(--pg-brand-soft)] font-bold text-[var(--pg-brand)] dark:text-[var(--pg-brand-accent)]'
            : 'font-medium text-[var(--pg-text)] hover:bg-[var(--pg-hover)]'
        } ${compact ? 'justify-center px-0' : ''}`}
      >
        <div className="relative flex shrink-0 items-center justify-center">
          <Icon className="h-[21px] w-[21px]" strokeWidth={active ? 2.4 : 1.9} />
          {compact && !!item.badge && item.badge > 0 && (
            <span className="absolute -right-1.5 -top-1.5 flex h-4 min-w-4 items-center justify-center rounded-full bg-[#E5484D] px-1 text-[10px] font-bold text-white">
              {item.badge > 9 ? '9+' : item.badge}
            </span>
          )}
        </div>
        {!compact && <span className="flex-1 truncate text-[15px] whitespace-nowrap">{item.label}</span>}
        {!compact && !!item.badge && item.badge > 0 && (
          <span className="font-mono-num flex h-5 min-w-5 items-center justify-center rounded-full bg-[#E5484D] px-1.5 text-[11px] font-bold text-white">
            {item.badge > 99 ? '99+' : item.badge}
          </span>
        )}
      </button>
    );
  };

  return (
    <div className="flex min-h-screen w-full bg-[var(--pg-bg)] text-[var(--pg-text)]">
      {/* Desktop Left Sidebar (>=1024px) */}
      <aside className="sticky top-0 hidden h-screen w-[244px] shrink-0 flex-col border-r border-[var(--pg-border)] bg-[var(--pg-surface)] px-3 py-4 lg:flex">
        <button
          type="button"
          onClick={() => navigate('home')}
          className="mb-4 flex items-center gap-2.5 px-2 text-left"
        >
          <div className="pg-gradient flex h-9 w-9 shrink-0 items-center justify-center rounded-xl text-white shadow-sm">
            <Send className="h-4.5 w-4.5 -rotate-12" />
          </div>
          <span className="text-xl font-extrabold tracking-tight">Postgram</span>
        </button>

        <button
          type="button"
          onClick={() => openComposer(null)}
          className="pg-gradient mb-4 flex w-full items-center justify-center gap-2 rounded-xl px-4 py-2.5 text-sm font-semibold text-white shadow-sm transition-opacity hover:opacity-95"
        >
          <PenSquare className="h-4 w-4" />
          <span>New Post</span>
        </button>

        <nav className="pg-scrollbar-hide flex-1 space-y-0.5 overflow-y-auto pr-0.5">
          {coreNav.map((item) => renderNavItem(item))}

          <div className="my-3 border-t border-[var(--pg-border)]" />
          <div className="px-3.5 pb-1.5 text-xs font-bold text-[var(--pg-text-muted)]">
            Business
          </div>
          {businessNav.map((item) => renderNavItem(item))}

          <div className="my-3 border-t border-[var(--pg-border)]" />
          {accountNav.map((item) => renderNavItem(item))}
        </nav>

        <div className="mt-2 flex items-center gap-2 border-t border-[var(--pg-border)] pt-3">
          <button
            type="button"
            onClick={() => navigate('profile', { profileUid: currentUser.uid })}
            className="flex min-w-0 flex-1 items-center gap-2.5 rounded-xl p-1.5 text-left transition-colors hover:bg-[var(--pg-hover)]"
          >
            <Avatar name={currentUser.displayName} color={currentUser.avatarColor} size="sm" />
            <div className="min-w-0 flex-1">
              <div className="truncate text-sm font-semibold">{currentUser.displayName}</div>
              <div className="truncate text-xs text-[var(--pg-text-muted)]">@{currentUser.username}</div>
            </div>
          </button>
          <button
            type="button"
            onClick={cycleTheme}
            title={`Switch theme (current: ${settings.theme})`}
            aria-label="Switch theme"
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl text-[var(--pg-text-secondary)] transition-colors hover:bg-[var(--pg-hover)] hover:text-[var(--pg-text)]"
          >
            <ThemeIcon className="h-4.5 w-4.5" />
          </button>
        </div>
      </aside>

      {/* Tablet Icon Rail (640px - 1023px) */}
      <aside className="sticky top-0 hidden h-screen w-[72px] shrink-0 flex-col items-center border-r border-[var(--pg-border)] bg-[var(--pg-surface)] px-2 py-4 sm:flex lg:hidden">
        <button
          type="button"
          onClick={() => navigate('home')}
          className="pg-gradient mb-4 flex h-10 w-10 items-center justify-center rounded-xl text-white"
          aria-label="Postgram Home"
        >
          <Send className="h-5 w-5 -rotate-12" />
        </button>

        <button
          type="button"
          onClick={() => openComposer(null)}
          className="pg-gradient mb-4 flex h-10 w-10 items-center justify-center rounded-full text-white"
          title="New Post"
          aria-label="New Post"
        >
          <PenSquare className="h-4.5 w-4.5" />
        </button>

        <nav className="pg-scrollbar-hide flex w-full flex-1 flex-col gap-1 overflow-y-auto">
          {coreNav.map((item) => renderNavItem(item, true))}
          <div className="my-2 border-t border-[var(--pg-border)]" />
          {businessNav.map((item) => renderNavItem(item, true))}
          <div className="my-2 border-t border-[var(--pg-border)]" />
          {accountNav.map((item) => renderNavItem(item, true))}
        </nav>

        <button
          type="button"
          onClick={cycleTheme}
          title={`Switch theme (${settings.theme})`}
          className="mt-2 flex h-9 w-9 items-center justify-center rounded-xl text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]"
        >
          <ThemeIcon className="h-4.5 w-4.5" />
        </button>
      </aside>

      {/* Main Content Area */}
      <div className="flex min-w-0 flex-1 flex-col">
        {/* Mobile Top Header */}
        <header className="sticky top-0 z-30 flex h-14 items-center justify-between border-b border-[var(--pg-border)] bg-[var(--pg-surface)]/95 px-4 backdrop-blur-md sm:hidden">
          <div className="flex items-center gap-2.5">
            <button
              type="button"
              onClick={() => setMobileDrawerOpen(true)}
              className="flex h-9 w-9 items-center justify-center rounded-lg text-[var(--pg-text)] hover:bg-[var(--pg-hover)]"
              aria-label="Open menu"
            >
              <Menu className="h-5 w-5" />
            </button>
            <button
              type="button"
              onClick={() => navigate('home')}
              className="flex items-center gap-2"
            >
              <div className="pg-gradient flex h-7 w-7 items-center justify-center rounded-lg text-white">
                <Send className="h-3.5 w-3.5 -rotate-12" />
              </div>
              <span className="text-lg font-extrabold tracking-tight">Postgram</span>
            </button>
          </div>
          <div className="flex items-center gap-1">
            <button
              type="button"
              onClick={() => navigate('search')}
              className="flex h-9 w-9 items-center justify-center rounded-full hover:bg-[var(--pg-hover)]"
              aria-label="Search"
            >
              <Search className="h-5 w-5" />
            </button>
            <button
              type="button"
              onClick={() => openComposer(null)}
              className="pg-gradient flex h-8 w-8 items-center justify-center rounded-full text-white"
              aria-label="Create post"
            >
              <PenSquare className="h-4 w-4" />
            </button>
            <button
              type="button"
              onClick={() => navigate('notifications')}
              className="relative flex h-9 w-9 items-center justify-center rounded-full hover:bg-[var(--pg-hover)]"
              aria-label="Notifications"
            >
              <Bell className="h-5 w-5" />
              {unreadNotificationsCount > 0 && (
                <span className="absolute right-1.5 top-1.5 h-2.5 w-2.5 rounded-full border-2 border-[var(--pg-surface)] bg-[#E5484D]" />
              )}
            </button>
          </div>
        </header>

        {/* Main Viewport */}
        <main
          className={`mx-auto w-full flex-1 pb-20 sm:pb-6 ${
            isWide ? 'max-w-6xl px-0 sm:px-4' : 'max-w-[660px] px-0 sm:px-4'
          }`}
        >
          {children}
        </main>

        {/* Mobile Bottom Navigation Bar */}
        <nav className="fixed bottom-0 left-0 right-0 z-30 flex h-[60px] items-center justify-around border-t border-[var(--pg-border)] bg-[var(--pg-surface)]/95 px-2 backdrop-blur-md sm:hidden">
          {[
            { id: 'home' as NavRoute, label: 'Home', icon: Home },
            { id: 'reels' as NavRoute, label: 'Reels', icon: Clapperboard },
            { id: 'live' as NavRoute, label: 'Live', icon: Radio },
            { id: 'messages' as NavRoute, label: 'Messages', icon: Mail, badge: unreadMessagesCount },
            { id: 'profile' as NavRoute, label: 'Profile', icon: User },
          ].map((item) => {
            const Icon = item.icon;
            const active = route === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => navigate(item.id)}
                className={`relative flex flex-1 flex-col items-center justify-center gap-0.5 py-1 text-[11px] ${
                  active
                    ? 'font-bold text-[var(--pg-brand)] dark:text-[var(--pg-brand-accent)]'
                    : 'font-medium text-[var(--pg-text-secondary)]'
                }`}
              >
                <div className="relative">
                  <Icon className="h-5 w-5" strokeWidth={active ? 2.4 : 1.9} />
                  {!!item.badge && item.badge > 0 && (
                    <span className="absolute -right-2 -top-1.5 flex h-4 min-w-4 items-center justify-center rounded-full bg-[#E5484D] px-1 text-[9px] font-bold text-white">
                      {item.badge > 9 ? '9+' : item.badge}
                    </span>
                  )}
                </div>
                <span className="whitespace-nowrap">{item.label}</span>
              </button>
            );
          })}
        </nav>
      </div>

      {/* Desktop Right Discovery Panel (mirrors ResponsiveShell._DiscoveryPanel) */}
      {!isWide && (
        <aside className="sticky top-0 hidden h-screen w-[320px] shrink-0 overflow-y-auto border-l border-[var(--pg-border)] bg-[var(--pg-surface)] p-4 xl:block">
          <form onSubmit={handleSearchSubmit} className="relative mb-5">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--pg-text-muted)]" />
            <input
              type="text"
              value={quickSearch}
              onChange={(e) => setQuickSearch(e.target.value)}
              onFocus={() => navigate('search')}
              placeholder="Search Postgram"
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] py-2.5 pl-10 pr-4 text-sm text-[var(--pg-text)] placeholder:text-[var(--pg-text-muted)] focus:border-[var(--pg-brand)] focus:outline-none"
            />
          </form>

          {/* Trending Topics */}
          <section className="mb-4 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4">
            <div className="mb-3 flex items-center justify-between">
              <h3 className="text-[15px] font-bold">Trending Topics</h3>
              <button
                type="button"
                onClick={() => toast('Trending topics refreshed')}
                className="flex h-7 w-7 items-center justify-center rounded-lg text-[var(--pg-text-muted)] hover:bg-[var(--pg-hover)] hover:text-[var(--pg-text)]"
                aria-label="Refresh trending"
              >
                <RefreshCw className="h-3.5 w-3.5" />
              </button>
            </div>
            <div className="space-y-3">
              {trending.slice(0, 4).map((t) => (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => navigate('trending', { hashtag: t.tag })}
                  className="flex w-full items-start justify-between gap-2 rounded-lg p-1.5 text-left transition-colors hover:bg-[var(--pg-hover)]"
                >
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-1.5 text-xs text-[var(--pg-text-muted)]">
                      <span>{t.category}</span>
                      <span>·</span>
                      <span className="font-mono-num">{formatCount(t.postsCount)} posts</span>
                    </div>
                    <div className="truncate text-sm font-bold">#{t.tag}</div>
                  </div>
                  <TrendingUp className="mt-1 h-4 w-4 shrink-0 text-[var(--pg-brand)]" />
                </button>
              ))}
            </div>
          </section>

          {/* Who to Follow */}
          <section className="rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-4">
            <h3 className="mb-3 text-[15px] font-bold">Who to Follow</h3>
            <div className="space-y-3">
              {suggestions.map((u) => {
                const isFollowing = followingUids.includes(u.uid);
                const isRequested = requestedFollowUids.includes(u.uid);
                return (
                  <div key={u.uid} className="flex items-center gap-2.5">
                    <Avatar
                      name={u.displayName}
                      color={u.avatarColor}
                      size="sm"
                      onClick={() => navigate('profile', { profileUid: u.uid })}
                    />
                    <button
                      type="button"
                      onClick={() => navigate('profile', { profileUid: u.uid })}
                      className="min-w-0 flex-1 text-left"
                    >
                      <div className="flex items-center gap-1">
                        <span className="truncate text-sm font-semibold">{u.displayName}</span>
                        {u.isVerified && <VerifiedBadge className="h-3.5 w-3.5" />}
                      </div>
                      <div className="truncate text-xs text-[var(--pg-text-muted)]">@{u.username}</div>
                    </button>
                    <button
                      type="button"
                      onClick={() => toggleFollow(u.uid)}
                      className={`shrink-0 rounded-lg px-3 py-1.5 text-xs font-semibold transition-colors whitespace-nowrap ${
                        isFollowing || isRequested
                          ? 'border border-[var(--pg-border)] bg-transparent text-[var(--pg-text)] hover:bg-[var(--pg-hover)]'
                          : 'bg-[var(--pg-brand)] text-white hover:bg-[var(--pg-brand-hover)]'
                      }`}
                    >
                      {isRequested ? 'Requested' : isFollowing ? 'Following' : 'Follow'}
                    </button>
                  </div>
                );
              })}
            </div>
            <button
              type="button"
              onClick={() => navigate('search')}
              className="mt-3 text-xs font-semibold text-[var(--pg-brand)] hover:underline dark:text-[var(--pg-brand-accent)]"
            >
              Show more
            </button>
          </section>

          <p className="mt-5 px-2 text-xs text-[var(--pg-text-muted)]">
            Postgram · Terms · Privacy · Cookies
          </p>
        </aside>
      )}

      {/* Mobile Drawer Overlay */}
      {mobileDrawerOpen && (
        <div
          className="fixed inset-0 z-50 flex bg-black/50 backdrop-blur-xs sm:hidden"
          onClick={() => setMobileDrawerOpen(false)}
        >
          <div
            className="flex h-full w-72 flex-col bg-[var(--pg-surface)] p-4 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="mb-4 flex items-center justify-between">
              <span className="text-lg font-extrabold">Postgram</span>
              <button
                type="button"
                onClick={() => setMobileDrawerOpen(false)}
                className="flex h-8 w-8 items-center justify-center rounded-lg hover:bg-[var(--pg-hover)]"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <nav className="flex-1 space-y-1 overflow-y-auto">
              {[...coreNav, ...businessNav, ...accountNav].map((item) => renderNavItem(item))}
            </nav>
            <button
              type="button"
              onClick={cycleTheme}
              className="mt-3 flex items-center justify-between rounded-xl border border-[var(--pg-border)] px-3.5 py-2.5 text-sm font-medium"
            >
              <span>Theme: {settings.theme.toUpperCase()}</span>
              <ThemeIcon className="h-4 w-4" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
