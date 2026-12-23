import React from 'react';
import { usePostgram } from '../../context/PostgramContext';

export const ToastContainer: React.FC = () => {
  const { toasts } = usePostgram();
  if (toasts.length === 0) return null;

  return (
    <div className="pointer-events-none fixed bottom-20 left-1/2 z-[100] flex -translate-x-1/2 flex-col items-center gap-2 sm:bottom-6">
      {toasts.map((t) => (
        <div
          key={t.id}
          className="rounded-xl bg-[#17161d] px-4 py-2.5 text-sm font-medium text-white shadow-lg dark:bg-white dark:text-[#17161d]"
        >
          {t.message}
        </div>
      ))}
    </div>
  );
};
