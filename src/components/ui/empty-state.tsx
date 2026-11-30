import type { ComponentType, ReactNode } from 'react';
import { cn } from '@/lib/utils';

/**
 * Illustrated empty state, FMT style: two soft paper cards on a blue
 * blob, an orange spark, and the page's own icon on a round badge in
 * front. One title line, one line that says what to do, one button.
 * Colours come from theme tokens, so it works in light and dark.
 */
export function EmptyState({
  icon: Icon,
  title,
  description,
  action,
  compact = false,
  className,
}: {
  icon: ComponentType<{ className?: string; strokeWidth?: number }>;
  title: ReactNode;
  description?: ReactNode;
  action?: ReactNode;
  /** Smaller art + padding, for panels like the inbox list. */
  compact?: boolean;
  className?: string;
}) {
  return (
    <div
      className={cn(
        'flex flex-col items-center justify-center px-6 text-center',
        compact ? 'py-8' : 'py-12 sm:py-14',
        className
      )}
    >
      <div className={cn('relative', compact ? 'h-24 w-32' : 'h-32 w-44')}>
        <svg
          viewBox="0 0 176 128"
          className="absolute inset-0 size-full"
          aria-hidden
        >
          {/* blob */}
          <path
            d="M28 70c-6-26 14-50 44-54 22-3 34 8 52 6 22-2 40 12 40 36 0 28-24 46-60 48-40 2-70-6-76-36z"
            fill="var(--primary-soft)"
          />
          {/* back card */}
          <g transform="rotate(-8 70 64)">
            <rect
              x="34"
              y="34"
              width="70"
              height="58"
              rx="10"
              fill="var(--card)"
              stroke="var(--border)"
              strokeWidth="1.5"
            />
            <rect
              x="44"
              y="48"
              width="34"
              height="5"
              rx="2.5"
              fill="var(--muted)"
            />
            <rect
              x="44"
              y="58"
              width="46"
              height="5"
              rx="2.5"
              fill="var(--muted)"
            />
            <rect
              x="44"
              y="68"
              width="26"
              height="5"
              rx="2.5"
              fill="var(--muted)"
            />
          </g>
          {/* front card */}
          <g transform="rotate(6 112 66)">
            <rect
              x="80"
              y="38"
              width="66"
              height="54"
              rx="10"
              fill="var(--card)"
              stroke="var(--border)"
              strokeWidth="1.5"
            />
            <rect
              x="90"
              y="52"
              width="38"
              height="5"
              rx="2.5"
              fill="var(--primary-soft-2)"
            />
            <rect
              x="90"
              y="62"
              width="28"
              height="5"
              rx="2.5"
              fill="var(--muted)"
            />
          </g>
          {/* sparks */}
          <circle cx="150" cy="26" r="5" fill="var(--brand-orange)" />
          <circle
            cx="162"
            cy="40"
            r="2.5"
            fill="var(--brand-orange)"
            opacity=".6"
          />
          <path
            d="M24 30l2.4 5.6L32 38l-5.6 2.4L24 46l-2.4-5.6L16 38l5.6-2.4z"
            fill="var(--primary)"
            opacity=".35"
          />
        </svg>
        {/* icon badge */}
        <span
          className={cn(
            'border-background bg-primary text-primary-foreground absolute left-1/2 -translate-x-1/2 rounded-full border-4 shadow-[0_8px_20px_-8px_var(--primary)]',
            'flex items-center justify-center',
            compact ? 'bottom-0 size-11' : '-bottom-1 size-14'
          )}
        >
          <Icon className={compact ? 'size-5' : 'size-6'} strokeWidth={2.2} />
        </span>
      </div>
      <p
        className={cn(
          'text-foreground font-semibold tracking-tight',
          compact ? 'mt-4 text-sm' : 'mt-6 text-base'
        )}
      >
        {title}
      </p>
      {description ? (
        <p className="text-muted-foreground mt-1.5 max-w-sm text-sm">
          {description}
        </p>
      ) : null}
      {action ? <div className="mt-5">{action}</div> : null}
    </div>
  );
}
