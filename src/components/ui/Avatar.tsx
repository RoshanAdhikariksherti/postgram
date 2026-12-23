import React from 'react';
import { getInitials } from '../../lib/utils';

interface AvatarProps {
  name: string;
  color: string;
  photoUrl?: string;
  size?: 'xs' | 'sm' | 'md' | 'lg' | 'xl';
  ring?: boolean;
  viewed?: boolean;
  online?: boolean;
  onClick?: () => void;
  className?: string;
}

const SIZE_MAP = {
  xs: 'h-7 w-7 text-[11px]',
  sm: 'h-9 w-9 text-xs',
  md: 'h-10 w-10 text-sm',
  lg: 'h-14 w-14 text-base',
  xl: 'h-20 w-20 text-xl',
};

export const Avatar: React.FC<AvatarProps> = ({
  name,
  color,
  photoUrl,
  size = 'md',
  ring = false,
  viewed = false,
  online = false,
  onClick,
  className = '',
}) => {
  const inner = (
    <div
      className={`relative flex shrink-0 items-center justify-center overflow-hidden rounded-full font-bold text-white select-none ${SIZE_MAP[size]} ${className}`}
      style={{ backgroundColor: color }}
    >
      {photoUrl ? (
        <img
          src={photoUrl}
          alt={name}
          referrerPolicy="no-referrer"
          className="h-full w-full object-cover"
        />
      ) : (
        getInitials(name)
      )}
    </div>
  );

  const content = ring ? (
    <div
      className={`rounded-full p-[2.5px] ${
        viewed ? 'bg-[var(--pg-border-strong)]' : 'pg-story-ring'
      }`}
    >
      <div className="rounded-full bg-[var(--pg-card)] p-[2px]">{inner}</div>
    </div>
  ) : (
    <div className="relative inline-flex shrink-0">
      {inner}
      {online && (
        <span
          className="absolute bottom-0 right-0 h-3 w-3 rounded-full border-2 border-[var(--pg-card)] bg-[#2FBF71]"
          aria-label="Online"
        />
      )}
    </div>
  );

  if (onClick) {
    return (
      <button
        type="button"
        onClick={onClick}
        className="inline-flex shrink-0 cursor-pointer rounded-full focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--pg-brand)]"
      >
        {content}
      </button>
    );
  }
  return content;
};
