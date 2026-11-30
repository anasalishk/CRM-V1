'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import type { ComponentProps, KeyboardEvent, PointerEvent } from 'react';
import { Button } from '@/components/ui/button';
import { cn } from '@/lib/utils';

/**
 * Hold-to-confirm button (Button Lab #3) for actions with no undo.
 * The user presses and holds for `holdMs`; an orange fill sweeps
 * across, turns green, then `onConfirm` fires. Releasing early resets.
 * A quick click shakes the button and shows the hint instead.
 * Space / Enter held down works the same for keyboard users.
 */
export function HoldButton({
  onConfirm,
  holdMs = 1200,
  hint = 'Hold to confirm',
  className,
  children,
  disabled,
  ...props
}: Omit<ComponentProps<typeof Button>, 'onClick'> & {
  onConfirm: () => void;
  holdMs?: number;
  hint?: string;
}) {
  const ref = useRef<HTMLButtonElement>(null);
  const raf = useRef<number | null>(null);
  const start = useRef(0);
  const [holding, setHolding] = useState(false);
  const [done, setDone] = useState(false);
  const [showHint, setShowHint] = useState(false);

  const setP = (p: number) => ref.current?.style.setProperty('--p', String(p));

  const stop = useCallback(
    (fromRelease: boolean) => {
      if (raf.current) cancelAnimationFrame(raf.current);
      raf.current = null;
      if (done) return;
      const elapsed = performance.now() - start.current;
      setHolding(false);
      setP(0);
      if (fromRelease && elapsed < 250) {
        setShowHint(true);
        window.setTimeout(() => setShowHint(false), 1600);
      }
    },
    [done]
  );

  const begin = useCallback(() => {
    if (disabled || done) return;
    start.current = performance.now();
    setHolding(true);
    const step = (t: number) => {
      const p = Math.min((t - start.current) / holdMs, 1);
      setP(p);
      if (p < 1) {
        raf.current = requestAnimationFrame(step);
      } else {
        raf.current = null;
        setHolding(false);
        setDone(true);
        onConfirm();
        window.setTimeout(() => {
          setDone(false);
          setP(0);
        }, 900);
      }
    };
    raf.current = requestAnimationFrame(step);
  }, [disabled, done, holdMs, onConfirm]);

  useEffect(
    () => () => {
      if (raf.current) cancelAnimationFrame(raf.current);
    },
    []
  );

  return (
    <Button
      ref={ref}
      {...props}
      disabled={disabled}
      title={hint}
      aria-description={hint}
      data-holding={holding}
      data-done={done}
      data-hint={showHint}
      className={cn('btn-hold', className)}
      onPointerDown={(e: PointerEvent<HTMLButtonElement>) => {
        if (e.button !== 0) return;
        e.preventDefault();
        begin();
      }}
      onPointerUp={() => stop(true)}
      onPointerLeave={() => holding && stop(false)}
      onPointerCancel={() => stop(false)}
      onKeyDown={(e: KeyboardEvent<HTMLButtonElement>) => {
        if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) {
          e.preventDefault();
          begin();
        }
      }}
      onKeyUp={(e: KeyboardEvent<HTMLButtonElement>) => {
        if (e.key === ' ' || e.key === 'Enter') stop(true);
      }}
    >
      <span className="hold-fill" aria-hidden />
      {showHint ? hint : children}
    </Button>
  );
}
