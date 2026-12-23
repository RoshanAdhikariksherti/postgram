import React from 'react';
import { PostgramProvider, usePostgram } from './context/PostgramContext';
import { AppShell } from './components/layout/AppShell';
import { PostComposerModal } from './components/feed/PostComposerModal';
import { PostDetailModal } from './components/feed/PostDetailModal';
import { StoryViewerModal } from './components/feed/StoryViewerModal';
import { ToastContainer } from './components/ui/ToastContainer';
import { AuthPage } from './pages/AuthPage';
import { FeedPage } from './pages/FeedPage';
import { TrendingPage } from './pages/TrendingPage';
import { ReelsPage } from './pages/ReelsPage';
import { LivePage } from './pages/LivePage';
import { NotificationsPage } from './pages/NotificationsPage';
import { MessagesPage } from './pages/MessagesPage';
import { BookmarksPage } from './pages/BookmarksPage';
import { ChannelsPage, CommunitiesPage, GroupsPage } from './pages/SocialHubsPage';
import { MarketPage, ShopPage } from './pages/ShopPage';
import { ProfilePage } from './pages/ProfilePage';
import { SettingsPage } from './pages/SettingsPage';
import { SearchPage } from './pages/SearchPage';

const PostgramRouter: React.FC = () => {
  const { isAuthenticated, route } = usePostgram();

  if (!isAuthenticated) {
    return (
      <>
        <AuthPage />
        <ToastContainer />
      </>
    );
  }

  const renderPage = () => {
    switch (route) {
      case 'home':
        return <FeedPage />;
      case 'trending':
        return <TrendingPage />;
      case 'reels':
        return <ReelsPage />;
      case 'live':
        return <LivePage />;
      case 'notifications':
        return <NotificationsPage />;
      case 'messages':
        return <MessagesPage />;
      case 'bookmarks':
        return <BookmarksPage />;
      case 'groups':
        return <GroupsPage />;
      case 'channels':
        return <ChannelsPage />;
      case 'communities':
        return <CommunitiesPage />;
      case 'shop':
        return <ShopPage />;
      case 'market':
        return <MarketPage />;
      case 'profile':
        return <ProfilePage />;
      case 'settings':
        return <SettingsPage />;
      case 'search':
        return <SearchPage />;
      default:
        return <FeedPage />;
    }
  };

  return (
    <>
      <AppShell>{renderPage()}</AppShell>
      <PostComposerModal />
      <PostDetailModal />
      <StoryViewerModal />
      <ToastContainer />
    </>
  );
};

export function App() {
  return (
    <PostgramProvider>
      <PostgramRouter />
    </PostgramProvider>
  );
}

export default App;
