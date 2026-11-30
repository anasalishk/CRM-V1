'use client';

import { useEffect, useRef, useState } from 'react';
import type { ReactNode } from 'react';
import { Button } from '@/components/ui/button';

/**
 * Inline confirm (Button Lab #21): instead of a browser confirm() or
 * a dialog, the trigger swaps in place for Cancel / Confirm. Escape
 * or a click elsewhere cancels; it also closes itself after 6 s.
 */
export function InlineConfirm({
  trigger,
  onConfirm,
  confirmLabel = 'Delete',
  cancelLabel = 'Cancel',
}: {
  /** Render the normal button; call `open` from its onClick. */
  trigger: (open: () => void) => ReactNode;
  onConfirm: () => void;
  confirmLabel?: string;
  cancelLabel?: string;
}) {
  const [open, setOpen] = useState(false);
  const wrap = useRef<HTMLSpanElement>(null);
  const confirmRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!open) return;
    confirmRef.current?.focus();
    const close = (e: Event) => {
      if (e instanceof KeyboardEvent && e.key !== 'Escape') return;
      if (e instanceof MouseEvent && wrap.current?.contains(e.target as Node))
        return;
      setOpen(false);
    };
    const timer = window.setTimeout(() => setOpen(false), 6000);
    document.addEventListener('keydown', close);
    document.addEventListener('mousedown', close);
    return () => {
      window.clearTimeout(timer);
      document.removeEventListener('keydown', close);
      document.removeEventListener('mousedown', close);
    };
  }, [open]);

  if (!open) return <>{trigger(() => setOpen(true))}</>;

  return (
    <span
      ref={wrap}
      className="inline-confirm"
      role="group"
      aria-label={confirmLabel}
    >
      <Button size="sm" variant="outline" onClick={() => setOpen(false)}>
        {cancelLabel}
      </Button>
      <Button
        ref={confirmRef}
        size="sm"
        className="bg-red-600 text-white hover:bg-red-700"
        onClick={() => {
          setOpen(false);
          onConfirm();
        }}
      >
        {confirmLabel}
      </Button>
    </span>
  );
}
