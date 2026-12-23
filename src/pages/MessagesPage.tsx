import React, { useEffect, useState } from 'react';
import {
  ArrowLeft,
  CheckCheck,
  Clock,
  Mic,
  MicOff,
  Phone,
  PhoneOff,
  Pin,
  Plus,
  Reply,
  Search,
  Send,
  Trash2,
  Video,
  VideoOff,
  X,
} from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { Avatar } from '../components/ui/Avatar';
import { VerifiedBadge } from '../components/ui/VerifiedBadge';
import { Modal } from '../components/ui/Modal';
import { formatClock, formatRelativeTime } from '../lib/utils';

const QUICK_REACTIONS = ['❤️', '👍', '😂', '🔥'];

export const MessagesPage: React.FC = () => {
  const {
    conversations,
    messages,
    users,
    currentUser,
    activeConversationId,
    setActiveConversationId,
    markConversationRead,
    startConversation,
    sendMessage,
    reactMessage,
    deleteMessage,
    toggleDisappearing,
    toast,
  } = usePostgram();

  const [search, setSearch] = useState('');
  const [draft, setDraft] = useState('');
  const [replyText, setReplyText] = useState<string | null>(null);
  const [showNewChat, setShowNewChat] = useState(false);

  // Simulated 1-to-1 Call Modal state
  const [callMode, setCallMode] = useState<'audio' | 'video' | null>(null);
  const [callMuted, setCallMuted] = useState(false);
  const [callCamOff, setCallCamOff] = useState(false);
  const [callSeconds, setCallSeconds] = useState(0);

  useEffect(() => {
    if (!callMode) {
      setCallSeconds(0);
      return;
    }
    const timer = window.setInterval(() => setCallSeconds((s) => s + 1), 1000);
    return () => window.clearInterval(timer);
  }, [callMode]);

  useEffect(() => {
    if (!activeConversationId && conversations.length > 0 && window.innerWidth >= 768) {
      setActiveConversationId(conversations[0].id);
    }
  }, [activeConversationId, conversations, setActiveConversationId]);

  const activeConv = conversations.find((c) => c.id === activeConversationId);
  const convMessages = activeConv ? messages[activeConv.id] ?? [] : [];

  const filteredConversations = conversations.filter(
    (c) =>
      c.participantName.toLowerCase().includes(search.toLowerCase()) ||
      c.participantUsername.toLowerCase().includes(search.toLowerCase()) ||
      c.lastMessage.toLowerCase().includes(search.toLowerCase())
  );

  const handleSelect = (id: string) => {
    setActiveConversationId(id);
    markConversationRead(id);
    setReplyText(null);
  };

  const handleSend = (e: React.FormEvent) => {
    e.preventDefault();
    if (!activeConv || !draft.trim()) return;
    sendMessage(activeConv.id, draft, 'text', replyText ?? undefined);
    setDraft('');
    setReplyText(null);
  };

  const handleVoiceNote = () => {
    if (!activeConv) return;
    const sec = Math.floor(8 + Math.random() * 18);
    sendMessage(activeConv.id, 'Voice note', 'audio', undefined, sec);
    toast('Voice note sent');
  };

  const callTimer = `${String(Math.floor(callSeconds / 60)).padStart(2, '0')}:${String(
    callSeconds % 60
  ).padStart(2, '0')}`;

  return (
    <div className="px-0 py-0 sm:py-4">
      <div className="flex h-[calc(100vh-120px)] min-h-[540px] overflow-hidden border-y border-[var(--pg-border)] bg-[var(--pg-card)] sm:h-[calc(100vh-48px)] sm:rounded-2xl sm:border">
        {/* Conversation List */}
        <div
          className={`flex w-full flex-col border-r border-[var(--pg-border)] md:w-[320px] ${
            activeConv ? 'hidden md:flex' : 'flex'
          }`}
        >
          <div className="flex items-center justify-between border-b border-[var(--pg-border)] p-4">
            <h1 className="text-lg font-extrabold">Messages</h1>
            <button
              type="button"
              onClick={() => setShowNewChat(true)}
              className="pg-gradient flex h-8 w-8 items-center justify-center rounded-full text-white"
              title="New conversation"
            >
              <Plus className="h-4 w-4" />
            </button>
          </div>
          <div className="p-3">
            <div className="relative">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--pg-text-muted)]" />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Search chats..."
                className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] py-2 pl-9 pr-3 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
              />
            </div>
          </div>

          <div className="flex-1 overflow-y-auto">
            {filteredConversations.map((c) => {
              const selected = activeConv?.id === c.id;
              return (
                <button
                  key={c.id}
                  type="button"
                  onClick={() => handleSelect(c.id)}
                  className={`flex w-full items-center gap-3 px-4 py-3 text-left transition-colors ${
                    selected ? 'bg-[var(--pg-brand-soft)]' : 'hover:bg-[var(--pg-hover)]'
                  }`}
                >
                  <Avatar
                    name={c.participantName}
                    color={c.participantAvatarColor}
                    size="md"
                    online={c.isOnline}
                  />
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center justify-between gap-2">
                      <span className="flex items-center gap-1 truncate text-sm font-bold">
                        {c.isPinned && <Pin className="h-3 w-3 text-[var(--pg-brand)]" />}
                        <span className="truncate">{c.participantName}</span>
                        {c.participantVerified && <VerifiedBadge className="h-3.5 w-3.5" />}
                      </span>
                      <span className="shrink-0 text-[11px] text-[var(--pg-text-muted)]">
                        {formatRelativeTime(c.lastMessageTime)}
                      </span>
                    </div>
                    <div className="mt-0.5 flex items-center justify-between gap-2">
                      <span className="truncate text-xs text-[var(--pg-text-secondary)]">
                        {c.lastMessage}
                      </span>
                      {c.unreadCount > 0 && (
                        <span className="font-mono-num flex h-5 min-w-5 shrink-0 items-center justify-center rounded-full bg-[var(--pg-brand)] px-1.5 text-[10px] font-bold text-white">
                          {c.unreadCount}
                        </span>
                      )}
                    </div>
                  </div>
                </button>
              );
            })}
          </div>
        </div>

        {/* Active Chat Detail */}
        <div className={`flex flex-1 flex-col ${activeConv ? 'flex' : 'hidden md:flex'}`}>
          {!activeConv ? (
            <div className="flex flex-1 items-center justify-center p-6 text-center text-sm text-[var(--pg-text-muted)]">
              Select a conversation or start a new chat.
            </div>
          ) : (
            <>
              {/* Header */}
              <div className="flex items-center justify-between border-b border-[var(--pg-border)] px-4 py-3">
                <div className="flex items-center gap-2.5">
                  <button
                    type="button"
                    onClick={() => setActiveConversationId(null)}
                    className="flex h-8 w-8 items-center justify-center rounded-lg hover:bg-[var(--pg-hover)] md:hidden"
                  >
                    <ArrowLeft className="h-4.5 w-4.5" />
                  </button>
                  <Avatar
                    name={activeConv.participantName}
                    color={activeConv.participantAvatarColor}
                    size="sm"
                    online={activeConv.isOnline}
                  />
                  <div>
                    <div className="flex items-center gap-1 text-sm font-bold">
                      {activeConv.participantName}
                      {activeConv.participantVerified && <VerifiedBadge className="h-3.5 w-3.5" />}
                    </div>
                    <div className="text-xs text-[var(--pg-text-muted)]">
                      {activeConv.isOnline ? 'Active now' : `@${activeConv.participantUsername}`}
                      {activeConv.disappearingTimer && activeConv.disappearingTimer !== 'off'
                        ? ` · Auto-delete ${activeConv.disappearingTimer}`
                        : ''}
                    </div>
                  </div>
                </div>
                <div className="flex items-center gap-1">
                  <button
                    type="button"
                    onClick={() => toggleDisappearing(activeConv.id)}
                    className={`flex h-9 w-9 items-center justify-center rounded-lg hover:bg-[var(--pg-hover)] ${
                      activeConv.disappearingTimer !== 'off' ? 'text-[var(--pg-brand)]' : 'text-[var(--pg-text-secondary)]'
                    }`}
                    title="Disappearing messages timer"
                  >
                    <Clock className="h-4.5 w-4.5" />
                  </button>
                  <button
                    type="button"
                    onClick={() => setCallMode('audio')}
                    className="flex h-9 w-9 items-center justify-center rounded-lg text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]"
                    title="Audio call"
                  >
                    <Phone className="h-4.5 w-4.5" />
                  </button>
                  <button
                    type="button"
                    onClick={() => setCallMode('video')}
                    className="flex h-9 w-9 items-center justify-center rounded-lg text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]"
                    title="Video call"
                  >
                    <Video className="h-4.5 w-4.5" />
                  </button>
                </div>
              </div>

              {/* Messages */}
              <div className="flex-1 space-y-3 overflow-y-auto p-4">
                {convMessages.map((msg) => {
                  const mine = msg.senderUid === currentUser.uid;
                  const reactionList = Object.values(msg.reactions);
                  return (
                    <div
                      key={msg.id}
                      className={`group flex flex-col ${mine ? 'items-end' : 'items-start'}`}
                    >
                      <div className={`flex max-w-[80%] items-center gap-1.5 ${mine ? 'flex-row-reverse' : 'flex-row'}`}>
                        <div
                          className={`rounded-2xl px-3.5 py-2.5 text-sm ${
                            msg.isDeleted
                              ? 'border border-[var(--pg-border)] bg-transparent italic text-[var(--pg-text-muted)]'
                              : mine
                              ? 'pg-gradient rounded-br-sm text-white'
                              : 'rounded-bl-sm bg-[var(--pg-surface-alt)] text-[var(--pg-text)]'
                          }`}
                        >
                          {msg.replyToText && !msg.isDeleted && (
                            <div className="mb-1.5 rounded-lg bg-black/15 px-2.5 py-1 text-xs opacity-90">
                              {msg.replyToText}
                            </div>
                          )}
                          {msg.type === 'audio' && !msg.isDeleted ? (
                            <div className="flex items-center gap-2.5">
                              <Mic className="h-4 w-4 shrink-0" />
                              <div className="flex items-center gap-0.5">
                                {[10, 16, 8, 18, 12, 15, 7, 14, 11].map((h, i) => (
                                  <span
                                    key={i}
                                    className={`w-0.5 rounded-full ${mine ? 'bg-white' : 'bg-[var(--pg-brand)]'}`}
                                    style={{ height: `${h}px` }}
                                  />
                                ))}
                              </div>
                              <span className="font-mono-num text-xs">
                                0:{String(msg.voiceDurationSec ?? 12).padStart(2, '0')}
                              </span>
                            </div>
                          ) : (
                            <p>{msg.content}</p>
                          )}
                        </div>

                        {!msg.isDeleted && (
                          <div className="hidden items-center gap-0.5 rounded-full border border-[var(--pg-border)] bg-[var(--pg-elevated)] px-1.5 py-0.5 shadow-sm group-hover:flex">
                            {QUICK_REACTIONS.map((em) => (
                              <button
                                key={em}
                                type="button"
                                onClick={() => reactMessage(activeConv.id, msg.id, em)}
                                className="text-xs hover:scale-125"
                              >
                                {em}
                              </button>
                            ))}
                            <button
                              type="button"
                              onClick={() => setReplyText(msg.content)}
                              className="p-0.5 text-[var(--pg-text-muted)] hover:text-[var(--pg-text)]"
                              title="Reply"
                            >
                              <Reply className="h-3 w-3" />
                            </button>
                            {mine && (
                              <button
                                type="button"
                                onClick={() => deleteMessage(activeConv.id, msg.id)}
                                className="p-0.5 text-[#E5484D]"
                                title="Delete"
                              >
                                <Trash2 className="h-3 w-3" />
                              </button>
                            )}
                          </div>
                        )}
                      </div>

                      <div className="mt-1 flex items-center gap-1.5 px-1 text-[11px] text-[var(--pg-text-muted)]">
                        <span>{formatClock(msg.createdAt)}</span>
                        {mine && <CheckCheck className="h-3.5 w-3.5 text-[var(--pg-brand)]" />}
                        {reactionList.length > 0 && (
                          <span className="rounded-full border border-[var(--pg-border)] bg-[var(--pg-card)] px-1.5 text-[11px]">
                            {reactionList.join(' ')}
                          </span>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>

              {/* Reply Preview */}
              {replyText && (
                <div className="flex items-center justify-between border-t border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-4 py-2 text-xs">
                  <span className="truncate text-[var(--pg-text-secondary)]">
                    Replying to: <strong>{replyText}</strong>
                  </span>
                  <button type="button" onClick={() => setReplyText(null)}>
                    <X className="h-3.5 w-3.5" />
                  </button>
                </div>
              )}

              {/* Composer */}
              <form onSubmit={handleSend} className="flex items-center gap-2 border-t border-[var(--pg-border)] p-3">
                <button
                  type="button"
                  onClick={handleVoiceNote}
                  className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[var(--pg-text-secondary)] hover:bg-[var(--pg-hover)]"
                  title="Send voice note"
                >
                  <Mic className="h-4.5 w-4.5" />
                </button>
                <input
                  type="text"
                  value={draft}
                  onChange={(e) => setDraft(e.target.value)}
                  placeholder="Write a message..."
                  className="flex-1 rounded-full border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-4 py-2 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
                />
                <button
                  type="submit"
                  disabled={!draft.trim()}
                  className="pg-gradient flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-white disabled:opacity-40"
                >
                  <Send className="h-4 w-4" />
                </button>
              </form>
            </>
          )}
        </div>
      </div>

      {/* New Chat Modal */}
      <Modal open={showNewChat} onClose={() => setShowNewChat(false)} title="New Message" maxWidth="max-w-sm">
        <div className="divide-y divide-[var(--pg-border)] p-2">
          {users
            .filter((u) => u.uid !== currentUser.uid)
            .map((u) => (
              <button
                key={u.uid}
                type="button"
                onClick={() => {
                  startConversation(u.uid);
                  setShowNewChat(false);
                }}
                className="flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-left hover:bg-[var(--pg-hover)]"
              >
                <Avatar name={u.displayName} color={u.avatarColor} size="sm" />
                <div className="min-w-0 flex-1">
                  <div className="truncate text-sm font-bold">{u.displayName}</div>
                  <div className="truncate text-xs text-[var(--pg-text-muted)]">@{u.username}</div>
                </div>
              </button>
            ))}
        </div>
      </Modal>

      {/* Simulated 1-to-1 Call Modal */}
      <Modal
        open={Boolean(callMode && activeConv)}
        onClose={() => setCallMode(null)}
        maxWidth="max-w-sm"
      >
        {activeConv && (
          <div className="flex flex-col items-center bg-[#151426] px-6 py-10 text-center text-white">
            <Avatar
              name={activeConv.participantName}
              color={activeConv.participantAvatarColor}
              size="xl"
            />
            <h3 className="mt-4 text-lg font-bold">{activeConv.participantName}</h3>
            <p className="font-mono-num mt-1 text-xs text-white/70">
              {callMode === 'video' ? 'Video call' : 'Voice call'} · {callTimer}
            </p>
            <div className="mt-8 flex items-center gap-4">
              <button
                type="button"
                onClick={() => setCallMuted((m) => !m)}
                className={`flex h-12 w-12 items-center justify-center rounded-full ${
                  callMuted ? 'bg-white text-[#151426]' : 'bg-white/15 text-white'
                }`}
              >
                {callMuted ? <MicOff className="h-5 w-5" /> : <Mic className="h-5 w-5" />}
              </button>
              {callMode === 'video' && (
                <button
                  type="button"
                  onClick={() => setCallCamOff((c) => !c)}
                  className={`flex h-12 w-12 items-center justify-center rounded-full ${
                    callCamOff ? 'bg-white text-[#151426]' : 'bg-white/15 text-white'
                  }`}
                >
                  {callCamOff ? <VideoOff className="h-5 w-5" /> : <Video className="h-5 w-5" />}
                </button>
              )}
              <button
                type="button"
                onClick={() => setCallMode(null)}
                className="flex h-12 w-12 items-center justify-center rounded-full bg-[#E5484D] text-white"
              >
                <PhoneOff className="h-5 w-5" />
              </button>
            </div>
          </div>
        )}
      </Modal>
    </div>
  );
};
