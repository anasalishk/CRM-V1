"""Patch the `flutter create`-generated Android project for FMT Connect.

Run from fmt_connect_app/ after `flutter create --platforms android .`:
  - INTERNET permission (release builds don't get it by default)
  - READ_CONTACTS, so chats can show the names saved on the phone
  - native/MainActivity.kt (contacts + open-file bridge) and its FileProvider
  - FMT ink launch screen instead of a white flash
  - app label "FMT Connect"
  - <queries> so url_launcher can open https / tel / mailto / maps on
    Android 11+, and image_picker can find a camera app
"""
import pathlib
import re
import shutil
import sys

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
if not manifest.exists():
    sys.exit("AndroidManifest.xml not found - run `flutter create` first")

xml = manifest.read_text()

for permission in ("INTERNET", "READ_CONTACTS"):
    if f"android.permission.{permission}" not in xml:
        xml = re.sub(
            r"(<manifest[^>]*>)",
            rf'\1\n    <uses-permission android:name="android.permission.{permission}"/>',
            xml,
            count=1,
        )

# Lets other apps read a downloaded chat file, one file at a time, only when
# the user opens it.
PROVIDER = """
        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.files"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/chat_files" />
        </provider>
"""
if "${applicationId}.files" not in xml:
    xml = xml.replace("</application>", PROVIDER + "    </application>", 1)

xml = re.sub(r'android:label="[^"]*"', 'android:label="FMT Connect"', xml, count=1)

queries = """
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="http" />
        </intent>
        <intent>
            <action android:name="android.intent.action.DIAL" />
            <data android:scheme="tel" />
        </intent>
        <intent>
            <action android:name="android.intent.action.SENDTO" />
            <data android:scheme="mailto" />
        </intent>
        <intent>
            <action android:name="android.media.action.IMAGE_CAPTURE" />
        </intent>
        <intent>
            <action android:name="android.intent.action.PROCESS_TEXT" />
            <data android:mimeType="text/plain" />
        </intent>
    </queries>
"""
if "<queries>" not in xml:
    xml = xml.replace("</manifest>", queries + "</manifest>")
else:
    # Flutter's template already has a <queries> block — add ours inside it.
    inner = queries.strip()[len("<queries>"):-len("</queries>")]
    xml = xml.replace("<queries>", "<queries>" + inner, 1)

manifest.write_text(xml)
print("Patched", manifest)

res = pathlib.Path("android/app/src/main/res")
(res / "xml").mkdir(parents=True, exist_ok=True)
(res / "xml/chat_files.xml").write_text(
    """<?xml version="1.0" encoding="utf-8"?>
<paths>
    <cache-path name="media" path="media/" />
</paths>
"""
)

LAUNCH = """<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item>
        <shape android:shape="rectangle">
            <solid android:color="#0F172A" />
        </shape>
    </item>
</layer-list>
"""
for folder in ("drawable", "drawable-v21"):
    target = res / folder / "launch_background.xml"
    if target.exists():
        target.write_text(LAUNCH)

activity = next(pathlib.Path("android/app/src/main").rglob("MainActivity.kt"), None)
if activity is None:
    sys.exit("MainActivity.kt not found - did the Flutter template change?")
shutil.copyfile("native/MainActivity.kt", activity)
print("Replaced", activity)

# FileProvider lives in androidx.core.
for app_gradle in (
    pathlib.Path("android/app/build.gradle.kts"),
    pathlib.Path("android/app/build.gradle"),
):
    if app_gradle.exists():
        text = app_gradle.read_text()
        if "androidx.core:core" not in text:
            app_gradle.write_text(
                text + '\ndependencies {\n    implementation("androidx.core:core:1.13.1")\n}\n'
            )
            print("Patched", app_gradle)
        break

# Android lint (lintVital*) crashes on some plugin sources with recent AGP
# ("Unexpected failure during lint analysis"). It's only a release-time
# lint check, so switch those tasks off for every module.
LINT_SNIPPET = """
// Added by tool/patch_android.py — skip crashing release lint checks.
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) {
            enabled = false
        }
    }
}
"""
for root_gradle in (pathlib.Path("android/build.gradle.kts"), pathlib.Path("android/build.gradle")):
    if root_gradle.exists():
        text = root_gradle.read_text()
        if "lintVital" not in text:
            root_gradle.write_text(text + LINT_SNIPPET)
            print("Patched", root_gradle)
        break
