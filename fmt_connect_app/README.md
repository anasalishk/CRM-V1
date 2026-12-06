# FMT Connect — Android app (Flutter)

A mobile inbox for FMT Connect. It uses the same Supabase project and the same API routes as the web dashboard, so the backend needs no changes.

## What's in the app
- **Chats**: live list with realtime updates, search (name / number / company), filters (All, Unread, Open, Pending, Closed), unread badges, long-press to change status
- **Chat screen**: WhatsApp-style bubbles, ticks (sent / delivered / read in blue), date chips, swipe-to-reply, long-press for reactions, copy and retry, reply quotes, image viewer with pinch zoom, video, audio player, documents, location, Template / AI / WhatsApp-app labels, outbound button replies, failure reasons, a timer for the 24h window, and a "new messages" jump button
- **Composer**: quick replies (⚡), attach (Gallery / Camera / Video / Document), and a send button that turns into a template button when the box is empty. When the 24h window is closed, a "Template bhejein" banner shows instead
- **Templates**: search approved templates, fill in the {{n}} variables, see a live preview, then send
- **Contacts**: search; tapping a contact opens its chat, or starts a new chat with a template
- **Settings**: light / dark / auto theme, the web app URL, a link to the full dashboard, logout
- FMT branding: Poppins, the Fmt. Connect wordmark, blue (#1A56DB) and orange (#F97316)

## Building the APK (no Flutter install needed)
1. Push this folder and `.github/workflows/android-apk.yml` to the GitHub repo
2. (Optional) Repo → Settings → Secrets and variables → Actions → **Variables** → `FMT_CONNECT_URL` = your Vercel URL (e.g. `https://connect.example.com`)
3. The Actions tab → "FMT Connect Android APK" runs on its own (or start it with *Run workflow*)
4. Download the APK from the **FMT-Connect-apk** artifact. A push to `main` also puts it in the **apk-latest** Release, which can be downloaded straight to a phone

## Building locally
```bash
cd fmt_connect_app
flutter create --org com.findmytutor --project-name fmt_connect --platforms android .
rm -rf test && python3 tool/patch_android.py
flutter pub get && dart run flutter_launcher_icons
flutter run                      # phone connected over USB
flutter build apk --release --dart-define=API_BASE=https://your-app.vercel.app
```

## How sending works
Reads and realtime go straight to Supabase (RLS scopes everything to the account). Sending goes through the web app's `/api/whatsapp/send` and `/api/whatsapp/react`, because the WhatsApp token lives only on the server. The app builds the same `sb-<ref>-auth-token` cookie that `@supabase/ssr` writes in the browser, so the existing routes accept it as is.

## Not in v1
- Voice-note recording (Meta needs OGG/Opus; the existing `opus-recorder` flow is web-only). Received voice notes play fine
- Push notifications (needs Firebase/FCM setup)
- Broadcasts, Flows, Pipelines: the "Full dashboard kholein" link in Settings opens the web dashboard
