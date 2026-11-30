import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import { FmtConnectLogo } from '@/components/brand/fmt-connect-logo';

// Shared metadata for auth pages (login / signup / forgot-password).
// None of these should be indexed — they'd compete with the marketing
// landing in SERPs and offer nothing to a searcher who hasn't already
// signed up. Each page still gets its own <title> via its own
// metadata.title override below the route group layout.
export const metadata: Metadata = {
  robots: {
    index: false,
    follow: false,
    nocache: true,
    googleBot: {
      index: false,
      follow: false,
      noimageindex: true,
    },
  },
};

// Split layout: FMT brand panel on the left (lg+), the page's own
// centred form on the right. On phones only the form shows.
export default function AuthLayout({ children }: { children: ReactNode }) {
  return (
    <div className="grid min-h-screen lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
      <aside className="relative hidden overflow-hidden bg-[#0f172a] p-12 text-white lg:flex lg:flex-col lg:justify-between">
        {/* Soft blue + orange glows, FMT style. Decorative only. */}
        <div
          aria-hidden
          className="pointer-events-none absolute -top-32 -left-24 size-[28rem] rounded-full bg-[#1a56db] opacity-40 blur-[120px]"
        />
        <div
          aria-hidden
          className="pointer-events-none absolute -right-20 -bottom-28 size-[22rem] rounded-full bg-[#f97316] opacity-25 blur-[120px]"
        />
        <div
          aria-hidden
          className="pointer-events-none absolute inset-0 [background-image:radial-gradient(#fff_1px,transparent_1px)] [background-size:22px_22px] opacity-[0.07]"
        />

        <FmtConnectLogo
          size="lg"
          className="relative [&>span:first-child]:text-white"
        />

        <div className="relative max-w-md">
          <p className="text-4xl leading-tight font-semibold tracking-tight">
            Every WhatsApp conversation,
            <br />
            <span className="text-[#93b4f7]">one calm inbox.</span>
          </p>
          <ul className="mt-8 flex flex-wrap gap-2 text-sm">
            {[
              'Shared inbox',
              'Contacts & pipelines',
              'Broadcasts',
              'Automations',
            ].map((label) => (
              <li
                key={label}
                className="rounded-full border border-white/15 bg-white/5 px-3 py-1.5 text-white/80 backdrop-blur"
              >
                {label}
              </li>
            ))}
          </ul>
        </div>

        <p className="relative text-sm text-white/50">
          by <span className="font-medium text-white/80">Find My Tutor</span>
        </p>
      </aside>

      <main className="min-w-0">{children}</main>
    </div>
  );
}
