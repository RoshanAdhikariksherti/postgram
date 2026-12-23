import React from 'react';
import { usePostgram } from '../../context/PostgramContext';

interface RichTextProps {
  text: string;
  className?: string;
}

export const RichText: React.FC<RichTextProps> = ({ text, className = '' }) => {
  const { navigate, users } = usePostgram();
  const tokens = text.split(/(\s+)/);

  return (
    <p className={`whitespace-pre-wrap break-words leading-relaxed ${className}`}>
      {tokens.map((token, idx) => {
        if (/^#[a-zA-Z0-9_]+$/.test(token)) {
          const tag = token.slice(1).toLowerCase();
          return (
            <button
              key={idx}
              type="button"
              onClick={(e) => {
                e.stopPropagation();
                navigate('trending', { hashtag: tag });
              }}
              className="font-semibold text-[var(--pg-brand)] hover:underline dark:text-[var(--pg-brand-accent)]"
            >
              {token}
            </button>
          );
        }
        if (/^@[a-zA-Z0-9_]+$/.test(token)) {
          const handle = token.slice(1).toLowerCase();
          const matched = users.find((u) => u.username.toLowerCase() === handle);
          return (
            <button
              key={idx}
              type="button"
              onClick={(e) => {
                e.stopPropagation();
                if (matched) navigate('profile', { profileUid: matched.uid });
              }}
              className="font-semibold text-[var(--pg-brand)] hover:underline dark:text-[var(--pg-brand-accent)]"
            >
              {token}
            </button>
          );
        }
        return <React.Fragment key={idx}>{token}</React.Fragment>;
      })}
    </p>
  );
};
