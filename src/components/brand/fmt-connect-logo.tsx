import { cn } from '@/lib/utils';

type Size = 'sm' | 'md' | 'lg' | 'xl';

const SIZES: Record<
  Size,
  { fmt: string; connect: string; gap: string; swash: string }
> = {
  sm: {
    fmt: 'text-[22px]',
    connect: 'text-[27px]',
    gap: 'gap-1.5',
    swash: '-bottom-1 h-[6px]',
  },
  md: {
    fmt: 'text-[28px]',
    connect: 'text-[34px]',
    gap: 'gap-2',
    swash: '-bottom-1.5 h-[8px]',
  },
  lg: {
    fmt: 'text-[44px]',
    connect: 'text-[54px]',
    gap: 'gap-2.5',
    swash: '-bottom-2 h-[11px]',
  },
  xl: {
    fmt: 'text-[64px]',
    connect: 'text-[78px]',
    gap: 'gap-3',
    swash: '-bottom-3 h-[15px]',
  },
};

/**
 * "Fmt. Connect" wordmark.
 *
 * "Fmt." is set exactly like the FMT Operations Console logo: Bagel
 * Fat One, orange F, ink "mt." (white in dark mode). "Connect" is a
 * Mr Dafoe signature in FMT blue with an orange pen-stroke underline,
 * tilted like a hand-signed name. Text-only, so it stays crisp and
 * follows light/dark through CSS variables.
 *
 * `tone="onDark"` forces the dark-surface colours (for navy panels
 * that stay dark in both modes).
 */
export function FmtConnectLogo({
  size = 'md',
  tone = 'auto',
  className,
}: {
  size?: Size;
  tone?: 'auto' | 'onDark';
  className?: string;
}) {
  const s = SIZES[size];
  const onDark = tone === 'onDark';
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
        className={cn(
          'font-brand tracking-[0.02em]',
          onDark ? 'text-white' : 'text-brand-ink',
          s.fmt
        )}
      >
        <span className="text-brand-f">F</span>mt.
      </span>
      <span
        aria-hidden
        className={cn(
          'font-script relative inline-block -translate-y-[0.08em] -rotate-[6deg] pr-[0.12em]',
          onDark ? 'text-[#7fa6f5]' : 'text-brand-script',
          s.connect
        )}
      >
        Connect
        <svg
          viewBox="0 0 120 14"
          preserveAspectRatio="none"
          className={cn('absolute left-[6%] w-[92%] overflow-visible', s.swash)}
        >
          <path
            d="M2 10 C 30 2, 70 2, 118 6"
            fill="none"
            stroke="#f97316"
            strokeWidth="3.2"
            strokeLinecap="round"
            vectorEffect="non-scaling-stroke"
          />
        </svg>
      </span>
    </span>
  );
}

/** Square app mark for tight spots: orange Bagel "F" on FMT ink. */
export function FmtConnectMark({ className }: { className?: string }) {
  return (
    <span
      aria-hidden
      className={cn(
        'font-brand text-brand-f inline-flex size-8 items-center justify-center rounded-[10px] bg-[#0f172a] text-[18px] leading-none',
        className
      )}
    >
      F
    </span>
  );
}
