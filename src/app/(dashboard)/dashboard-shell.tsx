'use client';

import { useCallback, useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { useTranslations } from 'next-intl';
import { AuthProvider, useAuth } from '@/hooks/use-auth';
import { Sidebar } from '@/components/layout/sidebar';
import { Header } from '@/components/layout/header';
import { AccountAccessAlert } from '@/components/layout/account-access-alert';
import { PresenceHeartbeat } from '@/components/presence/presence-heartbeat';
import { BrowserNotificationsListener } from '@/components/notifications/browser-notifications-listener';
import { FmtConnectLogo } from '@/components/brand/fmt-connect-logo';
import { MobileTabBar } from '@/components/layout/mobile-tab-bar';
import { useTotalUnread } from '@/hooks/use-total-unread';

// Auth-gated dashboard shell. Extracted from the layout so the layout
// itself can stay a server component and export metadata (noindex) —
// client components can't export Next's metadata object.

function DashboardShellInner({ children }: { children: React.ReactNode }) {
  const { user, loading } = useAuth();
  const router = useRouter();
  const t = useTranslations('DashboardShell');

  // Sidebar drawer state — only used on mobile. On lg+ the sidebar is
  // always visible and this stays at `false` (ignored by the component).
  const [sidebarOpen, setSidebarOpen] = useState(false);

  const closeSidebar = useCallback(() => setSidebarOpen(false), []);

  useEffect(() => {
    if (!loading && !user) {
      router.push('/login');
    }
  }, [user, loading, router]);

  if (loading) {
    return (
      <div className="bg-background flex h-screen items-center justify-center">
        <div className="flex flex-col items-center gap-3">
          <FmtConnectLogo className="animate-pulse" />
          <p className="text-muted-foreground text-sm">{t('loading')}</p>
        </div>
      </div>
    );
  }

  if (!user) return null;

  return (
    <SignedInShell
      sidebarOpen={sidebarOpen}
      setSidebarOpen={setSidebarOpen}
      closeSidebar={closeSidebar}
    >
      {children}
    </SignedInShell>
  );
}

// Rendered only once a user is known, so the unread-count hook (which
// owns a named realtime channel and must run once per page) subscribes
// with the signed-in session. Its count feeds both the sidebar and the
// phone tab bar.
function SignedInShell({
  children,
  sidebarOpen,
  setSidebarOpen,
  closeSidebar,
}: {
  children: React.ReactNode;
  sidebarOpen: boolean;
  setSidebarOpen: (open: boolean) => void;
  closeSidebar: () => void;
}) {
  const totalUnread = useTotalUnread();
  return (
    <div className="bg-background flex h-dvh overflow-hidden">
      {/* Reports this tab's online/away presence once we know a user is
          signed in. Headless — renders nothing. */}
      <PresenceHeartbeat />
      {/* Desktop alerts for new customer messages (opt-in via Settings →
          Your profile). Headless — renders nothing. */}
      <BrowserNotificationsListener />
      <Sidebar
        open={sidebarOpen}
        onClose={closeSidebar}
        totalUnread={totalUnread}
      />
      <div className="flex flex-1 flex-col overflow-hidden">
        {/* Phones: hidden while a chat is open (html[data-chat-open],
            set by the inbox) so the chat gets the whole screen. */}
        <div className="app-chrome">
          <Header onOpenSidebar={() => setSidebarOpen(true)} />
        </div>
        {/* Thinner horizontal padding on mobile so cards have room to breathe. */}
        <main className="flex-1 overflow-y-auto p-4 sm:p-6 lg:p-8">
          {/* Above every page: writes are being rejected and here's why.
              Renders nothing unless the account/role failed to resolve. */}
          <AccountAccessAlert />
          {children}
        </main>
        <div className="app-chrome">
          <MobileTabBar
            onOpenMore={() => setSidebarOpen(true)}
            totalUnread={totalUnread}
          />
        </div>
      </div>
    </div>
  );
}

export function DashboardShell({ children }: { children: React.ReactNode }) {
  return (
    <AuthProvider>
      <DashboardShellInner>{children}</DashboardShellInner>
    </AuthProvider>
  );
}
