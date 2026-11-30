import type { Metadata } from 'next';
import type { CSSProperties, ReactNode } from 'react';
import { FmtConnectLogo } from '@/components/brand/fmt-connect-logo';
import './auth.css';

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

// Words that cycle in the headline: "Every ___ gets a reply."
const ROTATING = ['parent', 'tutor', 'lead', 'enquiry'];

// Sample thread for the live-inbox loop. Generic names, lesser-known
// Aligarh localities, no real numbers or claims.
const THREAD = [
  {
    kind: 'in' as const,
    who: 'SR',
    text: 'Hi, home tutor chahiye Class 8 ke liye, Sarai Sultani',
    time: '4:02 pm',
  },
  {
    kind: 'out' as const,
    text: 'Hello! 3 verified tutors aapke paas hain. Free demo kal 5 baje?',
    time: '4:03 pm',
  },
  {
    kind: 'in' as const,
    who: 'SR',
    text: 'Haan perfect 👍',
    time: '4:03 pm',
  },
];

// Paper-and-ink sign-in: a live WhatsApp thread plays on the left while
// the form sits in a hard-shadow "ticket" card on the right. Phones get
// the wordmark + headline above the form, without the thread.
export default function AuthLayout({ children }: { children: ReactNode }) {
  return (
    <div className="auth-shell">
      <section className="auth-story" aria-hidden="true">
        <FmtConnectLogo size="lg" className="auth-logo" />

        <h2 className="auth-headline">
          Every{' '}
          <span className="auth-rotor">
            {/* invisible widest word: sets width + baseline */}
            <span className="auth-rotor-sizer">enquiry</span>
            {ROTATING.map((w) => (
              <span key={w} className="auth-rotor-word">
                {w}
              </span>
            ))}
          </span>
          <br />
          gets a reply.
        </h2>
        <p className="auth-sub">
          One shared WhatsApp inbox for the whole team: leads, follow-ups,
          broadcasts and automations.
        </p>

        <div className="auth-thread">
          <div className="auth-thread-head">
            <span className="auth-live" />
            Live inbox
          </div>
          {THREAD.map((m, i) => (
            <div
              key={i}
              className={`auth-msg auth-msg-${m.kind}`}
              style={{ '--i': i } as CSSProperties}
            >
              {m.kind === 'in' ? (
                <span className="auth-av">{m.who}</span>
              ) : null}
              <span className="auth-bubble">
                {m.text}
                <span className="auth-time">
                  {m.time}
                  {m.kind === 'out' ? (
                    <span className="auth-ticks">✓✓</span>
                  ) : null}
                </span>
              </span>
            </div>
          ))}
          <div className="auth-tail">
            <div className="auth-typing" style={{ '--i': 3 } as CSSProperties}>
              <i />
              <i />
              <i />
            </div>
            <div className="auth-status" style={{ '--i': 4 } as CSSProperties}>
              <span className="auth-status-dot">✓</span>
              Demo booked · Swarna Jayanti Nagar
            </div>
          </div>
        </div>
      </section>

      <main className="auth-main">
        <div className="auth-mobile-brand">
          <FmtConnectLogo size="md" />
        </div>
        <div className="auth-ticket">
          <span className="auth-sticker">Team access</span>
          {children}
        </div>
        <p className="auth-foot">
          by <b>Find My Tutor</b> · Aligarh
        </p>
      </main>
    </div>
  );
}
