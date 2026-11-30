'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useTranslations } from 'next-intl';
import {
  GitBranch,
  LayoutDashboard,
  Menu,
  MessageSquare,
  Users,
} from 'lucide-react';
import { cn } from '@/lib/utils';

const TABS = [
  { href: '/inbox', labelKey: 'inbox', icon: MessageSquare },
  { href: '/contacts', labelKey: 'contacts', icon: Users },
  { href: '/pipelines', labelKey: 'pipelines', icon: GitBranch },
  { href: '/dashboard', labelKey: 'dashboard', icon: LayoutDashboard },
] as const;

/**
 * Phone-only bottom navigation (hidden from lg up, where the sidebar is
 * always visible). The four screens a team uses most are one tap away;
 * "More" opens the existing sidebar drawer for everything else.
 * Respects the iPhone home-indicator area via safe-area padding.
 */
export function MobileTabBar({
  onOpenMore,
  totalUnread,
}: {
  onOpenMore: () => void;
  totalUnread: number;
}) {
  const t = useTranslations('Sidebar');
  const pathname = usePathname();

  return (
    <nav
      aria-label={t('primaryNav')}
      className="border-border bg-card/95 shrink-0 border-t pb-[env(safe-area-inset-bottom)] backdrop-blur lg:hidden"
    >
      <ul className="grid grid-cols-5">
        {TABS.map((tab) => {
          const active =
            pathname === tab.href || pathname.startsWith(`${tab.href}/`);
          const Icon = tab.icon;
          const badge = tab.href === '/inbox' && totalUnread > 0;
          return (
            <li key={tab.href}>
              <Link
                href={tab.href}
                aria-current={active ? 'page' : undefined}
                className={cn(
                  'relative flex h-[60px] flex-col items-center justify-center gap-1 text-[11px] font-medium transition-colors',
                  active ? 'text-primary' : 'text-muted-foreground'
                )}
              >
                <span
                  className={cn(
                    'relative flex h-7 w-12 items-center justify-center rounded-full transition-colors',
                    active && 'bg-primary-soft'
                  )}
                >
                  <Icon
                    className="size-[20px]"
                    strokeWidth={active ? 2.3 : 2}
                  />
                  {badge ? (
                    <span
                      aria-label={t('unreadConversations', {
                        count: totalUnread,
                      })}
                      className="badge-pop border-card bg-brand-orange absolute -top-1 right-1 flex h-[18px] min-w-[18px] items-center justify-center rounded-full border-2 px-1 text-[10px] leading-none font-bold text-white"
                    >
                      {totalUnread > 99 ? '99+' : totalUnread}
                    </span>
                  ) : null}
                </span>
                {t(tab.labelKey)}
              </Link>
            </li>
          );
        })}
        <li>
          <button
            type="button"
            onClick={onOpenMore}
            className="text-muted-foreground flex h-[60px] w-full flex-col items-center justify-center gap-1 text-[11px] font-medium"
          >
            <span className="flex h-7 w-12 items-center justify-center rounded-full">
              <Menu className="size-[20px]" />
            </span>
            {t('more')}
          </button>
        </li>
      </ul>
    </nav>
  );
}
