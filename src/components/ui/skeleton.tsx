import { cn } from '@/lib/utils';

/**
 * Shimmer placeholder. A soft light band sweeps across a muted block
 * (`.skeleton` in fmt-buttons.css), so loading reads as "content is
 * coming" instead of an empty box with a spinner. Static under
 * prefers-reduced-motion.
 */
export function Skeleton({ className }: { className?: string }) {
  return <div aria-hidden className={cn('skeleton rounded-md', className)} />;
}

/**
 * List-shaped loading state: rows of avatar/icon + two text lines,
 * matching the inbox list, contacts and broadcast/automation lists.
 * Line widths vary per row so it doesn't look like a barcode.
 */
export function ListSkeleton({
  rows = 6,
  leading = 'avatar',
  className,
  label = 'Loading',
}: {
  rows?: number;
  leading?: 'avatar' | 'icon' | 'none';
  className?: string;
  label?: string;
}) {
  const widths = ['w-2/5', 'w-1/3', 'w-1/2', 'w-1/4', 'w-2/5', 'w-1/3'];
  const subWidths = ['w-3/4', 'w-2/3', 'w-1/2', 'w-4/5', 'w-3/5', 'w-2/3'];
  return (
    <div
      role="status"
      aria-label={label}
      className={cn('divide-border divide-y', className)}
    >
      {Array.from({ length: rows }).map((_, i) => (
        <div key={i} className="flex items-center gap-3 px-4 py-3.5">
          {leading === 'avatar' ? (
            <Skeleton className="size-10 shrink-0 rounded-full" />
          ) : leading === 'icon' ? (
            <Skeleton className="size-9 shrink-0 rounded-lg" />
          ) : null}
          <div className="min-w-0 flex-1 space-y-2">
            <Skeleton className={cn('h-3.5', widths[i % widths.length])} />
            <Skeleton className={cn('h-3', subWidths[i % subWidths.length])} />
          </div>
          <Skeleton className="hidden h-3 w-12 shrink-0 sm:block" />
        </div>
      ))}
    </div>
  );
}
