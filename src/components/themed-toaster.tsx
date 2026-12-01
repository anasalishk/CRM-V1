'use client';

import { useSyncExternalStore } from 'react';
import { AlertTriangle, Check, Info, Loader2, X } from 'lucide-react';
import { Toaster } from 'sonner';

import { useTheme } from '@/hooks/use-theme';
import { DEFAULT_MODE } from '@/lib/themes';

// Returns false during SSR and the first hydration render, true after —
// the sanctioned (warning-free, no setState-in-effect) way to diverge
// server vs client. Lets us match the server-rendered default on first
// paint, then adopt the real mode.
const noopSubscribe = () => () => {};
function useIsClient() {
  return useSyncExternalStore(
    noopSubscribe,
    () => true,
    () => false
  );
}

/**
 * Toaster wrapper that tracks the active light/dark mode.
 *
 * Lives inside <ThemeProvider> (see layout.tsx) so it can read the
 * current mode and hand it to sonner. Colors are driven off the same
 * CSS tokens as the rest of the app, so a toast looks at home in
 * either mode without a second palette to maintain.
 *
 * The theme is gated behind `useIsClient`: the server renders
 * DEFAULT_MODE, so first client paint must too, otherwise a light-mode
 * user hydrates with a different sonner `theme` attribute than the
 * server emitted and React logs a hydration mismatch.
 */
export function ThemedToaster() {
  const { mode } = useTheme();
  const isClient = useIsClient();
  return (
    <Toaster
      theme={isClient ? mode : DEFAULT_MODE}
      position="top-right"
      gap={10}
      // FMT palette: mint success, coral error, saffron warning, blue
      // info — each as a small filled badge (see .fmt-toast CSS).
      icons={{
        success: (
          <span className="toast-badge bg-emerald-500">
            <Check className="size-3.5" strokeWidth={3} />
          </span>
        ),
        error: (
          <span className="toast-badge bg-red-500">
            <X className="size-3.5" strokeWidth={3} />
          </span>
        ),
        warning: (
          <span className="toast-badge bg-amber-500">
            <AlertTriangle className="size-3.5" strokeWidth={2.6} />
          </span>
        ),
        info: (
          <span className="toast-badge bg-primary">
            <Info className="size-3.5" strokeWidth={2.6} />
          </span>
        ),
        loading: <Loader2 className="text-primary size-4 animate-spin" />,
      }}
      toastOptions={{
        classNames: { toast: 'fmt-toast' },
        style: {
          background: 'var(--popover)',
          border: '1px solid var(--border)',
          color: 'var(--popover-foreground)',
        },
      }}
    />
  );
}
