import React from 'react';
import { BadgeCheck } from 'lucide-react';

export const VerifiedBadge: React.FC<{ className?: string }> = ({ className = 'h-4 w-4' }) => (
  <BadgeCheck
    className={`inline-block shrink-0 fill-[var(--pg-brand)] text-white ${className}`}
    aria-label="Verified account"
  />
);
