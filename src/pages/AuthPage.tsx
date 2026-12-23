import React, { useState } from 'react';
import { Send } from 'lucide-react';
import { usePostgram } from '../context/PostgramContext';

export const AuthPage: React.FC = () => {
  const { signIn } = usePostgram();
  const [mode, setMode] = useState<'login' | 'register'>('login');
  const [email, setEmail] = useState('roshan@postgram.app');
  const [password, setPassword] = useState('••••••••');

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    signIn(email.trim() || undefined);
  };

  return (
    <div className="flex min-h-screen items-center justify-center bg-[var(--pg-bg)] p-4 text-[var(--pg-text)]">
      <div className="w-full max-w-md rounded-2xl border border-[var(--pg-border)] bg-[var(--pg-card)] p-7 shadow-xl">
        <div className="mb-6 flex flex-col items-center text-center">
          <div className="pg-gradient mb-3 flex h-12 w-12 items-center justify-center rounded-2xl text-white shadow-md">
            <Send className="h-6 w-6 -rotate-12" />
          </div>
          <h1 className="text-2xl font-extrabold tracking-tight">Postgram</h1>
          <p className="mt-1 text-sm text-[var(--pg-text-secondary)]">
            {mode === 'login' ? 'Sign in to continue to your feed' : 'Create your Postgram account'}
          </p>
        </div>

        <form onSubmit={handleSubmit} className="space-y-4">
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--pg-text-secondary)]">
              Email
            </label>
            <input
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-4 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
          </div>
          <div>
            <label className="mb-1 block text-xs font-semibold text-[var(--pg-text-secondary)]">
              Password
            </label>
            <input
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              className="w-full rounded-xl border border-[var(--pg-border)] bg-[var(--pg-surface-alt)] px-4 py-2.5 text-sm focus:border-[var(--pg-brand)] focus:outline-none"
            />
          </div>
          <button
            type="submit"
            className="pg-gradient w-full rounded-xl py-2.5 text-sm font-semibold text-white"
          >
            {mode === 'login' ? 'Sign In' : 'Create Account'}
          </button>
        </form>

        <div className="mt-5 text-center text-xs text-[var(--pg-text-secondary)]">
          {mode === 'login' ? (
            <>
              New to Postgram?{' '}
              <button
                type="button"
                onClick={() => setMode('register')}
                className="font-semibold text-[var(--pg-brand)] hover:underline"
              >
                Create an account
              </button>
            </>
          ) : (
            <>
              Already have an account?{' '}
              <button
                type="button"
                onClick={() => setMode('login')}
                className="font-semibold text-[var(--pg-brand)] hover:underline"
              >
                Sign in
              </button>
            </>
          )}
        </div>
      </div>
    </div>
  );
};
