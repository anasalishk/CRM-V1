import { cn } from '@/lib/utils';

/**
 * FMT Connect avatar: soft tinted circle with 1–2 initials.
 *
 * The tint comes from a stable hash of `seed` (contact id or phone),
 * so the same person always gets the same colour everywhere: inbox
 * list, chat header, contact panel, deal cards. The eight tones are
 * decorative tokens (--av-N-bg / --av-N-fg in globals.css), kept apart
 * from the success / warning / danger colours so a green avatar never
 * reads as "success".
 */

const TONES = 8;

export function avatarTone(seed: string): number {
  let h = 2166136261;
  for (let i = 0; i < seed.length; i++) {
    h ^= seed.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return Math.abs(h) % TONES;
}

export function avatarInitials(name: string): string {
  const clean = name.replace(/[^\p{L}\p{N}\s]/gu, ' ').trim();
  if (!clean) return '?';
  // Phone numbers: show the last two digits rather than "+9".
  if (/^\d[\d\s]*$/.test(clean)) return clean.replace(/\s/g, '').slice(-2);
  const parts = clean.split(/\s+/);
  const first = parts[0]?.[0] ?? '';
  const second = parts.length > 1 ? (parts[parts.length - 1]?.[0] ?? '') : '';
  return (first + second).toUpperCase();
}

export function ContactAvatar({
  name,
  seed,
  src,
  className,
}: {
  name: string;
  /** Stable id for the colour; falls back to the name. */
  seed?: string | null;
  src?: string | null;
  /** Size + text size, e.g. "size-10 text-sm". */
  className?: string;
}) {
  const tone = avatarTone(seed || name);
  return (
    <span
      className={cn(
        'relative inline-flex shrink-0 items-center justify-center overflow-hidden rounded-full font-semibold tracking-tight select-none',
        className
      )}
      style={{
        background: `var(--av-${tone}-bg)`,
        color: `var(--av-${tone}-fg)`,
      }}
      aria-hidden={src ? undefined : true}
    >
      {src ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={src} alt={name} className="size-full object-cover" />
      ) : (
        avatarInitials(name)
      )}
    </span>
  );
}
