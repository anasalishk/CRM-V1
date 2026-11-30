import { ImageResponse } from 'next/og';

// FMT Connect favicon: the Operations Console "F" — orange Bagel Fat One
// on FMT ink. Next.js renders this at build time and auto-injects
// <link rel="icon"> into <head>. Satori can't read woff2, so the .woff
// copy of the font is used here.

export const runtime = 'edge';
export const size = { width: 32, height: 32 };
export const contentType = 'image/png';

export default async function Icon() {
  const bagel = await fetch(
    new URL('../fonts/bagel-fat-one-latin-400-normal.woff', import.meta.url)
  ).then((res) => res.arrayBuffer());

  return new ImageResponse(
    <div
      style={{
        width: '100%',
        height: '100%',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        background: '#0f172a',
        borderRadius: 8,
        color: '#ff7a1f',
        fontFamily: 'Bagel',
        fontSize: 24,
        paddingTop: 2,
      }}
    >
      F
    </div>,
    { ...size, fonts: [{ name: 'Bagel', data: bagel, style: 'normal' }] }
  );
}
