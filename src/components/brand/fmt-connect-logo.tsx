import { cn } from '@/lib/utils';

type Size = 'sm' | 'md' | 'lg';

const SIZES: Record<Size, { fmt: string; connect: string; gap: string }> = {
  sm: { fmt: 'text-[22px]', connect: 'text-[19px]', gap: 'gap-1' },
  md: { fmt: 'text-[28px]', connect: 'text-[24px]', gap: 'gap-1.5' },
  lg: { fmt: 'text-[44px]', connect: 'text-[38px]', gap: 'gap-2' },
};

/**
 * FMT Connect wordmark.
 *
 * "FMT" in Bagel Fat One (the Find My Tutor headline face) in brand
 * blue, "Connect" in Kaushan Script in FMT orange, tilted a touch so
 * it reads like a signature. Pure text, so it stays crisp at any size
 * and follows light/dark mode through CSS variables.
 */
export function FmtConnectLogo({
  size = 'md',
  className,
}: {
  size?: Size;
  className?: string;
}) {
  const s = SIZES[size];
  return (
    <span
      className={cn(
        'inline-flex items-baseline leading-none whitespace-nowrap select-none',
        s.gap,
        className
      )}
      aria-label="FMT Connect"
      role="img"
    >
      <span
        aria-hidden
        className={cn('font-brand text-brand-blue tracking-[0.01em]', s.fmt)}
      >
        FMT
      </span>
      <span
        aria-hidden
        className={cn(
          'font-script text-brand-orange inline-block -rotate-[4deg]',
          s.connect
        )}
      >
        Connect
      </span>
    </span>
  );
}

/** Square app mark for tight spots (collapsed headers, avatars). */
export function FmtConnectMark({ className }: { className?: string }) {
  return (
    <span
      aria-hidden
      className={cn(
        'bg-primary font-brand text-primary-foreground relative inline-flex size-8 items-center justify-center rounded-[10px] text-[13px] leading-none',
        className
      )}
    >
      F
      <span className="border-card bg-brand-orange absolute -right-0.5 -bottom-0.5 size-2.5 rounded-full border-2" />
    </span>
  );
}
