import React from 'react';
import {
  Bell,
  Lock,
  LogOut,
  Monitor,
  Moon,
  RotateCcw,
  Shield,
  Sun,
} from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';
import { ACCENT_SWATCHES } from '../data/seed';
import type { ThemeMode } from '../types/postgram';

export const SettingsPage: React.FC = () => {
  const { settings, updateSettings, updateProfile, resetDemoData, signOut, toast } = usePostgram();

  const ToggleRow = ({
    label,
    desc,
    checked,
    onChange,
  }: {
    label: string;
    desc: string;
    checked: boolean;
    onChange: (val: boolean) => void;
  }) => (
    <div className="flex items-center justify-between gap-4 py-3">
      <div>
        <div className="text-sm font-semibold">{label}</div>
        <div className="text-xs text-[var(--pg-text-muted)]">{desc}</div>
      </div>
      <button
        type="button"
        role="switch"
        aria-checked={checked}
        onClick={() => onChange(!checked)}
        className={`relative h-6 w-11 shrink-0 rounded-full transition-colors ${
          checked ? 'bg-[var(--pg-brand)]' : 'bg-[var(--pg-border-strong)]'
        }`}
      >
        <span
          className={`absolute top-0.5 h-5 w-5 rounded-full bg-white shadow transition-transform ${
            checked ? 'translate-x-5.5' : 'translate-x-0.5'
          }`}
        />
      </button>
    </div>
  );

  return (
    <div className="space-y-5 px-3 py-4 sm:px-0">
      <div>
        <h1 className="text-xl font-extrabold tracking-tight">Settings</h1>
        <p className="text-xs text-[var(--pg-text-muted)]">
          Customize appearance, privacy, security, and notifications
        </p>
      </div>

      {/* Appearance */}
      <section className="space-y-4 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-5">
        <h2 className="text-sm font-bold">Appearance</h2>
        <div className="grid grid-cols-3 gap-2.5">
          {[
            { id: 'light' as ThemeMode, label: 'Light', icon: Sun },
            { id: 'dark' as ThemeMode, label: 'Dark', icon: Moon },
            { id: 'oled' as ThemeMode, label: 'OLED Black', icon: Monitor },
          ].map((mode) => {
            const Icon = mode.icon;
            const active = settings.theme === mode.id;
            return (
              <button
                key={mode.id}
                type="button"
                onClick={() => updateSettings({ theme: mode.id })}
                className={`flex flex-col items-center gap-2 rounded-xl border p-3.5 text-xs font-semibold transition-colors ${
                  active
                    ? 'border-[var(--pg-brand)] bg-[var(--pg-brand-soft)] text-[var(--pg-brand)] dark:text-[var(--pg-brand-accent)]'
                    : 'border-[var(--pg-border)] hover:bg-[var(--pg-hover)]'
                }`}
              >
                <Icon className="h-5 w-5" />
                <span>{mode.label}</span>
              </button>
            );
          })}
        </div>

        <div>
          <div className="mb-2 text-xs font-semibold text-[var(--pg-text-secondary)]">
            Accent Color
          </div>
          <div className="flex flex-wrap gap-2.5">
            {ACCENT_SWATCHES.map((swatch) => {
              const selected = settings.accentColor === swatch.hex;
              return (
                <button
                  key={swatch.hex}
                  type="button"
                  onClick={() => {
                    updateSettings({ accentColor: swatch.hex });
                    toast(`Accent: ${swatch.name}`);
                  }}
                  title={swatch.name}
                  className={`flex items-center gap-2 rounded-xl border px-3 py-1.5 text-xs font-medium ${
                    selected
                      ? 'border-[var(--pg-text)] bg-[var(--pg-surface-alt)]'
                      : 'border-[var(--pg-border)]'
                  }`}
                >
                  <span
                    className="h-4 w-4 rounded-full"
                    style={{ backgroundColor: swatch.hex }}
                  />
                  <span>{swatch.name}</span>
                </button>
              );
            })}
          </div>
        </div>
      </section>

      {/* Privacy & Security */}
      <section className="divide-y divide-[var(--pg-border)] rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-5 py-2">
        <div className="flex items-center gap-2 py-3 text-sm font-bold">
          <Lock className="h-4 w-4 text-[var(--pg-brand)]" /> Privacy & Security
        </div>
        <ToggleRow
          label="Private Account"
          desc="Only approved followers can see your posts and stories."
          checked={settings.privateAccount}
          onChange={(val) => updateProfile({ isPrivate: val })}
        />
        <ToggleRow
          label="Two-Factor Authentication (2FA)"
          desc="Extra sign-in verification for new browser sessions."
          checked={settings.twoFactorEnabled}
          onChange={(val) => updateSettings({ twoFactorEnabled: val })}
        />
        <div className="flex items-center justify-between py-3">
          <div>
            <div className="flex items-center gap-1.5 text-sm font-semibold">
              <Shield className="h-4 w-4 text-[#2FBF71]" /> Active Sessions
            </div>
            <div className="text-xs text-[var(--pg-text-muted)]">
              Current Web Browser · Active now
            </div>
          </div>
          <span className="text-xs font-semibold text-[#2FBF71]">Trusted</span>
        </div>
      </section>

      {/* Notifications */}
      <section className="divide-y divide-[var(--pg-border)] rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] px-5 py-2">
        <div className="flex items-center gap-2 py-3 text-sm font-bold">
          <Bell className="h-4 w-4 text-[var(--pg-brand)]" /> Notifications
        </div>
        <ToggleRow
          label="Push Notifications"
          desc="Receive alerts for likes, comments, and mentions."
          checked={settings.pushNotifications}
          onChange={(val) => updateSettings({ pushNotifications: val })}
        />
        <ToggleRow
          label="Live Broadcast Alerts"
          desc="Notify when followed creators go live."
          checked={settings.liveNotifications}
          onChange={(val) => updateSettings({ liveNotifications: val })}
        />
        <ToggleRow
          label="Auto-play Reels"
          desc="Automatically animate reels when scrolling."
          checked={settings.autoPlayReels}
          onChange={(val) => updateSettings({ autoPlayReels: val })}
        />
      </section>

      {/* Account Actions */}
      <section className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-5">
        <button
          type="button"
          onClick={resetDemoData}
          className="inline-flex items-center gap-2 rounded-xl border border-[var(--pg-border)] px-4 py-2 text-xs font-semibold hover:bg-[var(--pg-hover)]"
        >
          <RotateCcw className="h-4 w-4" /> Reset Demo Data
        </button>
        <button
          type="button"
          onClick={signOut}
          className="inline-flex items-center gap-2 rounded-xl bg-[#E5484D] px-4 py-2 text-xs font-semibold text-white hover:opacity-90"
        >
          <LogOut className="h-4 w-4" /> Sign Out
        </button>
      </section>
    </div>
  );
};
